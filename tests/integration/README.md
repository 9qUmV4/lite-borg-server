# Container integration test

This test builds and runs the Lite Borg Server container together with a Borg
client container. It checks that the server starts, reloads its configuration,
and serves Borg repositories over SSH with the configured repository
restrictions.

## Requirements

- Docker Engine
- Docker Compose v2.20 or newer

## Run locally

From the repository root, run:

```sh
./tests/integration/run.sh
```

The script builds both images, generates two `mldsa44-ed25519` client key pairs
inside the client container, and creates a temporary configuration and test
payload. It then starts the services and waits for the server's SSH healthcheck
to pass, verifies that startup loaded the config, reloads it as the `backup`
user, and runs the Borg client checks.

The keys and test configuration are created in a temporary directory, not
stored in the repository. On exit, the script stops the services, removes the
Compose volumes, and deletes the temporary files.

## Test cases

The test verifies that:

1. The server container starts, its SSH healthcheck passes, and startup loads
   the repository config.
2. The startup-loaded authorized-key entries restrict each key to its
   configured repository, including `--append-only` for the append-only
   repository, and the running container's config can be reloaded.
3. The append-only key can initialize a repository, create an archive, restore
   a file with the expected content, and run `borg check`.
4. The standard key can initialize a repository and create an archive.
5. Each key is denied access to the other repository.

The append-only assertion checks that the configured SSH key invokes Borg with
`--append-only`; it does not test recovery after archive deletion or compaction.

## Continuous integration

The `Container integration tests` workflow runs on pushes to every branch. The
container publishing workflow also calls these tests before publishing a
SemVer-tagged image.
