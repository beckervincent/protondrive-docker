#!/usr/bin/env bash
set -euo pipefail
umask 077

: "${KEYRING_DIR:?KEYRING_DIR is required}"
: "${CACHE_DIR:?CACHE_DIR is required}"

die() {
  echo "entrypoint: $*" >&2
  exit 1
}

if [ "$(id -u)" -eq 0 ]; then
  [ "${ALLOW_ROOT_INIT:-0}" = "1" ] || die "refusing to run as root"
  # Root only repairs volume ownership and never reaches the CLI.
  mkdir -p "$KEYRING_DIR" "$CACHE_DIR"
  chown -R -h 1000:1000 "$KEYRING_DIR" "$CACHE_DIR"
  chmod 0700 "$KEYRING_DIR" "$CACHE_DIR"
  echo "entrypoint: ownership repaired, start again as 1000:1000"
  exit 0
fi

for dir in "$KEYRING_DIR" "$CACHE_DIR"; do
  [ -d "$dir" ] || die "$dir does not exist"
  [ -w "$dir" ] || die "$dir is not writable by uid $(id -u)"
done

# The key has no passphrase because scheduled backups run with nobody there to type one.
init_store() {
  if [ -f "$PASSWORD_STORE_DIR/.gpg-id" ]; then
    return
  fi
  mkdir -p "$GNUPGHOME"
  if ! gpg --batch --list-secret-keys protondrive-docker >/dev/null 2>&1; then
    gpg --batch --quiet --passphrase '' --quick-generate-key protondrive-docker default default never
  fi
  pass init protondrive-docker >/dev/null
}

case "${1:-}" in
  login)
    shift
    init_store
    exec proton-drive auth login "$@"
    ;;
  version)
    exec proton-drive version
    ;;
  backup)
    exec /usr/local/bin/backup.sh
    ;;
  auth | filesystem | sharing | invitation | album | photo | takeout | help | --help | -h)
    exec proton-drive "$@"
    ;;
  *)
    die "usage: login | version | backup | <proton-drive subcommand> [args]"
    ;;
esac
