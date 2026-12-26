# Deploy and Host DeepSeek Harness

DeepSeek Harness is DeepSeek's open-source coding agent. Everything
is a plugin: the model adapter, tool registry, sandbox, scheduler,
session log, and pieces of the UI are composed at runtime and can be
replaced. This template runs the official Web UI on Railway behind a
login, with a persistent workspace, so you get a browser coding agent
that remembers sessions and keeps your files between redeploys.

Pinned version: `@deepseek-ai/dsh` 0.4.0-alpha.1, the Dec 2026 alpha
release. DeepSeek Harness is a developer preview with no stable
release yet, and upstream warns breaking changes are expected. The
version here is pinned exactly and stated plainly, never floating.

Community template. Not made by DeepSeek and not affiliated with
DeepSeek.

## About Hosting DeepSeek Harness

Upstream, the Web UI listens on loopback only and prints a startup
URL carrying a launch token. That is safe on a laptop and awkward on
a server: other templates leave you hunting the token in deploy logs
and hitting a 401 after login.

This template fixes the server experience:

- Caddy serves the public port with basic auth. You choose the
  username and password at deploy time, two required fields, nothing
  else required.
- The launch token is captured inside the container and exchanged
  over loopback before the proxy starts. No log hunting, no token
  in your browser history, nothing to copy.
- `dsh` itself stays on loopback port 3080, exactly as upstream
  designed. Only the authenticated proxy is public.
- One volume at `/data` holds sessions, settings, installed plugins,
  and the workspace at `/data/workspace`. Redeploys keep your work.
- Tools the agent shells out to are preinstalled: git, git-lfs, gh,
  ripgrep, tmux, Python 3, and build-essential.
- Optional fields at deploy: `DEEPSEEK_API_KEY` to start chatting
  immediately, and `GH_TOKEN` so the agent can work with your GitHub
  repos. Both can also be added later.
- Healthcheck on `/healthz` answers only when the agent upstream
  actually responds.

Plan at least 1 GB RAM for the service. The UI idles at a few
hundred MB, and package installs or heavy agent work spike higher.

## Why Deploy DeepSeek Harness on Railway

Railway gives the agent a public HTTPS domain, a persistent volume,
and usage-based billing in one click, with no server to maintain.
The template handles the parts that make self-hosting dsh painful:
the loopback-only listener, the launch token exchange, and login
protection in front of an agent that has shell
access to its container.

You bring your own model key and pay your provider directly. Without
a key the UI loads but the agent cannot answer, and this template
says so plainly instead of faking a reply. Set a spending limit with
your provider: an agent with tools and scheduled jobs can spend real
money.

Security note: anyone who can sign in can make the agent run shell
commands inside the container and read its environment, including
API keys. Use a strong password and only share access with people
you trust.

## Common Use Cases

- Browser coding agent: chat, edit files in the persistent
  workspace, run tests, and commit with git and gh.
- Plugin experiments: swap model adapters, tools, or UI pieces and
  see how the everything-is-a-plugin architecture behaves.
- Always-on assistant with scheduled jobs that survives redeploys.
- Evaluating DeepSeek models, or other providers configured in
  Settings, Models, against your own codebase.
- A private, self-hosted alternative to hosted coding agents where
  sessions and files stay on your volume.

## Dependencies for DeepSeek Harness Hosting

- Railway volume mounted at `/data` (included in the template).
- Required variables: `DSH_USERNAME` and `DSH_PASSWORD`, chosen by
  you at deploy time.
- Optional variables: `DEEPSEEK_API_KEY` for immediate chatting,
  `GH_TOKEN` for GitHub access from the agent.
- A model provider account and API key, DeepSeek or another provider
  configured in Settings, Models. Model usage is billed by your
  provider, separately from Railway.
- At least 1 GB RAM recommended for the service.
- Image: Node 24 with pinned `@deepseek-ai/dsh` 0.4.0-alpha.1 and
  Caddy as the authenticated proxy. No database or extra service
  needed.
