# AGENTS.md: DeepSeek Harness template record

Local record for Ahmed's Railway template. Community template, not
affiliated with DeepSeek. Built 2026-12-25, not pushed, not
published, not deployed at build time.

## Design decisions

- Title target: exactly "DeepSeek Harness" (gate open at research
  time; leader was suffixed, 46 active, 88% health).
- Own image, no community image dependency. Node 24, pinned
  `@deepseek-ai/dsh` via build arg `DSH_VERSION`, default
  0.4.0-alpha.1 (freshness). Switch to 0.3.0-rc.5 by build arg if
  alpha misbehaves on clone test. Never float latest: npm latest was
  0.3.0-rc.4, next 0.3.0-rc.5, alpha 0.4.0-alpha.1 on 2026-12-25.
- dsh engines require Node ^24.22.3 or >=26.13.1. Base
  node:24-bookworm-slim must resolve at or above 24.22.3 at build.
- dsh Web UI is loopback-only by design, port 3080, launch token in
  printed startup URL exchanged at root for a signed session cookie.
  Official proxy contract: preserve Host, forward WebSocket
  upgrades, --trusted-host names the browser authority,
  --public-url only advertises.
- Caddy basic auth on $PORT (8080 default). Entrypoint captures dsh
  stdout to a private file (token never in container logs), renders
  Caddyfile with server-side token injection on first visit (root
  path, no Cookie header), then starts Caddy.
- Volume /data, DSH_HOME=/data/.dsh, workspace /data/workspace,
  HOME=/data. Non-root user dsh (10001); entrypoint fixes volume
  ownership as root then drops via runuser.
- Variables: DSH_USERNAME and DSH_PASSWORD required user-set,
  DEEPSEEK_API_KEY and GH_TOKEN optional.
- Supervision: entrypoint exits if dsh or Caddy dies. tini as PID 1.
- Health: /healthz at proxy, 200 only when upstream answers root
  with a normal status.

## Risks to verify on unpublished clone first

1. Token injection: cookie name unknown, matcher uses any Cookie
   header. Verify first visit, reload, second browser, and that no
   redirect loop occurs. Token single-use vs process-lifetime reuse
   unproven.
2. Startup URL format: token regex assumes `?token=` or `&token=`
   with URL-safe chars. Verify against alpha and rc.5 output.
3. `dsh --profile web --no-open --port 3080` flags on alpha.1;
   older line used `dsh web`. Verify both versions if switching.
4. Settings, Models page behind proxy (competitors patch a localhost
   check). Verify model key entry works on Railway domain; patch
   only if proven broken, build must fail loudly if upstream moves.
5. runuser exists in node:24-bookworm-slim; gh apt package name on
   bookworm; Caddy release asset name amd64.
6. WebSocket chat streaming through Caddy with Host preserved.
7. Workspace selection first run: composer disabled until model and
   workspace set upstream. Verify default cwd is accepted or
   document the click.
8. RAM: recommend 1 GB in overview.

## Publish checklist

Clone test, then publish exact title, description with version and
coding-agent tokens, overview from TEMPLATE_OVERVIEW.md, icon,
healthcheck /healthz, volume /data, 3 keepers from published page,
rank check "deepseek harness" and "deepseek". Image
ghcr.io/ninja-templates/deepseek-harness:<version> via Actions.
