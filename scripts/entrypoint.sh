#!/bin/sh
# Supervise dsh (loopback 3080) + Caddy (public $PORT).
# If either process dies, the container exits so Railway restarts it.
set -eu

export HOME="${HOME:-/data}"
export DSH_HOME="${DSH_HOME:-/data/.dsh}"
export DSH_WORKSPACE="${DSH_WORKSPACE:-/data/workspace}"
PORT="${PORT:-8080}"
export PORT

: "${DSH_USERNAME:?Set DSH_USERNAME in Railway variables}"
: "${DSH_PASSWORD:?Set DSH_PASSWORD in Railway variables}"

# Volume ownership fix, then drop privileges for the real processes.
if [ "$(id -u)" = "0" ]; then
  mkdir -p "$DSH_HOME" "$DSH_WORKSPACE" /run/dsh
  chown -R dsh:dsh /data /run/dsh 2>/dev/null || true
  exec runuser -u dsh -- "$0" "$@"
fi

mkdir -p "$DSH_HOME" "$DSH_WORKSPACE" /run/dsh
cd "$DSH_WORKSPACE"

DSH_LOG=/run/dsh/dsh.log
: > "$DSH_LOG"
chmod 600 "$DSH_LOG"

# dsh stdout carries the tokenized startup URL: keep it in a private
# file, never in container logs. stderr is safe to surface.
# No --public-url/--trusted-host: Caddy presents a loopback Host and
# Origin upstream, so dsh only ever sees its own loopback authority.
node --expose-internals "$(command -v dsh)" --profile web --no-open --port 3080 >"$DSH_LOG" 2>/tmp/dsh-stderr.log &
DSH_PID=$!
tail -n +1 -f /tmp/dsh-stderr.log >&2 &
TAIL_PID=$!

cleanup() {
  kill "$DSH_PID" "${CADDY_PID:-}" "$TAIL_PID" 2>/dev/null || true
}
trap 'cleanup; exit 143' TERM INT

# Wait for the launch token in the startup URL (max ~120s).
TOKEN=""
i=0
while [ $i -lt 120 ]; do
  if ! kill -0 "$DSH_PID" 2>/dev/null; then
    echo "dsh exited during startup" >&2
    exit 1
  fi
  TOKEN="$(grep -oE '[?&]token=[A-Za-z0-9._~-]+' "$DSH_LOG" | head -n 1 | cut -d= -f2 || true)"
  [ -n "$TOKEN" ] && break
  i=$((i + 1))
  sleep 1
done
if [ -z "$TOKEN" ]; then
  echo "Timed out waiting for dsh launch token" >&2
  cleanup
  exit 1
fi

# Exchange the launch token for the signed session cookie over
# loopback, before Caddy starts. The token goes to curl via stdin
# config (never argv, never logs); response headers land in a
# private file and only the cookie pair is kept, in memory.
# Expect 303 with Set-Cookie; retry while dsh finishes booting.
EXCHANGE_HEADERS=/run/dsh/exchange.headers
: > "$EXCHANGE_HEADERS"
chmod 600 "$EXCHANGE_HEADERS"
SESSION_COOKIE=""
i=0
while [ $i -lt 60 ]; do
  if ! kill -0 "$DSH_PID" 2>/dev/null; then
    echo "dsh exited during startup" >&2
    cleanup
    exit 1
  fi
  STATUS="$(printf 'url = "http://127.0.0.1:3080/?token=%s"\n' "$TOKEN" \
    | curl -s -K - -D "$EXCHANGE_HEADERS" -o /dev/null \
        -w '%{http_code}' || true)"
  if [ "$STATUS" = "303" ]; then
    SESSION_COOKIE="$(grep -i '^set-cookie:' "$EXCHANGE_HEADERS" \
      | head -n 1 | cut -d' ' -f2- | cut -d';' -f1 | tr -d '\r' || true)"
    case "$SESSION_COOKIE" in
      *=*) break ;;
      *) SESSION_COOKIE="" ;;
    esac
  fi
  i=$((i + 1))
  sleep 1
done
rm -f "$EXCHANGE_HEADERS"
unset TOKEN
if [ -z "$SESSION_COOKIE" ]; then
  echo "dsh launch token exchange failed; refusing to start proxy" >&2
  cleanup
  exit 1
fi

DSH_SESSION_COOKIE="$SESSION_COOKIE" CADDYFILE=/run/dsh/Caddyfile \
  /usr/local/bin/render-caddyfile.sh
unset SESSION_COOKIE

caddy run --config /run/dsh/Caddyfile --adapter caddyfile &
CADDY_PID=$!

echo "DeepSeek Harness ready on port ${PORT} (dsh loopback 3080)"

# Exit as soon as either supervised process dies.
while kill -0 "$DSH_PID" 2>/dev/null && kill -0 "$CADDY_PID" 2>/dev/null; do
  sleep 2
done
echo "A supervised process exited; shutting down" >&2
cleanup
exit 1
