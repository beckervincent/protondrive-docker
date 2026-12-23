# Runbook

How to run this on a server with systemd timers, so backups and image updates happen by themselves. If you just want to try it, the README is quicker.

You need Docker with the compose plugin. Run everything as root, from a clone of this repo.

## Set up the server

```sh
install -d -m 0750 /etc/proton-backup
install -m 0644 compose.yaml /etc/proton-backup/compose.yaml
install -m 0600 .env.example /etc/proton-backup/.env
install -m 0755 scripts/pull-digest.sh /usr/local/bin/pull-digest.sh
install -m 0644 deploy/*.service deploy/*.timer /etc/systemd/system/
systemctl daemon-reload
```

Edit the two paths in `/etc/proton-backup/.env`, then fetch the image:

```sh
systemctl start proton-update.service
```

That looks up what `PINNED_IMAGE` points to right now and saves the exact digest as `BACKUP_IMAGE`. Backups always run that digest.

Log in, and create the target folder if you don't have one yet:

```sh
cd /etc/proton-backup
docker compose run --rm backup login
docker compose run --rm backup filesystem create-folder /my-files Backups
```

Do one backup by hand and look at the result:

```sh
systemctl start proton-backup.service
journalctl -u proton-backup.service -n 50
```

If that worked, turn on the timers:

```sh
systemctl enable --now proton-backup.timer proton-update.timer
```

Backups run around 02:30 and update checks around 01:00. If the machine was off, they catch up at the next boot.

## Restore test

Do this once after setup, and again every few months. Pick any file you've backed up:

```sh
cd /etc/proton-backup
src=/home/me/Documents
file=path/to/some-file.txt

restore="$(mktemp -d)"
chown 1000:1000 "$restore"
docker compose run --rm -v "$restore:/restore" backup \
  filesystem download "/my-files/Backups/source/$file" /restore
sha256sum "$src/$file" "$restore/$(basename "$file")"
rm -r "$restore"
```

The two hashes should be the same.

## Go back to an older image

1. Find the old digest: `journalctl -u proton-update.service`
2. In `/etc/proton-backup/.env`, set both `PINNED_IMAGE` and `BACKUP_IMAGE` to it. If you only change `BACKUP_IMAGE`, the next update check puts you back on the new one.
3. Run `systemctl start proton-update.service`

Set `PINNED_IMAGE` back to `latest` when you want updates again.

## Keep the login in a folder instead of a volume

Create it with the right owner and set `STATE_DIR` in `.env`:

```sh
install -d -m 0700 -o 1000 -g 1000 /var/lib/proton-backup/state \
  /var/lib/proton-backup/state/keyring /var/lib/proton-backup/state/cache
echo 'STATE_DIR=/var/lib/proton-backup/state' >>/etc/proton-backup/.env
```

If the owner ever gets mixed up, this fixes it:

```sh
docker run --rm --user 0:0 --network none --read-only --cap-drop ALL \
  --cap-add CHOWN --cap-add FOWNER --cap-add DAC_OVERRIDE \
  -e ALLOW_ROOT_INIT=1 -v /var/lib/proton-backup/state:/state \
  beckervincent/protondrive-docker
```

## Maintainer notes

Releases need nobody. The `release` workflow runs every day and publishes when Proton or Debian ships something new. Merging a change to the Dockerfile or scripts publishes too, and you can start it by hand from the Actions tab.

- `HUB_USER` and `HUB_TOKEN` live in the `dockerhub-release` environment, which only `main` can use. The token can read and write but not delete.
- To replace the token: create a new one on Docker Hub, update `HUB_TOKEN`, start a release, then revoke the old one.
- Docker Hub locks every tag that starts with a digit.
- GitHub pauses scheduled workflows in public repos after 60 days without activity. If it emails you about that, press Enable in the Actions tab.
- Dependabot opens a pull request once a month to keep the pinned actions current.
