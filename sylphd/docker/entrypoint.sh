#!/bin/sh
# Starts the sylphd API on 127.0.0.1:8765 and Caddy on 0.0.0.0:8080.
#
# All arguments are passed to `sylphd serve`, e.g.
#   sylphd-gxit --db gtdb=/db/gtdb-r232-c200-dbv2.syl2db --meta /db/gtdb-r232.sqlite
#
# Environment:
#   SYLPHD_MAX_UPLOAD_MB  request body limit for sketches (default 2048)
#   GALAXY_SLOTS          number of concurrent profiling jobs (default 2)
set -eu

if [ "$#" -eq 0 ]; then
    echo "sylphd-gxit: no database given (expected: --db [NAME=]PATH [--meta PATH] ...)" >&2
    exit 64
fi

sylphd serve \
    --tcp 127.0.0.1:8765 \
    --max-upload-mb "${SYLPHD_MAX_UPLOAD_MB:-2048}" \
    --max-jobs "${GALAXY_SLOTS:-2}" \
    "$@" &
api_pid=$!

# Wait for the API before opening the web port, so the first page load in
# Galaxy does not show "server unreachable" while a large database loads.
i=0
until curl -sf -o /dev/null http://127.0.0.1:8765/health; do
    if ! kill -0 "$api_pid" 2>/dev/null; then
        echo "sylphd-gxit: sylphd serve exited during startup" >&2
        wait "$api_pid"
        exit 1
    fi
    i=$((i + 1))
    [ $((i % 30)) -eq 0 ] && echo "sylphd-gxit: still loading the database ($((i / 2)) s)" >&2
    sleep 0.5
done
echo "sylphd-gxit: API ready after $((i / 2)) s, starting the web app on :8080" >&2

# Galaxy runs the container as an unprivileged user without a usable HOME;
# keep Caddy's config autosave and storage in a writable place.
export XDG_CONFIG_HOME="${TMPDIR:-/tmp}/caddy-config" XDG_DATA_HOME="${TMPDIR:-/tmp}/caddy-data"

exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
