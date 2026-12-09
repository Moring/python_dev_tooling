# Python workbench — native source build

This project is intended to be distributed as source.  Like all projects, this was triggered
by the need for a comprehensive development container for stacks, and a fast way to deploy
tools that are often needed to manage stacks.

Be aware, this is an opinionated software selection, the focus is on text terminals primarily;
with allowance for an MS Code based gui.  As HTTP is a stateless protocol, the HTTP services are a
convienent way to preserve state over disconnects, ie: a short AWS SMM session setting, or a broken
ssh connection over lunch.  TMUX is included, so you can roll your own state via TMUX sessions.

Incidentally, code and state are externailzed from the container, so you should be good over system and
this container restarts as well.

It is intended to be used in two ways:
- via a ssh or AWS ssm session
- via a http connection, forwarded from the container's 127.0.0.1 internal interface.

This version includes current stable Python, Neovim with Tokyo Night's dark `night` theme,
ttyd, code-server, Caddy, debugpy, Ruff, Pyright, pytest, mypy, uv, Git, tmux,
LazyGit, LazyDocker, btop, Yazi, Harlequin and k9s.

Let us know if we missed any tools, but only one container please, this is to simplify, not add to
your stack.

Release and maintenance notes are recorded in [CHANGELOG.md](CHANGELOG.md).
The source is licensed under the [MIT License](LICENSE.md).

## Install from source

Use a local Docker engine with Compose, Bash and Go Task v3. Linux works directly;
macOS uses Docker Desktop, and Windows uses Docker Desktop's Linux containers from
WSL2. Containers are Linux and use the Docker engine's native CPU: amd64 or arm64.
No QEMU setup or cross-platform image build is performed. A conflicting
`DOCKER_DEFAULT_PLATFORM` is rejected. Only amd64 is exercised by this repository's
current local validation; arm64 uses the corresponding upstream release assets.

```bash
cd python-workbench
# Creates .env from the safe example when absent; validates folders and native CPU.
task doctor
task build                  # compiles the non-AI image locally
task up                     # builds local source and starts the one prod container
./dev                       # same startup, then directly enters Neovim
```

Without Task, use `./scripts/host.sh doctor` and `./scripts/host.sh up`.
The host helper detects UID/GID, validates the local Docker socket and writable
project/state directories, and exports the single native platform to Compose.
Use the helper or Task commands rather than bypassing platform selection with a
raw `docker compose` invocation. A first build needs internet access and several
GB of available storage for base images, tools and build cache.

| Browser tool | Default URL |
| --- | --- |
| Terminal with task list and interactive shell | http://127.0.0.1:8080 |
| code-server | http://127.0.0.1:8081 |

Set `TERMINAL_PORT` / `CODE_PORT` in `.env` when ports are already occupied.
`task status` displays effective port bindings. Only Caddy publishes ports, always
on host `127.0.0.1`; ttyd and code-server listen on container loopback. Browser tools
have no login and are intended for local use. The local Docker socket is attached
for LazyDocker, with its group detected by the host helper.

The browser terminal displays available tasks and stays at a shell. Run
`task nvim`, `task project:new NAME=my-api`, or `task tools:k9s` there. Its Taskfile
runs tools directly inside the container. Host tasks perform builds, updates and
container lifecycle operations, without creating a separate dev container.

## Persistent host layout

```text
python-workbench/
├── Dockerfile                # one final prod target, core by default
├── compose.yaml              # exactly one prod service
├── Taskfile.yml              # host management
├── dev                       # source-build/start/editor launcher
├── .env.example              # safe distribution defaults
├── .env                      # local values; ignored, never packaged
├── config/                   # public configuration defaults and browser Taskfile
├── nvim/                     # public editor defaults
├── scripts/                  # native host workflow, project and optional AI clients
├── templates/python/
├── tests/
├── projects/                 # host source; separate repositories and .venv per project
│   ├── payments-api/
│   │   ├── pyproject.toml
│   │   ├── uv.lock
│   │   ├── .venv/
│   │   ├── .pre-commit-config.yaml
│   │   ├── .vscode/launch.json
│   │   ├── src/payments_api/
│   │   └── tests/
│   └── analytics/
├── state/                    # host data; ignored, excluded from builds/packages
│   └── workbench/
│       ├── config/nvim/      # editable Neovim config and lockfile
│       ├── config/bash/      # editable shell config
│       ├── data/nvim/lazy/   # persistent editor plugins
│       ├── tmux/tmux.conf
│       ├── code-server/      # User/settings.json and extensions/
│       ├── kube/config       # optional imported kubeconfig
│       ├── secrets/          # optional API key files
│       ├── cache/
│       └── state/            # editor undo, logs, histories, etc.
├── backups/                  # ignored state archives
└── dist/                     # ignored source package output
```

