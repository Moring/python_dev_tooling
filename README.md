# Local Python workbench

A non-root, container-first workstation with current stable Python, preconfigured
Neovim, a ttyd browser terminal, code-server, and Caddy. The image includes Python
editing, debugging, testing, linting and packaging tools. It contains no Ollama
server, model weights, JupyterLab service, notebook kernels, or scientific stack.

## Start in Neovim

Requires Docker with Compose and access to its daemon. Install Go Task v3 for the
`task` commands; `./dev` works without Task. No host Python or Neovim is needed.

```bash
if [ ! -f .env ]; then cp .env.example .env; fi
# Linux: set DEV_UID and DEV_GID in .env to match id -u and id -g.
./dev
```

Startup builds the image if missing, starts the services, waits for health, and
opens Neovim in `/workspace/projects`. Plugins, parsers, language servers, and
code-server extensions are installed during the build. First build needs internet
access and free disk space. Normal startup reuses the image.

```bash
task start                  # start services and enter Neovim
task up                     # services only
task nvim                   # another editor session
task shell                  # Bash, Git, tmux, fzf, rg, fd, etc.
task --list
```

| Tool | Default host URL | Container upstream |
| --- | --- | --- |
| ttyd terminal, showing the task list | http://127.0.0.1:8080 | 127.0.0.1:7681 |
| code-server | http://127.0.0.1:8081 | 127.0.0.1:3000 |

Ports can be overridden in `.env`; `docker compose ps` shows effective addresses.
Caddy is the only published server. Compose hardcodes all host bindings to
`127.0.0.1`. Upstream services listen on container loopback. No host networking,
Docker socket mount, GPU access, or privileged mode is used. Browser tools have no
login and are intended for local use; keep them off public tunnels. Caddy rejects
unrelated Host headers. Use `127.0.0.1`, or `localhost` when it resolves to IPv4.

The browser terminal opens a shell displaying available tasks. Run `task nvim`
to enter the editor, or `task project:new NAME=my-api` to create a project.
Its Taskfile lives at `/workspace/Taskfile.yml` and runs tools directly inside
the container. The host Taskfile manages Docker builds and container lifecycle.

## Multiple projects

```text
nvim/
├── Dockerfile
├── compose.yaml             # dev and immutable prod toolbox
├── Taskfile.yml
├── dev                      # start/open without Task
├── config/                  # Caddy, Supervisor, shell, code-server defaults
├── nvim/                    # baked editor configuration
├── scripts/                 # lifecycle, project and optional model clients
├── templates/python/
├── tests/
└── projects/                # host bind mount; independent repositories here
    ├── payments-api/
    │   ├── pyproject.toml
    │   ├── uv.lock
    │   ├── .venv/
    │   ├── .pre-commit-config.yaml
    │   ├── .vscode/launch.json
    │   ├── src/payments_api/
    │   └── tests/
    └── analytics/
```

```bash
task project:new NAME=payments-api
task nvim PROJECT=payments-api
task project:check PROJECT=payments-api
task shell PROJECT=payments-api
```

Each project owns its virtual environment, dependencies and lockfile. Scaffolding
creates an installable src-layout package, a sample behavior test, strict mypy,
Ruff linting/import sorting/formatting, coverage settings, debugpy, and pre-commit
hooks. It runs `uv sync`; project checks use `uv sync --locked` before linting,
format checks, type checks and tests.

Inside a project shell:

```bash
uv add httpx
uv add --dev pytest-asyncio
uv run pytest --cov
uv run mypy src
uv run python -c 'from payments_api import hello; print(hello())'
```

After you initialize a project's Git repository, `uv run pre-commit install`
enables its provided hooks. This setup does not initialize repositories, commit,
or push anything. Project names must be simple lowercase names.

Shared tools live in `/opt/tools`, outside project environments: debugpy, IPython,
ipdb, pudb, pytest and common plugins, coverage, Ruff, mypy, pre-commit, tox, nox,
build, twine, pip-audit, HTTPie, gdb and strace. Attaching gdb/strace to unrelated
processes may need a deliberate local Compose capability override; debugpy does not.

## Neovim

Tokyo Night's dark `night` variant provides the midnight appearance. Includes
completion and snippets, native LSP, syntax parsers, file explorer, Telescope,
Git signs, status line, key hints, comments, surrounds, bracket pairing, diagnostic
lists, formatting, Python debugger UI, inline debug values and pytest navigation.
Python tools select the nearest project's `.venv`. Pyright checks types; Ruff
handles linting, imports and formatting. HTML/CSS/JSON/YAML/Bash/TypeScript language
servers and Prettier are included. Tools are baked into the image, without Mason.

