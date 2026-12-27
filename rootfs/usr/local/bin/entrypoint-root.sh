#!/bin/sh

set -eu

# Run as root and drops privileges before executing user entrypoint.

PUID="${PUID:-1001}"
PGID="${PGID:-1001}"

echo "INFO: Running container as user backup with UID: $PUID and GID: $PGID"

# Update the backup user and group IDs in /etc/passwd and /etc/group to match the provided PUID and PGID.
sed -i -E "s/^backup:([^:]*):[0-9]+:/backup:\1:${PGID}:/" /etc/group
sed -i -E "s/^backup:([^:]*):[0-9]+:[0-9]+:/backup:\1:${PUID}:${PGID}:/" /etc/passwd

# Create user runtime directory.
mkdir -p -m 700 /run/user/backup
chown backup:backup /run/user/backup

# Adjust permissions on volumes
if [ "$(stat -c %U:%G /keys)" != "backup:backup" ]; then
    chown backup:backup /keys
fi
if [ "$(stat -c %U:%G /backup)" != "backup:backup" ]; then
    chown backup:backup /backup
fi

exec su-exec backup /usr/local/bin/entrypoint.sh "$@"