`PROJECTS_DIR` and `STATE_ROOT` may point to other dedicated writable directories.
Do not use the source root or nest state inside projects. Their defaults are
`./projects` and `./state`. Host IDs are detected when `DEV_UID` / `DEV_GID` are
empty; set them only when you need a specific non-root container identity.
`.env` values are literal `KEY=value` values, optionally enclosed in matching
quotes; the host helper does not evaluate shell commands or variable expressions.
Environment variables supplied by the caller take precedence.

Projects bind to `/workspace/projects`; state binds to `/home/dev/state`.
Both survive restarts, forced recreation, rebuilds, AI/core switching and
`task down`. Startup seeds missing settings and plugins, preserving existing edits.
code-server uses the persistent extension directory it seeds from the image.
Bash and tmux load their saved host-backed settings. No recursive ownership change
is performed on project code at startup.

If the previous stack used named state volumes, first startup copies saved
configuration, editor data and histories into an **empty** host state folder,
using the existing legacy dev/prod container after stopping it. No helper container is created. It retains
the original volumes and does not copy model weights or caches. Build first, then
use `task state:migrate` to perform that copy separately. Existing nonempty host
state is never overwritten. If only an unattached legacy volume remains, restore
it to the host state folder before startup; the helper stops rather than discard it. Startup removes old containers from this same Compose
project so the final running stack has just one container.

```bash
task state:backup            # back up persistent workbench state, including secrets
task test:persistence        # explicitly recreates prod and checks code/config survival
# Optional reset: move config/tmux settings into a backup, then reseed defaults.
task state:reset CONFIRM=reset
```

Back up `projects/` separately. State backup files can contain credentials and
should stay private. Removing the host state directory deletes your saved settings;
removing the container does not. No configuration reset is part of an update.

## Python projects

```bash
task project:new NAME=payments-api
task nvim PROJECT=payments-api
task project:check PROJECT=payments-api
task shell PROJECT=payments-api
```

Scaffolding creates an installable src-layout package, sample behavior test,
strict mypy, Ruff linting/import sorting/formatting, coverage settings, debugpy,
pre-commit hooks and a `uv.lock` from `uv sync`. Project checks use locked sync.
Inside a project shell:

```bash
uv add httpx
uv add --dev pytest-asyncio
uv run pytest --cov
uv run mypy src
```

Each project owns its dependencies and virtual environment. Shared tooling is
isolated in `/opt/tools`. After initializing the project's Git repository,
`uv run pre-commit install` enables its hooks. This stack never initializes Git
repositories, commits or pushes automatically.

Neovim selects the nearest project's `.venv`. Pyright provides type checking;
Ruff handles diagnostics, imports and formatting. HTML/CSS/JSON/YAML/Bash/TypeScript
language servers and Prettier are included. Plugin/parser installation is part of
the build, so first editor startup is already configured. OSC 52 handles copies
in compatible terminals; use the host terminal's paste shortcut. A Nerd Font helps
with icons.

| Key | Action |
| --- | --- |
| Space e | File explorer |
| Space ff / fg / fb | Find files / search / buffers |
| gd / gr / K | Definition / references / documentation |
| Space lr / la / lf | Rename / code action / format |
| Space xx | Diagnostics list |
| F5 / F10 / F11 / F12 | Debug / step over / into / out |
| Space db / du / dx | Breakpoint / debugger UI / stop debugging |
| Space tn / tf / td / ts | Nearest test / file / debug test / summary |
| Space tt | Terminal; Esc Esc returns to normal mode |
| Space w / q | Save / quit |

```bash
task tools:lazy-git
task tools:lazy-docker
task tools:btop
task tools:yazi
task tools:harlequin
task editor:update           # explicitly updates persistent plugins and bundled extensions
```

## k9s

k9s is installed for the native container architecture. Import a portable
kubeconfig with embedded certificates and a Kubernetes endpoint reachable from
inside the container:

```bash
task kube:import CONFIG=/path/to/portable-kubeconfig
task tools:k9s
```

The copy is saved as `state/workbench/kube/config`, mode 0600, and used through
`KUBECONFIG`. Relative host certificate paths and host-only credential executables
need adjustment before import; no host cluster configuration is mounted
implicitly. Installation/version checks require no cluster credentials.