| Key | Action |
| --- | --- |
| Space e | File explorer |
| Space ff / fg / fb | Find files / search / buffers |
| gd / gr / K | Definition / references / documentation |
| Space lr / la / lf | Rename / code action / format |
| Space xx | Diagnostics list |
| F5 / F10 / F11 / F12 | Debug / step over / into / out |
| Space db / du / dx | Breakpoint / debugger UI / stop debug session |
| Space tn / tf / td / ts | Test nearest / file / debug nearest / summary |
| Space tt | Integrated terminal |
| Esc Esc, in terminal | Return to normal mode |
| Space w / q | Save / quit |

OSC 52 copies work with compatible terminals; paste with your host terminal's
shortcut. A Nerd Font improves icons. Plugin/parser state lives under `/opt/nvim`,
so user state volumes do not hide updated plugins. After changing container
configuration, run `task build` and `task up`. Use `task update` for tool updates.

## Optional external model client

No model server is built, downloaded, started, or exposed by this stack. Model
support is inactive while `OLLAMA_URL` is empty. The Python helper and Neovim's
CodeCompanion hooks can connect to an independently managed Ollama endpoint later.
Set its base URL, reachable from the dev container, in `.env`, then run `task up`.
A future server container would need to share a Docker network with this stack;
container loopback refers to the dev container itself, not the host or a peer.
Server installation, startup, CPU configuration and model storage are managed
separately. Existing data in state volumes is left untouched.

After configuring that external endpoint:

```bash
task model:presets
task model:pull RAM=8        # download on the external server and select locally
task model:pull RAM=16
task model:pull RAM=32
task model:pull RAM=64
task model:pull RAM=16 MODEL=qwen2.5-coder:3b
task model:select RAM=16
task model:list
task model:test
task model:chat PROMPT='Explain Python context managers.'
```

RAM presets select Qwen2.5-Coder 1.5B (8 GB), Qwen2.5-Coder 7B (16 GB),
Qwen3-Coder 30B (32 GB), or Qwen3-Coder-Next Q4_K_M (64 GB). RAM is a model selector,
not a memory reservation. The largest model needs substantial free memory beyond
its weights. `MODEL=` overrides the preset. Downloads happen only on an explicit
pull, on the external server. Cloud tags are rejected; requests ask for CPU
inference with a 4096-token context. Actual backend behavior belongs to the server.

Selection persists in the workbench state volume. Start a new Neovim session after
selection. Space ac / aa / ai open chat, actions, or an inline prompt. No endpoint
configured produces a configuration message rather than starting a server.

## Services, updates and persistence

```bash
task status
task service:stop SERVICE=code
task service:start SERVICE=code
task service:restart SERVICE=terminal
task logs
task stop                   # stop dev container
task up                     # start it again
task down                   # remove containers, retain projects and state
task versions               # resolved tools and release checksums
task update                 # fresh build, recreate, acceptance tests
```

Service switches last until container restart. Persistent defaults are in
`config/supervisord.conf`; rebuild after changing them. Health checks tolerate
services you intentionally stop and fail when a service crashes or cannot start.
The `dev-state` volume holds caches, shell history, code-server settings and an
optional external model selection. Projects persist in the host's `projects/`.
Back them up before major upgrades. `docker compose down -v` deletes named volumes.
Host project ownership should match DEV_UID/DEV_GID; startup never recursively
changes host project ownership.

Default builds resolve current stable Python from `python:3-slim-trixie`, current
Neovim/code-server releases and current tools/plugins. `task update` refreshes them;
cached builds reuse resolved tools. Release tags/checksums and tool versions are
recorded under `/opt/workbench`; the plugin lock is `/opt/nvim/lazy-lock.json`.
GitHub asset digests are verified when available; computed checksums are recorded.
For repeatable releases, pin image digests and release tags in `.env` and retain
the tested built image and its manifests. Defaults favor an updating workstation.

The optional prod service is an immutable toolbox with copied config, no host
source mounts, and separate project/state volumes. Stop dev first because it uses
the same local ports. It is a toolbox runtime, not an application deployment.

```bash
task stop
task prod:build
task prod:up
task prod:nvim
task down
```

## Verification

```bash
task build
task up
task test
./dev
```

Builds run unit tests, the editor acceptance check, a scaffold
sync/lint/format/type/test/package workflow and a real debugpy breakpoint test.
`task test` also validates shell/Caddy/Compose configuration, host loopback bindings,
HTTP routes, rejected Host headers and a terminal WebSocket that shows the task
list and accepts shell commands.
The editor check verifies the theme, plugins, parsers, project interpreter, Python
language-server attachment and a real type diagnostic. External model testing is
optional and requires a separately configured endpoint.
