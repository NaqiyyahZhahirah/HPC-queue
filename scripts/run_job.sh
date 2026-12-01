#!/usr/bin/env bash
set -u

JOB_ID="${1:?Job ID wajib diberikan}"
COMMAND_FILE="${2:?Path command file wajib diberikan}"

if [[ ! -f "$COMMAND_FILE" ]]; then
  echo "Command file tidak ditemukan: $COMMAND_FILE" >&2
  exit 2
fi

COMMAND="$(cat "$COMMAND_FILE")"
echo "Remote execution: $JOB_ID"
echo "Node: $(hostname)"
echo "User: $(whoami)"
echo "Command: $COMMAND"
echo "Remote start: $(date '+%Y-%m-%d %H:%M:%S')"

bash -lc "$COMMAND"
rc=$?

echo "Remote finish: $(date '+%Y-%m-%d %H:%M:%S')"
rm -f -- "$COMMAND_FILE" "$0"
exit "$rc"