## AI is an opt-in for the same container

AI capabilites are included, but you need to bring your own model and wrapper, ie: ollama or 
buy an OpenAI/Anthropic connection and tokens.  We will attach AI services where appropriate
as needed, ie: Copilot later, or you can venture forth an roll your own via existin configs below.

`task build` / `task compile` always build **core**, without CodeCompanion installed.
`AI_ENABLED=false` is the distributed default. AI client operations fail before
network access in a core image. No model server or extra Compose service is built,
pulled or started by any AI task.

Configure an external provider in `.env`, then explicitly compile/start the AI
variant:

```bash
task ai:build
task ai:up
# Return to core, retaining projects/settings:
task core:up
```

The variants have separate native local image tags and replace the same prod
container. `task ai:up` enables AI for that invocation; set `AI_ENABLED=true` in
`.env` if future ordinary `task up` / `./dev` should continue using it.

For an independently managed Ollama container on a reachable Docker network:

```text
AI_PROVIDER=ollama
OLLAMA_URL=http://ollama:11434
AI_MODEL=
```

That existing container must share the workbench network, normally
`python-workbench_default`; it is not created by this stack. Loopback inside a
container refers to that container itself. The external server owns downloads and
model storage. Explicit pulls retain the 8/16/32/64 GB RAM presets:

```bash
task model:presets
task model:pull RAM=8
task model:pull RAM=16
task model:pull RAM=32
task model:pull RAM=64
task model:pull RAM=16 MODEL=qwen2.5-coder:3b
task model:select RAM=16
```

Presets use Qwen2.5-Coder 1.5B / 7B, Qwen3-Coder 30B, and
Qwen3-Coder-Next Q4_K_M respectively. They select models, not memory limits.
The largest weights need substantial additional memory headroom. Ollama requests
ask for CPU inference and a 4096-token context. Actual backend allocation is owned
by the external server.

For a remote OpenAI-compatible **Chat Completions** API:

```text
AI_PROVIDER=api
AI_BASE_URL=https://your-provider.example/v1
AI_MODEL=your-model-id
AI_API_KEY_FILE=/home/dev/state/secrets/ai-api-key
```

Put the key in `state/workbench/secrets/ai-api-key`, restrict its host permissions,
and do not put it in tracked configuration. `AI_API_KEY` is also supported as a
local environment/.env value; the key file takes precedence. The base URL includes
`/v1` when that provider requires it; requests append `/chat/completions` or
`/models`. Remote providers manage their own models, so `model:pull` is not used.
The editor uses CodeCompanion's [OpenAI-compatible adapter](https://codecompanion.olimorris.dev/guides/openai-compatible-providers).

```bash
task model:list
task model:test
task model:chat PROMPT='Explain Python context managers.'
```

Space ac / aa / ai in the AI editor opens chat / actions / an inline prompt.
Set `AI_MODEL` for remote APIs and restart Neovim after model selection changes.
Calls occur only when explicitly requested. Tests use local mock servers, never
real API keys or paid remote inference.

## Lifecycle, updates and source distribution

```bash
task status
task service:stop SERVICE=code
task service:start SERVICE=code
task logs
task restart                 # same image, saved state retained
task update                  # fresh native build and validation
task down                    # remove the container, retain host data
task versions
task source:package
```

Source packaging writes `dist/python-workbench-source.tar.gz`, containing the
public source, examples and tests. It excludes real `.env`, state, projects,
backups, `.git`, private context and container images. Recipients unpack it and
run the native build commands. Upstream binaries are downloaded during their
build for that native CPU; nothing is cross-compiled or published to a registry.

Builds resolve current stable tool releases by default and record tags/checksums
and Python/Node tool versions under `/opt/workbench`. For reproducible releases,
pin base image digests and release versions in `.env`, retain resolved manifests,
and retain the locally tested image. The prod image contains copied tool/config
source; host mounts carry editable configuration and project data.

## Verification

```bash
task doctor
task build
task up
task test
task test:persistence
./dev
# Optional AI image and local mocked Ollama/API checks:
task ai:up
task test
task core:up
```

Checks cover one-service/native-platform/loopback configuration, non-root tools,
Neovim theme and plugin availability, Python LSP attachment and a real diagnostic,
a debugger breakpoint, project packaging and quality checks, HTTP routing, rejected
Host headers and browser task-list interaction. The AI image additionally exercises
both CLI and Neovim chat against mocked Ollama and remote API servers. The separate
persistence test recreates the one container and checks project files, editor/shell/
tmux/code-server settings and extension state.
