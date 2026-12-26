# DeepSeek Harness (dsh) Web UI for Railway.
# Switch release line with: --build-arg DSH_VERSION=0.3.0-rc.5
ARG NODE_IMAGE=node:24-bookworm-slim
FROM ${NODE_IMAGE}

ARG DSH_VERSION=0.4.0-alpha.1
ARG CADDY_VERSION=2.11.4

ENV NODE_ENV=production \
    HOME=/data \
    DSH_HOME=/data/.dsh \
    DSH_WORKSPACE=/data/workspace \
    PORT=8080

# Tools the coding agent commonly shells out to, plus Caddy as the
# authenticated public proxy in front of the loopback-only dsh listener.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git git-lfs gh ripgrep tmux python3 \
      build-essential procps tini \
 && curl -fsSL "https://github.com/caddyserver/caddy/releases/download/v${CADDY_VERSION}/caddy_${CADDY_VERSION}_linux_amd64.tar.gz" \
      | tar -xz -C /usr/local/bin caddy \
 && chmod +x /usr/local/bin/caddy \
 && npm install -g --omit=dev "@deepseek-ai/dsh@${DSH_VERSION}" \
 && npm cache clean --force \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 10001 dsh \
 && useradd -u 10001 -g dsh -d /data -s /bin/bash dsh \
 && mkdir -p /data/.dsh /data/workspace /run/dsh \
 && chown -R dsh:dsh /data /run/dsh

COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY scripts/render-caddyfile.sh /usr/local/bin/render-caddyfile.sh
RUN chmod +x /usr/local/bin/entrypoint.sh /usr/local/bin/render-caddyfile.sh

# Entrypoint starts as root only to fix volume ownership, then drops
# to the dsh user for both processes.
WORKDIR /data/workspace
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${PORT:-8080}/healthz" || exit 1
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint.sh"]
