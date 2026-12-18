#!/bin/sh

set -eu

APPEND_ONLY_REPO="ssh://backup@server:2222//backup/append-only"
STANDARD_REPO="ssh://backup@server:2222//backup/standard"

set_identity() {
    BORG_RSH="ssh -i $1 -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"
    export BORG_RSH
}

set_identity /test/append-only-key
borg init --encryption=none "$APPEND_ONLY_REPO"
borg create "$APPEND_ONLY_REPO::first-backup" /test/data

if ! borg list --short "$APPEND_ONLY_REPO" | grep -Fqx "first-backup"; then
    echo "ERROR: The append-only repository did not retain the created archive." >&2
    exit 1
fi

restored_payload="$(borg extract --stdout "$APPEND_ONLY_REPO::first-backup" test/data/payload.txt)"
if [ "$restored_payload" != "container integration test payload" ]; then
    echo "ERROR: The restored archive content does not match the source." >&2
    exit 1
fi

borg check "$APPEND_ONLY_REPO"
echo "PASS: Borg can initialize, back up, restore, and check a repository."

set_identity /test/standard-key
borg init --encryption=none "$STANDARD_REPO"
borg create "$STANDARD_REPO::standard-backup" /test/data

if ! borg list --short "$STANDARD_REPO" | grep -Fqx "standard-backup"; then
    echo "ERROR: The standard repository did not retain the created archive." >&2
    exit 1
fi

set_identity /test/append-only-key
if borg list "$STANDARD_REPO" >/dev/null 2>&1; then
    echo "ERROR: The append-only key accessed a repository outside its restriction." >&2
    exit 1
fi

set_identity /test/standard-key
if borg list "$APPEND_ONLY_REPO" >/dev/null 2>&1; then
    echo "ERROR: A key not authorized for the append-only repository accessed it." >&2
    exit 1
fi

echo "PASS: SSH keys are restricted to their configured repositories."
