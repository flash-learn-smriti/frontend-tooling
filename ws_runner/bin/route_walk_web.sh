#!/usr/bin/env zsh
set -euo pipefail

(( $# >= 4 )) || { echo 'Usage: route_walk_web.sh <driver> <defines-file> <sizes> <target>...' >&2; exit 2; }
DRIVER=$1
DEFINES_FILE=$2
SIZES=$3
shift 3
SIZE_DEFINE=()
[[ -n "$SIZES" ]] && SIZE_DEFINE=("--dart-define=WALK_SIZES=$SIZES") || true
BACKEND_DEFINE=()
WEB_HOSTNAME=127.0.0.1
if [[ -n "${WALK_BACKEND_URL:-}" ]]; then
    if [[ "$WALK_BACKEND_URL" =~ '^http://(localhost|127\.0\.0\.1)(:[0-9]+)?/?$' ]]; then
        WEB_HOSTNAME=$match[1]
    else
        echo 'Error: WALK_BACKEND_URL must use an HTTP localhost or 127.0.0.1 origin for web walks' >&2
        exit 2
    fi
    BACKEND_DEFINE=("--dart-define=WALK_BACKEND_URL=$WALK_BACKEND_URL")
fi
TRACE_DEFINE=()
[[ -n "${WALK_TRACE_URL:-}" ]] && TRACE_DEFINE=("--dart-define=WALK_TRACE_URL=$WALK_TRACE_URL") || true
command -v chromedriver >/dev/null || { echo 'Error: chromedriver not found on PATH' >&2; exit 1; }
DRIVER_LOG=$(mktemp)
chromedriver --port=0 >"$DRIVER_LOG" 2>&1 &
DRIVER_PID=$!
trap 'kill ${FLUTTER_PID:-} 2>/dev/null || true; exit 130' INT
trap 'kill ${FLUTTER_PID:-} 2>/dev/null || true; exit 143' TERM
trap 'kill "$DRIVER_PID" 2>/dev/null || true; wait "$DRIVER_PID" 2>/dev/null || true; rm -f "$DRIVER_LOG"' EXIT
DRIVER_PORT=''
for attempt in {1..100}; do
    DRIVER_PORT=$(sed -n 's/.*ChromeDriver was started successfully on port \([0-9][0-9]*\)\..*/\1/p' "$DRIVER_LOG" | tail -n 1)
    [[ -n "$DRIVER_PORT" ]] && break
    kill -0 "$DRIVER_PID" 2>/dev/null || break
    sleep 0.1
done
[[ -n "$DRIVER_PORT" ]] || { echo 'Error: ChromeDriver did not start' >&2; cat "$DRIVER_LOG" >&2; exit 1; }
FAILED=0
for target in "$@"; do
    flutter drive --no-pub -d web-server "--web-hostname=$WEB_HOSTNAME" --wasm --no-web-resources-cdn --headless --driver-port "$DRIVER_PORT" --driver "$DRIVER" --target "$target" "--dart-define-from-file=$DEFINES_FILE" "${SIZE_DEFINE[@]}" "${TRACE_DEFINE[@]}" "${BACKEND_DEFINE[@]}" &
    FLUTTER_PID=$!
    wait "$FLUTTER_PID" || FAILED=1
    FLUTTER_PID=''
done
exit "$FAILED"
