#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DATA_ROOT="${DATA_ROOT:-/shared/jobqueue}"
QUEUE="$DATA_ROOT/queue"

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 \"command to execute\"" >&2
  echo "Example: $0 \"sleep 5\"" >&2
  exit 1
fi

COMMAND="$*"
mkdir -p "$QUEUE"
JOB_ID="JOB-$(date +%Y%m%d%H%M%S)-$$"
TMP_DIR="$QUEUE/.${JOB_ID}.tmp"
FINAL_DIR="$QUEUE/$JOB_ID"

mkdir -p "$TMP_DIR"
printf '%s\n' "$COMMAND" > "$TMP_DIR/command.txt"
printf '%s\n' "Queued" > "$TMP_DIR/status"
printf '%s\n' "-" > "$TMP_DIR/node"
date '+%Y-%m-%d %H:%M:%S' > "$TMP_DIR/submitted_at"

# Atomic rename: scheduler only sees a complete job directory.
mv -- "$TMP_DIR" "$FINAL_DIR"

echo "Job berhasil dimasukkan ke antrean."
echo "Job ID : $JOB_ID"
echo "Status : Queued"
