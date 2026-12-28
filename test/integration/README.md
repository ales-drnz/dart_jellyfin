# Integration tests

This directory holds the integration test suite for `dart_jellyfin`.
The tests exercise a real Jellyfin server running locally in Docker,
seeded with a small royalty-free media library.

The lightweight watchdog at
[`../spec_drift_watchdog_test.dart`](../spec_drift_watchdog_test.dart)
does not require Docker: it compares the pinned document with the
upstream one, is tagged `network`, and runs with
`dart test -P network test/spec_drift_watchdog_test.dart` (and weekly in
CI). The Docker-backed
integration suite below is tagged `integration` and skipped by a plain
`dart test`; the `integration` preset runs it, one file at a time.

## Quick start

1. Install Docker (Desktop, OrbStack, Colima, anything that gives
   you a working `docker compose`).
2. Copy `.env.test.example` to `.env.test`. The defaults work as-is
   for Jellyfin; no external account is needed.
3. Run the bootstrap. It generates the seed media, brings the stack
   up, drives the first-run wizard, creates the admin user, adds the
   library and triggers a scan:

   ```sh
   dart run test/integration/bootstrap.dart
   ```

   Don't run `docker compose up` yourself beforehand. The compose file
   bind-mounts `./seed/jellyfin`, and Docker creates a missing
   bind-mount source directory as **root** — after which the bootstrap
   can't write the seed media into it. The bootstrap creates those
   directories as your user *before* it brings the stack up, which is
   why the order matters. (Rootless Docker doesn't have this problem.)

   If you already hit it, hand the directory back and re-run:

   ```sh
   sudo chown -R "$USER" test/integration/seed
   ```

4. Run the integration tests:

   ```sh
   dart test -P integration                      # everything, serially
   dart test -P integration test/integration     # the integration suites only
   ```

5. Tear down when done:

   ```sh
   docker compose down       # keeps volumes (~30s next start)
   docker compose down -v    # removes the containers and the network
   ```

   The server's state lives in `volumes/`, a bind mount that
   `down -v` leaves in place. To start from a fresh server, stop the
   stack and delete it (it belongs to root when the Docker daemon
   created it):

   ```sh
   docker compose down
   docker run --rm -v "$PWD/volumes:/v" alpine rm -rf /v/jellyfin
   rm -f .bootstrap-cache.json
   ```

## What's tested

The integration suite focuses on the consumer-facing surface of the
library — roughly 30-40 endpoints across:

- Authentication and session lifecycle (`user`)
- Library browsing (`library`, `items`, `tvShows`, `movies`)
- Search (`search`)
- Image URLs and bytes fetch (`images`)
- Playback reporting (`playback`)
- Sessions (`sessions`)
- Filters, streaming options and live TV timers, on films, shows and a
  TV guide that the bootstrap generates (`parameters`): each one has to
  change the answer, not just be accepted

Destructive admin endpoints (deleteLibrary, uninstallPlugin, …) and
hardware-dependent endpoints (Live TV tuner discovery) are not
exercised.

## In CI

These tests need Docker, several minutes per cold start, and a local
network port, so they do not run on every push. The `integration` job
of `.github/workflows/ci.yml` runs them every week, and on demand
(Actions → CI → Run workflow, with "integration" ticked). The spec
coverage check and the contract test are the lightweight counterparts
and run on every `dart test`.
