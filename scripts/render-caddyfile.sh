#!/bin/sh
# Render the Caddyfile. Inputs (environment):
#   PORT            public listen port (default 8080)
#   DSH_USERNAME    basic-auth user (required)
#   DSH_PASSWORD    basic-auth password (required, hashed here)
#   DSH_LAUNCH_TOKEN  process token captured from dsh startup (required)
#   CADDYFILE       output path (default /run/dsh/Caddyfile)
set -eu

: "${DSH_USERNAME:?DSH_USERNAME is required}"
: "${DSH_PASSWORD:?DSH_PASSWORD is required}"
: "${DSH_LAUNCH_TOKEN:?DSH_LAUNCH_TOKEN is required}"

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
	encode zstd gzip

	# Unauthenticated health probe. Returns 200 only when the dsh
	# upstream answers (any of its normal root statuses); a dead
	# upstream surfaces as a proxy error instead.
	handle /healthz {
		reverse_proxy 127.0.0.1:3080 {
			rewrite * /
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

		# First visit carries no session cookie: inject the launch
		# token server-side so the browser exchanges it for the
		# signed session cookie without the user hunting logs.
		# Later visits send the cookie and pass through untouched,
		# which also avoids a token redirect loop on reload.
		@first_visit {
			path /
			not header Cookie *
		}
		rewrite @first_visit /?token=${DSH_LAUNCH_TOKEN}

		# Preserve the browser-facing Host and Origin: dsh checks
		# them against --trusted-host. WebSocket upgrades pass
		# through Caddy by default.
		reverse_proxy 127.0.0.1:3080
	}
}
EOF
chmod 600 "$OUT"
