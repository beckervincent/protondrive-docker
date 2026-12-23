#!/usr/bin/env bash
set -euo pipefail

: "${BACKUP_SRC_DIR:?BACKUP_SRC_DIR is required}"
: "${PROTON_TARGET_PATH:?PROTON_TARGET_PATH is required}"

lock_file="${CACHE_DIR:-/state/cache}/backup.lock"

exec 9>"$lock_file"
if ! flock -n 9; then
  echo "backup: another run holds the lock, nothing to do"
  exit 0
fi

if [ ! -d "$BACKUP_SRC_DIR" ] || [ ! -r "$BACKUP_SRC_DIR" ]; then
  echo "backup: source directory is missing or unreadable" >&2
  exit 1
fi

# Docker creates a missing bind source as an empty directory, so empty means a lost mount.
if [ -z "$(find "$BACKUP_SRC_DIR" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
  echo "backup: source directory is empty, check the host mount" >&2
  exit 1
fi

echo "backup: start $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "backup: target $PROTON_TARGET_PATH"
if items="$(find "$BACKUP_SRC_DIR" -mindepth 1 -printf . 2>/dev/null | wc -c)"; then
  echo "backup: items $items"
else
  echo "backup: items unknown, some source paths are unreadable"
fi

# --json turns off interactive conflict prompts and per-file name output.
rc=0
proton-drive filesystem upload \
  --json \
  --file-conflict-strategy create-new-revision \
  --folder-conflict-strategy merge \
  "$BACKUP_SRC_DIR" "$PROTON_TARGET_PATH" </dev/null || rc=$?

echo "backup: end $(date -u +%Y-%m-%dT%H:%M:%SZ) status $rc"
exit "$rc"
