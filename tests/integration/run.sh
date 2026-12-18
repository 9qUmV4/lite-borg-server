#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TEST_WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/lite-borg-integration.XXXXXX")"
export TEST_WORKDIR

PROJECT_NAME="liteborgtest$(basename "$TEST_WORKDIR" | tr '[:upper:]' '[:lower:]' | tr -cd '[:alnum:]')"
COMPOSE=(docker compose --project-name "$PROJECT_NAME" --file "$SCRIPT_DIR/compose.yaml")

cleanup() {
    local exit_status=$?
    trap - EXIT
    "${COMPOSE[@]}" down --volumes --remove-orphans >/dev/null 2>&1 || true
    rm -f -- \
        "$TEST_WORKDIR/append-only-key" \
        "$TEST_WORKDIR/append-only-key.pub" \
        "$TEST_WORKDIR/standard-key" \
        "$TEST_WORKDIR/standard-key.pub" \
        "$TEST_WORKDIR/config/lite-borg-server.json" \
        "$TEST_WORKDIR/data/payload.txt"
    rmdir \
        "$TEST_WORKDIR/config" \
        "$TEST_WORKDIR/data" \
        "$TEST_WORKDIR" >/dev/null 2>&1 || true
    exit "$exit_status"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir -m 755 "$TEST_WORKDIR/config" "$TEST_WORKDIR/data"

"${COMPOSE[@]}" build server client
"${COMPOSE[@]}" run --rm --no-deps client \
    "ssh-keygen -q -t mldsa44-ed25519 -N '' -C append-only-test -f /test/append-only-key && ssh-keygen -q -t mldsa44-ed25519 -N '' -C standard-test -f /test/standard-key"

printf \
    '{"repositories":[{"name":"append-only","sshKey":"%s","appendOnly":true},{"name":"standard","sshKey":"%s"}]}\n' \
    "$(cat "$TEST_WORKDIR/append-only-key.pub")" \
    "$(cat "$TEST_WORKDIR/standard-key.pub")" \
    >"$TEST_WORKDIR/config/lite-borg-server.json"
chmod 644 "$TEST_WORKDIR/config/lite-borg-server.json"

printf '%s\n' "container integration test payload" >"$TEST_WORKDIR/data/payload.txt"

"${COMPOSE[@]}" up --detach --wait --wait-timeout 30 server client || {
    echo "ERROR: The container SSH server did not become healthy." >&2
    "${COMPOSE[@]}" logs server >&2 || true
    exit 1
}
echo "PASS: The container starts and its SSH healthcheck passes."

"${COMPOSE[@]}" exec -T --user backup server /usr/local/bin/reload.sh
AUTHORIZED_KEYS="$("${COMPOSE[@]}" exec -T --user backup server cat /run/user/backup/authorized_keys)"

if ! grep -Fq 'command="borg serve --restrict-to-repository /backup/append-only --append-only",restrict' <<<"$AUTHORIZED_KEYS"; then
    echo "ERROR: The append-only repository key was not restricted as configured." >&2
    exit 1
fi

if ! grep -Fq 'command="borg serve --restrict-to-repository /backup/standard",restrict' <<<"$AUTHORIZED_KEYS"; then
    echo "ERROR: The standard repository key was not restricted as configured." >&2
    exit 1
fi
echo "PASS: Reload applies repository restrictions and append-only mode."

"${COMPOSE[@]}" exec -T client /bin/sh /usr/local/bin/client-tests.sh
