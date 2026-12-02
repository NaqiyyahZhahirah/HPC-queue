#!/usr/bin/env bash
set -Eeuo pipefail

# Non-destructive local test for the HPC cluster (1 head + 2 compute nodes).
# Run from any directory with: bash scripts/test_cluster.sh
# Existing Docker volumes and test_notes.md are preserved.

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

NOTES="${NOTES:-$PROJECT_DIR/test_notes.md}"
DATA_ROOT="${DATA_ROOT:-/shared/jobqueue}"
QUEUE="$DATA_ROOT/queue"
RUNNING="$DATA_ROOT/running"
DONE="$DATA_ROOT/done"
LOGS="$DATA_ROOT/logs"
SCRIPTS=/opt/hpc/scripts
HEXEC=(docker exec -u clusteruser -e HOME=/home/clusteruser head)
NODES=(head node01 node02)
WAIT_SECONDS="${WAIT_SECONDS:-120}"
RUN_ID="$(date +%Y%m%d%H%M%S)-$$"
MARKER="/shared/.hpc-test-$RUN_ID"
PUBKEY_MARKER="/shared/.hpc-test-key-$RUN_ID.pub"

PASS=0
FAIL=0
N=0

if ! docker compose config -q; then
  echo "compose.yaml tidak valid atau konfigurasi .env belum lengkap." >&2
  exit 1
fi

# Reuse a running cluster so active jobs are not interrupted. If no service is
# running, build and start it; Compose keeps named volumes unless -v is used.
running_services="$(docker compose ps --status running --services)"
running_count=0
for node in "${NODES[@]}"; do
  if grep -Fxq "$node" <<< "$running_services"; then
    running_count=$((running_count + 1))
  fi
done

if [[ "$running_count" -eq 0 ]]; then
  echo ">> Cluster belum berjalan; build dan start tanpa menghapus volume..."
  docker compose up -d --build
elif [[ "$running_count" -ne "${#NODES[@]}" ]]; then
  echo "Cluster berjalan sebagian ($running_count/${#NODES[@]} node)." >&2
  echo "Periksa dengan 'docker compose ps', lalu pastikan semua node siap sebelum tes." >&2
  exit 1
else
  echo ">> Menggunakan cluster yang sedang berjalan; tidak me-restart container."
fi

for _ in $(seq 1 30); do
  running_services="$(docker compose ps --status running --services)"
  all_running=1
  for node in "${NODES[@]}"; do
    grep -Fxq "$node" <<< "$running_services" || all_running=0
  done
  [[ "$all_running" -eq 1 ]] && break
  sleep 1
done
if [[ "$all_running" -ne 1 ]]; then
  echo "Container cluster belum semuanya berstatus running." >&2
  docker compose ps
  exit 1
fi

cleanup_markers() {
  docker exec head rm -f -- "$MARKER" "$PUBKEY_MARKER" >/dev/null 2>&1 || true
}
trap cleanup_markers EXIT

# t "name" "description" command [args...]
t() {
  local name="$1" description="$2" result
  shift 2
  N=$((N + 1))

  if result=$("$@" 2>&1); then
    printf '%2d. [LULUS] %s\n' "$N" "$name"
    printf '| %d | %s | %s | LULUS |\n' "$N" "$name" "$description" >> "$NOTES"
    PASS=$((PASS + 1))
  else
    printf '%2d. [GAGAL] %s\n' "$N" "$name"
    [[ -z "$result" ]] || printf '     %s\n' "$result"
    printf '| %d | %s | %s | GAGAL |\n' "$N" "$name" "$description" >> "$NOTES"
    FAIL=$((FAIL + 1))
  fi
}

submit() {
  local output
  output=$("${HEXEC[@]}" bash "$SCRIPTS/submit_job.sh" "$1") || return 1
  awk '/Job ID/{print $4; exit}' <<< "$output"
}

wait_done() {
  local id="$1"
  for _ in $(seq 1 "$WAIT_SECONDS"); do
    docker exec head test -d "$DONE/$id" && return 0
    sleep 1
  done
  echo "Timeout menunggu job $id selesai." >&2
  return 1
}

jobfile() {
  docker exec head cat "$DONE/$1/$2" 2>/dev/null
}

job_completed_ok() {
  [[ "$(jobfile "$1" status)" == Completed && "$(jobfile "$1" exit_code)" == 0 ]]
}

