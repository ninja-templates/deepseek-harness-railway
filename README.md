# DeepSeek Harness on Railway

Self-host the DeepSeek Harness (`dsh`) Web UI: a coding agent in your
browser, where the model adapter, tools, sandbox, scheduler, and UI
are replaceable plugins.

Community template. Not made by DeepSeek and not affiliated with
DeepSeek. DeepSeek Harness is a developer preview; expect breaking
changes between releases.

## Deploy

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/deepseek-harness)

Set two required variables at deploy time:

| Variable | Required | Notes |
| --- | --- | --- |
| `DSH_USERNAME` | Yes | Login user for the web UI gate |
| `DSH_PASSWORD` | Yes | Login password. Use a strong one |
| `DEEPSEEK_API_KEY` | No | Add now or later in Settings, Models |
| `GH_TOKEN` | No | Lets the agent use `gh` against your repos |

Open the service domain, sign in with your username and password, add
a model key if you skipped it, pick the workspace, and chat. The
agent reads and writes files in `/data/workspace` and runs shell
tools inside the container.

## How it runs

- One service, one volume at `/data`. Sessions, settings, plugins,
  and workspace files survive redeploys.
- `dsh` listens on loopback port 3080 only, as upstream designed.
  Caddy serves the public port with basic auth and proxies to it.
- The launch token dsh prints at startup is captured inside the
  container and exchanged over loopback before the proxy starts.
  You never copy it from logs, and it never reaches your browser.
- Healthcheck path `/healthz` answers only when the agent upstream
  responds.
- Tools preinstalled: git, git-lfs, gh, ripgrep, tmux, Python 3,
  build-essential.
- Plan at least 1 GB RAM. Idle use is a few hundred MB; installs and
  agent work spike higher.

## Version

Pinned `@deepseek-ai/dsh@0.4.0-alpha.1` (alpha, Dec 2026). The
Dockerfile build arg `DSH_VERSION` switches the release line, for
example `0.3.0-rc.5`. Versions are pinned exactly, never floating.

## Security notes

The agent has shell access inside its container and can read its
environment, including API keys you set. Treat the login password as
the keys to that container: strong password, trusted users only, and
spending limits on your model provider account.
