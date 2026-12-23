#!/usr/bin/env bash
set -euo pipefail

env_file="${ENV_FILE:-/etc/proton-backup/.env}"

read_key() {
  sed -n "s/^$1=//p" "$env_file" | tail -n 1
}

pinned="$(read_key PINNED_IMAGE)"
current="$(read_key BACKUP_IMAGE)"

if [ -z "$pinned" ]; then
  echo "pull-digest: PINNED_IMAGE is not set in $env_file" >&2
  exit 1
fi

digest="$(docker pull "$pinned" | sed -n 's/^Digest: \(sha256:[0-9a-f]\{64\}\)$/\1/p')"
if [ -z "$digest" ]; then
  echo "pull-digest: registry returned no digest for $pinned" >&2
  exit 1
fi

repo="${pinned%@*}"
# A colon after the last slash is a tag, an earlier one is a registry port.
case "${repo##*/}" in
  *:*) repo="${repo%:*}" ;;
esac
resolved="$repo@$digest"

if [ "$resolved" = "$current" ]; then
  echo "pull-digest: unchanged $resolved"
  exit 0
fi

docker run --rm --network none --read-only --cap-drop ALL \
  --security-opt no-new-privileges:true \
  --tmpfs /state/keyring:uid=1000,gid=1000 --tmpfs /state/cache:uid=1000,gid=1000 \
  "$resolved" --help >/dev/null

# The rename must stay on one filesystem to be atomic.
tmp="$(mktemp "$env_file.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
sed '/^BACKUP_IMAGE=/d' "$env_file" >"$tmp"
if [ -s "$tmp" ] && [ -n "$(tail -c 1 "$tmp")" ]; then
  echo >>"$tmp"
fi
printf 'BACKUP_IMAGE=%s\n' "$resolved" >>"$tmp"
chmod 0600 "$tmp"
mv "$tmp" "$env_file"

echo "pull-digest: previous ${current:-none}"
echo "pull-digest: current $resolved"

systemctl daemon-reload
systemctl try-restart proton-backup.timer
