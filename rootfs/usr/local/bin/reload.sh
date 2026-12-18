#!/bin/sh

set -eu

# Check that this file is executed as user backup
if [ "$(id -un)" != "backup" ]; then
    echo "ERROR: Reload must be executed as user backup." >&2
    exit 1
fi

CONFIG_FILE="/config/lite-borg-server.json"
SCHEMA_FILE="/usr/local/bin/config.schema"
AUTHORIZED_KEYS="/run/user/backup/authorized_keys"
REPOSITORIES_PATH="/backup"

if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: Configuration file not found: $CONFIG_FILE" >&2
    exit 1
fi

if ! check-jsonschema --quiet --schemafile "$SCHEMA_FILE" "$CONFIG_FILE"; then
    exit 1
fi

jq -r '
    .repositories[]
    | select(.sshKey | test("^(ssh-(ed25519|rsa|dss)|ecdsa-sha2-nistp[0-9]+|sk-ssh-ed25519@openssh\\.com|sk-ecdsa-sha2-nistp[0-9]+) "))
    | "WARNING: Repository \(.name) uses a key that is not quantum secure (\(.sshKey | split(" ")[0]))."
' "$CONFIG_FILE" >&2

mkdir -p "$REPOSITORIES_PATH"

umask 077
TEMP_FILE="$(mktemp "${AUTHORIZED_KEYS}.tmp.XXXXXX")"
trap 'rm -f "$TEMP_FILE"' EXIT HUP INT TERM
chmod 600 "$TEMP_FILE"

jq -r '
    .repositories[]
    | "command=\"borg serve"
      + " --restrict-to-repository /backup/" + .name
      + (if (.appendOnly // false) then " --append-only" else "" end)
      + (if has("storageQuota") then " --storage-quota " + .storageQuota else "" end)
      + "\",restrict " + .sshKey
' "$CONFIG_FILE" >"$TEMP_FILE"

mv "$TEMP_FILE" "$AUTHORIZED_KEYS"
trap - EXIT HUP INT TERM
