# check=skip=SecretsUsedInArgOrEnv
# The release workflow overrides BASE_IMAGE with the current digest of the same tag.
ARG BASE_IMAGE=docker.io/library/debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979
# hadolint ignore=DL3006
FROM ${BASE_IMAGE}

ARG CLI_VER
ARG CLI_ARCH
ARG CLI_SHA512

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

# Debian removes superseded package versions from its mirrors, so apt pins break rebuilds.
# Debian also ships a system user named backup (34:34), which is replaced here.
# hadolint ignore=DL3008
RUN : "${CLI_VER:?build arg required}" "${CLI_ARCH:?build arg required}" "${CLI_SHA512:?build arg required}"; \
    case "$(dpkg --print-architecture):${CLI_ARCH}" in \
      amd64:x64|amd64:x64-baseline|arm64:arm64) ;; \
      *) echo "CLI_ARCH ${CLI_ARCH} does not match the image platform" >&2; exit 1 ;; \
    esac; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl gnupg pass tini; \
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 -o /usr/local/bin/proton-drive \
      "https://proton.me/download/drive/cli/${CLI_VER}/linux-${CLI_ARCH}/proton-drive"; \
    echo "${CLI_SHA512}  /usr/local/bin/proton-drive" | sha512sum -c -; \
    chmod 0755 /usr/local/bin/proton-drive; \
    apt-get purge -y --auto-remove curl; \
    rm -rf /var/lib/apt/lists/* /var/log/apt /var/log/dpkg.log; \
    userdel backup; \
    if getent group backup >/dev/null; then groupdel backup; fi; \
    groupadd -g 1000 backup; \
    useradd -u 1000 -g 1000 -m -s /bin/bash backup; \
    install -d -m 0700 -o 1000 -g 1000 /state /state/keyring /state/cache

COPY --chmod=0755 docker/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY --chmod=0755 scripts/backup.sh /usr/local/bin/backup.sh

# These values are paths and a store type, never credentials.
# hadolint ignore=DL3064
ENV PROTON_DRIVE_CREDENTIALS_STORE=pass \
    KEYRING_DIR=/state/keyring \
    CACHE_DIR=/state/cache \
    GNUPGHOME=/state/keyring/.gnupg \
    PASSWORD_STORE_DIR=/state/keyring/.password-store \
    PROTON_DRIVE_CACHE_DIR=/state/cache \
    BACKUP_SRC_DIR=/source

USER 1000:1000
# The CLI ignores Ctrl+C and docker stop when it runs as PID 1.
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint.sh"]
