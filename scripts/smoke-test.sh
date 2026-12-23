#!/usr/bin/env bash
set -euo pipefail

image="${1:?usage: smoke-test.sh IMAGE PLATFORM CLI_VERSION}"
platform="${2:?platform is required}"
cli_ver="${3:?CLI version is required}"

volume="smoke-$$"
trap 'docker volume rm -f "$volume" >/dev/null' EXIT

run() {
  docker run --rm --platform "$platform" --read-only --cap-drop ALL \
    --security-opt no-new-privileges:true --tmpfs /tmp:rw,noexec,nosuid,size=256m \
    -v "$volume:/state" "$@"
}

version="$(run "$image" version)"
echo "$version"
grep -qF "cli-drive@$cli_ver" <<<"$version"

help="$(run "$image" --help)"
grep -qF 'filesystem upload' <<<"$help"

# On an empty volume this also covers the key and pass setup.
id="$(docker run -d --platform "$platform" --read-only --cap-drop ALL \
  --security-opt no-new-privileges:true --tmpfs /tmp:rw,noexec,nosuid,size=256m \
  -v "$volume:/state" "$image" login)"
for _ in {1..60}; do
  login="$(docker logs "$id" 2>&1)"
  [[ "$login" == *https://account.proton.me/* ]] && break
  sleep 1
done
# A waiting login has to stop when asked. 137 means it had to be killed.
docker stop -t 20 "$id" >/dev/null
code="$(docker inspect -f '{{.State.ExitCode}}' "$id")"
docker rm "$id" >/dev/null
[[ "$login" == *https://account.proton.me/* ]]
[ "$code" != 137 ]

run --entrypoint bash "$image" -c 'echo probe | pass insert -m probe >/dev/null'
[ "$(run --entrypoint pass "$image" show probe)" = probe ]

# Without a session the upload has to fail, not report success.
if run -v "$PWD:/source:ro" -e PROTON_TARGET_PATH=/my-files/test "$image" backup; then
  echo "backup succeeded without a login" >&2
  exit 1
fi

if docker run --rm --platform "$platform" --user 0:0 "$image" version; then
  echo "image ran as root" >&2
  exit 1
fi
echo "smoke test passed for $platform"
