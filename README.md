# protondrive-docker

Back up a folder to Proton Drive from any Linux box or NAS that runs Docker.

It's the [official Proton Drive CLI](https://proton.me/support/drive-cli) in a small Debian image, plus a script that makes it behave in a cron job. You log in once in your browser, and after that it runs by itself.

This is a hobby project. It isn't made or endorsed by Proton.

## Quick start

You only need Docker. No compose, no config files.

**1. Log in.** This prints a link. Open it on any device, sign in, and leave the terminal open until it says you're done.

```sh
docker run -it --rm -v protondrive-state:/state beckervincent/protondrive-docker login
```

**2. Create a folder for your backups** (or use one you already have):

```sh
docker run --rm -v protondrive-state:/state beckervincent/protondrive-docker \
  filesystem create-folder /my-files Backups
```

**3. Back something up.** Change `/home/me/Documents` to whatever you want to keep safe:

```sh
docker run --rm \
  --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges:true \
  -v protondrive-state:/state \
  -v /home/me/Documents:/source:ro \
  -e PROTON_TARGET_PATH=/my-files/Backups \
  beckervincent/protondrive-docker backup
```

Your files show up in Proton Drive under `Backups/source`. The third line isn't required, but it takes away everything a backup doesn't need, so I'd leave it in.

To run it every night, put that last command in your crontab. Add `--pull always` right after `docker run` and it gets the newest image each time.

## With compose

```sh
git clone https://github.com/beckervincent/protondrive-docker
cd protondrive-docker
cp .env.example .env    # then edit the two paths
docker compose run --rm backup login
docker compose run --rm backup backup
```

It uses the same `protondrive-state` volume as the commands above, so if you already logged in there, you can skip that step.

If you want systemd timers and automatic image updates on your server, the [runbook](docs/RUNBOOK.md) walks you through it.

## Good to know

- **It never deletes anything in Proton Drive.** If you delete a file locally, the copy in your Drive stays. Changed files get a new revision, and unchanged ones are skipped.
- **The container runs as user 1000.** If your files belong to someone else and aren't readable by others, those files fail and the run exits with an error.
- **An empty source folder counts as an error.** That's usually a drive that didn't mount, and you'd want to hear about it.
- **Two backups won't run at once.** The second one notices and quits.
- **Try a restore before you rely on this.** There's a short [restore test](docs/RUNBOOK.md#restore-test) in the runbook. Goes for any backup, really.

Any other command from the Proton CLI works too:

```sh
docker run --rm -v protondrive-state:/state beckervincent/protondrive-docker filesystem list /my-files
```

## Versions

Tags match the Proton Drive CLI version inside.

| Tag | What you get |
| --- | --- |
| `latest` | Newest CLI on the newest Debian base. This one moves. |
| `0.9.0` | That CLI version. Locked on Docker Hub, never changes. |
| `0.9.0-20270115.42` | Same CLI, rebuilt later because Debian shipped fixes. Also locked. |

All of them work on amd64 and arm64, and Docker picks the right one. On Docker Hub you'll also see tags ending in `-x64` and `-arm64`, those are the same images split up.

Every day a job checks for a new CLI or a new Debian base image, and if there is one, it builds, tests and publishes it. Docker won't update a copy you already have, so use `--pull always`, run `docker compose pull` before a backup, or set up the updater from the runbook.

The same images are on GitHub too. Use `ghcr.io/beckervincent/protondrive-docker` if you'd rather not pull from Docker Hub. Tags aren't locked there, so pin a digest if that matters to you.

## Where your login is stored

In the `protondrive-state` volume, encrypted with a GPG key that sits right next to it. Nobody is around to type a passphrase at 2 am, so the key doesn't have one. In practice that means whoever can read the volume can get into your Drive. Treat it like an SSH key.

To log out and wipe it:

```sh
docker run --rm -v protondrive-state:/state beckervincent/protondrive-docker auth logout
docker volume rm protondrive-state
```

## Checking the image

Each build checks the CLI against the SHA-512 Proton publishes. The images are signed by GitHub, so you can check that yours was really built from this repo:

```sh
gh attestation verify oci://index.docker.io/beckervincent/protondrive-docker:latest \
  --repo beckervincent/protondrive-docker
```

## Something broken?

Open an [issue](https://github.com/beckervincent/protondrive-docker/issues). Pull requests are welcome too, see [CONTRIBUTING](CONTRIBUTING.md). If it's a security problem, please [report it privately](SECURITY.md).

## License

[MIT](LICENSE). The Proton Drive CLI is made by Proton AG and is [MIT licensed](https://github.com/ProtonDriveApps/sdk/blob/main/LICENSE.md) as well.
