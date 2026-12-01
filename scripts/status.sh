#!/usr/bin/env bash
set -Eeuo pipefail

DATA_ROOT="${DATA_ROOT:-/shared/jobqueue}"
QUEUE="$DATA_ROOT/queue"
RUNNING="$DATA_ROOT/running"
DONE="$DATA_ROOT/done"

show_job() {
  local dir="$1"
  local id="${dir##*/}"
  [[ -d "$dir" ]] || return 0
  printf '%-28s | %-10s | %-8s | %-8s\n' \
    "$id" \
    "$(cat "$dir/status" 2>/dev/null || echo Unknown)" \
    "$(cat "$dir/node" 2>/dev/null || echo '-')" \
    "$(cat "$dir/duration_seconds" 2>/dev/null || echo '-')"
}

if [[ $# -gt 0 ]]; then
  id="$1"
  found=0
  for base in "$QUEUE" "$RUNNING" "$DONE"; do
    if [[ -d "$base/$id" ]]; then
      found=1
      echo "Job ID       : $id"
      echo "Status       : $(cat "$base/$id/status" 2>/dev/null || echo Unknown)"
      echo "Node         : $(cat "$base/$id/node" 2>/dev/null || echo '-')"
      echo "Submitted    : $(cat "$base/$id/submitted_at" 2>/dev/null || echo '-')"
      echo "Started      : $(cat "$base/$id/started_at" 2>/dev/null || echo '-')"
      echo "Finished     : $(cat "$base/$id/finished_at" 2>/dev/null || echo '-')"
      echo "Duration (s) : $(cat "$base/$id/duration_seconds" 2>/dev/null || echo '-')"
      echo "Exit code    : $(cat "$base/$id/exit_code" 2>/dev/null || echo '-')"
      if [[ -f "$DATA_ROOT/logs/$id.log" ]]; then
        echo
        echo "----- LOG -----"
        cat "$DATA_ROOT/logs/$id.log"
      fi
      break
    fi
  done
  [[ "$found" -eq 1 ]] || { echo "Job tidak ditemukan: $id"; exit 1; }
  exit 0
fi

printf '%-28s | %-10s | %-8s | %-8s\n' "JOB ID" "STATUS" "NODE" "DURATION"
printf '%s\n' "--------------------------------------------------------------------------"
for base in "$QUEUE" "$RUNNING" "$DONE"; do
  while IFS= read -r dir; do show_job "$dir"; done \
    < <(find "$base" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)
done