job_failed_3() {
  [[ "$(jobfile "$1" status)" == Failed && "$(jobfile "$1" exit_code)" == 3 ]]
}

two_jobs_on_different_nodes() {
  [[ "$(jobfile "$1" node)" != "$(jobfile "$2" node)" ]]
}

all_jobs_done() {
  local id
  for id in "$@"; do
    docker exec head test -d "$DONE/$id" || return 1
  done
}

job_log_has_node() {
  docker exec head grep -Eq 'Node: (node01|node02)' "$LOGS/$1.log"
}

status_lists_job() {
  local output
  output=$(docker exec head bash "$SCRIPTS/status.sh") || return 1
  if ! grep -Fq -- "$1" <<< "$output"; then
    echo "Job ID tidak ditemukan di daftar status: $1" >&2
    return 1
  fi
}

status_shows_completed() {
  local output
  output=$(docker exec head bash "$SCRIPTS/status.sh" "$1") || return 1
  if ! grep -Fq 'Status       : Completed' <<< "$output"; then
    echo "Detail job tidak menampilkan status Completed: $1" >&2
    printf '%s\n' "$output" >&2
    return 1
  fi
}

remote_temp_files_removed() {
  local id node
  for id in "$@"; do
    for node in node01 node02; do
      docker exec "$node" test ! -e "/tmp/$id.command" || return 1
      docker exec "$node" test ! -e "/tmp/$id.run_job.sh" || return 1
    done
  done
}

ssh_works() {
  local node="$1" actual
  actual=$("${HEXEC[@]}" ssh -i /home/clusteruser/.ssh/hpc_queue \
    -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new \
    "clusteruser@$node" hostname) || return 1
  [[ "$actual" == "$node" ]]
}

scheduler_is_running() {
  docker exec head pgrep -f '[s]cripts/scheduler.sh' >/dev/null
}

scheduler_lock_works() {
  local output
  if output=$("${HEXEC[@]}" bash "$SCRIPTS/scheduler.sh" 2>&1); then
    return 1
  fi
  [[ "$output" == *"Scheduler lain sedang berjalan."* ]]
}

echo
echo ">> Menyiapkan catatan tes di $NOTES"
{
  if [[ ! -s "$NOTES" ]]; then
    echo "# Catatan Hasil Uji Cluster HPC"
  fi
  echo
  echo "## Uji $(date '+%d/%m/%Y %H:%M:%S')"
  echo
  echo '| No | Nama Tes | Deskripsi | Status |'
  echo '|----|----------|-----------|--------|'
} >> "$NOTES"

t "Validasi compose" "compose.yaml valid dan konfigurasi environment tersedia" docker compose config -q

container_running() { [[ "$(docker inspect -f '{{.State.Running}}' "$1")" == true ]]; }
hostname_is() { [[ "$(docker exec "$1" hostname)" == "$1" ]]; }
software_installed() {
  docker exec "$1" bash -lc 'command -v nano >/dev/null && command -v vim >/dev/null && command -v ssh >/dev/null && test -x /usr/sbin/sshd'
}
sshd_is_running() { docker exec "$1" pgrep -x sshd >/dev/null; }
node_reachable() { docker exec head ping -c 2 -W 2 "$1" >/dev/null; }
shared_marker_visible() { [[ "$(docker exec "$1" cat "$MARKER")" == "$RUN_ID" ]]; }

for node in "${NODES[@]}"; do
  t "Container $node berjalan" "Container $node berstatus running" container_running "$node"
done
for node in "${NODES[@]}"; do
  t "Hostname $node benar" "Hostname di dalam container $node sesuai namanya" hostname_is "$node"
done
for node in "${NODES[@]}"; do
  t "Software terpasang di $node" "nano, vim, ssh, dan sshd tersedia di $node" software_installed "$node"
done
for node in "${NODES[@]}"; do
  t "sshd aktif di $node" "Service SSH server berjalan di $node" sshd_is_running "$node"
done
for node in node01 node02; do
  t "Ping head -> $node" "Head dapat menjangkau $node melalui jaringan hpcnet" node_reachable "$node"
done

docker exec head bash -lc "printf '%s\\n' '$RUN_ID' > '$MARKER'"
for node in node01 node02; do
  t "Shared volume terbaca di $node" "File uji dari head terbaca di $node" shared_marker_visible "$node"
done

