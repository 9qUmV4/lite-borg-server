#!/bin/sh

set -eu

# Generate the host keys if they do not exist.
if [ ! -f /keys/ssh_host_rsa_key ] || [ ! -f /keys/ssh_host_ecdsa_key ] || [ ! -f /keys/ssh_host_ed25519_key ]; then
    echo "INFO: No host keys found. Generating new host keys..."
    # We cannot use -A because it creates the key in /etc/ssh, which is read-only in the container. Instead, we generate the keys in /keys.
    ssh-keygen -q -N "" -t rsa -f /keys/ssh_host_rsa_key
    ssh-keygen -q -N "" -t ecdsa -f /keys/ssh_host_ecdsa_key
    ssh-keygen -q -N "" -t ed25519 -f /keys/ssh_host_ed25519_key
    ssh-keygen -q -N "" -t mldsa44-ed25519 -f /keys/ssh_host_mldsa44-ed25519_key
    echo "INFO: Host keys generated in /keys volume."
fi

# Check that the /backup volume is owned by the backup user and group. If not, throw an error and exit.
if [ "$(stat -c %U:%G /backup)" != "backup:backup" ]; then
    echo "ERROR: The /backup volume is not owned by the backup user and group. Please ensure that the volume is mounted with the correct ownership."
    exit 1
fi

# Check that the backup user has permissions on the /config volume. If not, throw an error and exit.
if [ ! -r /config ] || [ ! -x /config ]; then
    echo "ERROR: The backup user does not have permissions to access the /config volume."
    exit 1
fi

/usr/local/bin/reload.sh

exec "$@"
