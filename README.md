# Lite Borg Server

Lite Borg Server hosts [Borg](https://borgbackup.readthedocs.io/en/stable/#what-is-borgbackup) repositories in a container and makes them
available to clients over SSH. Each configured SSH key is restricted to its
own repository.

## Features

- Per-repository SSH public keys and access restrictions
- Optional append-only repositories and storage quotas
- Runs the SSH/Borg service as an unprivileged user inside the container
- Configurable UID and GID for matching mounted-data ownership

## Quick start

Create `server-config/lite-borg-server.json` with your client public key:

```json
{
  "repositories": [
    {
      "name": "my-repo",
      "sshKey": "ssh-mldsa44-ed25519 <your-client-public-key>",
      "appendOnly": true,
      "storageQuota": "10G"
    }
  ]
}
```

Replace the key placeholder with a complete, one-line OpenSSH public key. The
configuration file must be named `lite-borg-server.json`.

Run the server with persistent Docker volumes:

```sh
docker run -d --name lite-borg-server \
  -p 2222:2222 \
  -v "$PWD/server-config:/config:ro" \
  -v borg-backup:/backup \
  -v borg-keys:/keys \
  ghcr.io/9qumv4/lite-borg-server:latest
```

The server listens on SSH port `2222`. `/backup` stores repositories and
`/keys` stores the server's SSH host keys. The container validates and loads
the repository configuration automatically on startup. To apply configuration
changes to a running container, run:

```sh
docker exec --user backup lite-borg-server /usr/local/bin/reload.sh
```

The `backup` user defaults to UID and GID `1001`. To match it to your
non-root host user for bind-mounted data, add these flags to `docker run`:

```sh
-e PUID="$(id -u)" -e PGID="$(id -g)"
```

### Build from source

To build the image locally instead, run this from the repository root:

```sh
docker build -t lite-borg-server .
```

Then replace `ghcr.io/9qumv4/lite-borg-server:latest` in the `docker run`
command above with `lite-borg-server`.

## Configuration

Each repository requires a `name` and an OpenSSH public `sshKey`. Names should
be unique and may contain letters, numbers, dots, underscores, and hyphens.
Set `appendOnly` to `true` to enable append-only access, and optionally set
`storageQuota` (for example, `"10G"`). See the
[configuration schema](rootfs/usr/local/bin/config.schema) for all accepted
fields and formats.

## Tests

Run the container integration tests with Docker Engine and Docker Compose v2.20
or newer:

```sh
./tests/integration/run.sh
```

See the [integration test guide](tests/integration/README.md) for details.

## AI assistance

GitHub Copilot was used in this project, and all Copilot-assisted work was
reviewed by a human.

## License

[MIT](LICENSE)
