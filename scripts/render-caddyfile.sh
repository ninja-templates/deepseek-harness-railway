#!/bin/sh
# Render the Caddyfile. Inputs (environment):
#   PORT              public listen port (default 8080)
#   DSH_USERNAME      basic-auth user (required)
#   DSH_PASSWORD      basic-auth password (required, hashed here)
#   DSH_SESSION_COOKIE  cookie pair from the loopback token exchange
#                     in entrypoint.sh (required, never logged)
#   CADDYFILE         output path (default /run/dsh/Caddyfile)
set -eu

: "${DSH_USERNAME:?DSH_USERNAME is required}"
: "${DSH_PASSWORD:?DSH_PASSWORD is required}"
: "${DSH_SESSION_COOKIE:?DSH_SESSION_COOKIE is required}"

PORT="${PORT:-8080}"
OUT="${CADDYFILE:-/run/dsh/Caddyfile}"
HASH="$(caddy hash-password --plaintext "$DSH_PASSWORD")"

umask 077
cat > "$OUT" <<EOF
{
	admin off
	auto_https off
}

:${PORT} {
	# Unauthenticated health probe. Returns 200 only when the dsh
	# upstream answers (any of its normal root statuses); a dead
	# upstream surfaces as a proxy error instead.
	handle /healthz {
		rewrite * /
		reverse_proxy 127.0.0.1:3080 {
			header_up Host 127.0.0.1:3080
			@alive status 200 301 302 401 403
			handle_response @alive {
				respond "ok" 200
			}
		}
	}

	handle {
		basic_auth {
			${DSH_USERNAME} ${HASH}
		}

		# dsh only ever sees its loopback authority: Host and Origin
		# are rewritten to 127.0.0.1:3080, the session cookie from
		# the entrypoint token exchange is injected server-side,
		# and the browser's Authorization/Referer never reach dsh.
		# Set-Cookie is stripped on the way back so the session
		# cookie never reaches the browser. flush_interval -1 keeps
		# streaming (SSE/WebSocket) unbuffered.
		reverse_proxy 127.0.0.1:3080 {
			header_up Host 127.0.0.1:3080
			header_up Origin http://127.0.0.1:3080
			header_up Cookie "${DSH_SESSION_COOKIE}"
			header_up -Authorization
			header_up -Referer
			header_up -Sec-Fetch-Site
			header_up -Sec-Fetch-Mode
			header_up -Sec-Fetch-Dest
			header_up -Sec-Fetch-User
			header_up -X-Forwarded-Host
			header_up -X-Forwarded-Proto
			header_up -X-Forwarded-For
			header_up -Forwarded
			header_down -Set-Cookie
			flush_interval -1
		}
	}
}
EOF
chmod 600 "$OUT"
