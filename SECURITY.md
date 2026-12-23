# Security

Found a way to leak someone's login, tamper with the image, or something else that shouldn't be public yet? Please don't open an issue. Use the [private report form](https://github.com/beckervincent/protondrive-docker/security/advisories/new) instead.

Tell me what you did and what happened. A rough description is fine. I do this in my spare time, so give me a few days to reply.

Only the `latest` image gets fixes. Older version tags are locked and stay as they were.

Bugs in the Proton Drive CLI itself should go to [Proton](https://proton.me/security/bug-bounty).

## How releases are protected

- Images are built on GitHub's own runners, never on a private machine.
- Pull requests are built and tested without access to any secrets.
- The Docker Hub token is only available to the publish job, and only on `main`.
- Actions are pinned to full commit hashes, and the CLI is checked against Proton's SHA-512.
- Version tags on Docker Hub are locked. `latest` has to move, so pin a digest if you want to be strict.
- Every release has a signed build attestation. The README shows how to check it.
