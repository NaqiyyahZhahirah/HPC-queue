#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DATA_ROOT="${DATA_ROOT:-/shared/jobqueue}"
QUEUE="$DATA_ROOT/queue"
RUNNING="$DATA_ROOT/running"
DONE="$DATA_ROOT/done"
LOGS="$DATA_ROOT/logs"
STATE="$DATA_ROOT/state"

# Sesuaikan jika nama user, host, atau lokasi SSH key berbeda.
SSH_USER="${SSH_USER:-clusteruser}"
NODE1="${NODE1:-node01}"
NODE2="${NODE2:-node02}"
ENABLE_NODE2="${ENABLE_NODE2:-1}"  # 1 = dua node, 0 = hanya node01
SSH_KEY="${SSH_KEY:-$HOME/.ssh/hpc_queue}"
SSH_OPTS=(-i "$SSH_KEY" -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new)

mkdir -p "$QUEUE" "$RUNNING" "$DONE" "$LOGS" "$STATE"

if [[ ! -f "$SSH_KEY" ]]; then
  echo "SSH private key tidak ditemukan: $SSH_KEY" >&2
  exit 1
fi

# Cegah dua scheduler berjalan bersamaan.
exec 9>"$STATE/scheduler.lock"
if ! flock -n 9; then
  echo "Scheduler lain sedang berjalan."
  exit 1
fi

NEXT_FILE="$STATE/next_node"
[[ -f "$NEXT_FILE" ]] || echo "1" > "$NEXT_FILE"

node_is_busy() {
  local node="$1"
  local pid_file="$STATE/${node}.pid"
  if [[ -f "$pid_file" ]]; then
    local pid
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
    rm -f "$pid_file"
  fi
  return 1
}

choose_node() {
  local first second
  if [[ "$ENABLE_NODE2" == "0" ]]; then
    if ! node_is_busy "$NODE1"; then
      printf '%s\n' "$NODE1"
      return 0
    fi
    return 1
  fi

  if [[ "$(cat "$NEXT_FILE" 2>/dev/null || echo 1)" == "2" ]]; then
    first="$NODE2"; second="$NODE1"
  else
    first="$NODE1"; second="$NODE2"
  fi

  if ! node_is_busy "$first"; then
    [[ "$first" == "$NODE1" ]] && echo "2" > "$NEXT_FILE" || echo "1" > "$NEXT_FILE"
    printf '%s\n' "$first"
    return 0
  fi

  if ! node_is_busy "$second"; then
    [[ "$second" == "$NODE1" ]] && echo "2" > "$NEXT_FILE" || echo "1" > "$NEXT_FILE"
    printf '%s\n' "$second"
    return 0
  fi

  return 1
}

execute_job() {
  local job_id="$1"
  local node="$2"
  local src="$QUEUE/$job_id"
  local work="$RUNNING/$job_id"
  local remote_cmd="/tmp/${job_id}.command"
  local remote_runner="/tmp/${job_id}.run_job.sh"
  local started ended duration rc

  # Claim job by moving it out of queue before execution.
  if ! mv -- "$src" "$work" 2>/dev/null; then
    return 0
  fi

  printf '%s\n' "Running" > "$work/status"
  printf '%s\n' "$node" > "$work/node"
  date '+%Y-%m-%d %H:%M:%S' > "$work/started_at"
  started="$(date +%s)"

  local log_file="$LOGS/${job_id}.log"
  {
    echo "=== $job_id on $node ==="
    echo "Command: $(cat "$work/command.txt")"
    echo "Started: $(date '+%Y-%m-%d %H:%M:%S')"
    echo
  } >> "$log_file"

  rc=0
  if ! scp "${SSH_OPTS[@]}" "$work/command.txt" \
      "$SSH_USER@$node:$remote_cmd" >>"$log_file" 2>&1; then
    rc=90
    echo "Gagal mengirim command melalui SCP." >> "$log_file"
  elif ! scp "${SSH_OPTS[@]}" "$SCRIPT_DIR/run_job.sh" \
      "$SSH_USER@$node:$remote_runner" >>"$log_file" 2>&1; then
    rc=91
    echo "Gagal mengirim run_job.sh melalui SCP." >> "$log_file"
  else
    ssh "${SSH_OPTS[@]}" "$SSH_USER@$node" \
      "chmod 700 '$remote_runner' && bash '$remote_runner' '$job_id' '$remote_cmd'" \
      >>"$log_file" 2>&1 || rc=$?
  fi

  ended="$(date +%s)"
  duration=$((ended - started))
  date '+%Y-%m-%d %H:%M:%S' > "$work/finished_at"
  printf '%s\n' "$duration" > "$work/duration_seconds"
  printf '%s\n' "$rc" > "$work/exit_code"

  if [[ "$rc" -eq 0 ]]; then
    printf '%s\n' "Completed" > "$work/status"
    echo "Status: Completed" >> "$log_file"
  else
    printf '%s\n' "Failed" > "$work/status"
    echo "Status: Failed (exit code $rc)" >> "$log_file"
  fi
  echo "Duration: ${duration}s" >> "$log_file"

  mv -- "$work" "$DONE/$job_id"
}

echo "Scheduler aktif. Tekan Ctrl+C untuk menghentikan scheduler."
echo "Queue : $QUEUE"
echo "Nodes : $NODE1"$( [[ "$ENABLE_NODE2" == "1" ]] && printf ", %s" "$NODE2" )

while true; do
  dispatched=0

  # Nama direktori JOB diurutkan; ID dibuat berdasarkan waktu submit.
  while IFS= read -r job_dir; do
    [[ -d "$job_dir" ]] || continue
    job_id="${job_dir##*/}"

    if node="$(choose_node)"; then
      (
        execute_job "$job_id" "$node"
      ) &
      echo "$!" > "$STATE/${node}.pid"
      echo "Dispatch $job_id -> $node"
      dispatched=1
    else
      # Kedua node sibuk: job tetap berada di queue.
      break
    fi
  done < <(find "$QUEUE" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)

  # Bersihkan PID file yang prosesnya sudah selesai.
  for node in "$NODE1"; do node_is_busy "$node" || true; done
  if [[ "$ENABLE_NODE2" == "1" ]]; then node_is_busy "$NODE2" || true; fi

  sleep 1
done