# Keep an existing SSH key and add its public key idempotently to each node.
"${HEXEC[@]}" bash -lc '
  mkdir -p ~/.ssh
  chmod 700 ~/.ssh
  if [[ ! -f ~/.ssh/hpc_queue ]]; then
    ssh-keygen -t ed25519 -N "" -f ~/.ssh/hpc_queue -q
  fi
  cp ~/.ssh/hpc_queue.pub "$1"
' bash "$PUBKEY_MARKER"
for node in node01 node02; do
  docker exec -u clusteruser -e HOME=/home/clusteruser "$node" bash -lc '
    mkdir -p ~/.ssh
    chmod 700 ~/.ssh
    touch ~/.ssh/authorized_keys
    key="$(cat "$1")"
    grep -qxF "$key" ~/.ssh/authorized_keys || printf "%s\\n" "$key" >> ~/.ssh/authorized_keys
    chmod 600 ~/.ssh/authorized_keys
  ' bash "$PUBKEY_MARKER"
done
for node in node01 node02; do
  t "SSH head -> $node tanpa password" "Login SSH berbasis kunci berhasil dan hostname sesuai" ssh_works "$node"
done

# Start a scheduler only when none is running; verify its lock rejects another.
if ! scheduler_is_running; then
  docker exec -d -u clusteruser -e HOME=/home/clusteruser head bash -lc \
    "mkdir -p '$DATA_ROOT'; nohup bash '$SCRIPTS/scheduler.sh' >> '$DATA_ROOT/scheduler.log' 2>&1 < /dev/null &"
fi
for _ in $(seq 1 15); do
  scheduler_is_running && break
  sleep 1
done
t "Scheduler berjalan" "scheduler.sh aktif di head" scheduler_is_running
t "Scheduler tunggal (lock)" "Scheduler kedua ditolak oleh file lock" scheduler_lock_works

J1="$(submit 'hostname')"
t "Submit job" "submit_job.sh menghasilkan Job ID" bash -c '[[ "$1" == JOB-* ]]' _ "$J1"
if wait_done "$J1"; then
  t "Job sederhana selesai" "Job hostname Completed dengan exit code 0" job_completed_ok "$J1"
  t "Output job di log" "Log job mencatat compute node yang menjalankannya" job_log_has_node "$J1"
else
  t "Job sederhana selesai" "Job hostname Completed dengan exit code 0" false
  t "Output job di log" "Log job mencatat compute node yang menjalankannya" false
fi

J2="$(submit 'exit 3')"
if wait_done "$J2"; then
  t "Job gagal terdeteksi" "Job exit 3 berstatus Failed dengan exit code 3" job_failed_3 "$J2"
else
  t "Job gagal terdeteksi" "Job exit 3 berstatus Failed dengan exit code 3" false
fi

J3="$(submit 'sleep 5')"
J4="$(submit 'sleep 5')"
if wait_done "$J3" && wait_done "$J4"; then
  t "Dua node dipakai" "Dua job sleep selesai pada node berbeda" two_jobs_on_different_nodes "$J3" "$J4"
else
  t "Dua node dipakai" "Dua job sleep selesai pada node berbeda" false
fi

IDS=()
for i in 1 2 3 4; do IDS+=("$(submit "sleep 2; hostname")"); done
timed_out=0
for id in "${IDS[@]}"; do
  if ! wait_done "$id"; then timed_out=1; fi
done
if [[ "$timed_out" -eq 0 ]] && all_jobs_done "${IDS[@]}"; then
  t "Antrean 4 job selesai" "Empat job yang disubmit semuanya masuk folder done" true
else
  t "Antrean 4 job selesai" "Empat job yang disubmit semuanya masuk folder done" false
fi

t "status.sh daftar job" "Daftar status menampilkan Job ID" status_lists_job "$J1"
t "status.sh detail job" "Detail job menampilkan status Completed" status_shows_completed "$J1"
t "File sementara dibersihkan" "File command dan runner sementara di node dihapus" remote_temp_files_removed "$J1" "$J2" "$J3" "$J4" "${IDS[@]}"

echo
echo "Ringkasan: $PASS lulus, $FAIL gagal (detail di $NOTES)"
{
  echo
  echo "**Ringkasan uji $RUN_ID:** $PASS lulus, $FAIL gagal."
} >> "$NOTES"
echo "Log scheduler : ./hpc logs"
echo "Data job dan SSH key tetap tersimpan di Docker named volumes."
if [[ "$FAIL" -gt 0 ]]; then exit 1; fi
