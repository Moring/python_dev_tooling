# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

hangelog
All notable changes to this project will be documented in this file.

The format is based on Keep a Changelog,
and this project follows Semantic Versioning.

[0.1.0] - 2026-12-08
Added
- Native source-build, lifecycle, and verification workflows using Task and shell scripts.
- Loopback-only browser terminal with a task list and interactive shell, and code-server.
- Python development environment with Neovim, Tokyo Night, language servers,
  debugging, testing, linting, formatting, and type checking.
- Python project scaffolding with isolated virtual environments, uv lockfiles,
  pytest, Ruff, mypy, coverage, debugpy, and pre-commit configuration.
- Git, tmux, LazyGit, LazyDocker, btop, Yazi, Harlequin, and k9s, including
  explicit kubeconfig import.
- Optional CodeCompanion integration and CLI access to external Ollama and
  OpenAI-compatible Chat Completions APIs, with model selection, listing,
  testing, and RAM-based Ollama model presets.
- Host-backed project and configuration storage, state migration, backup,
  reset, and persistence verification.
- Source-only distribution archive and resolved tool version and checksum
  manifests.
- Automated build and runtime checks for browser routing, editor integration,
  Python diagnostics and debugging, project quality checks, persistence, and
  mocked AI providers. Both core and AI variants were validated on Linux amd64.
Changed
- Consolidated Docker Compose into a single prod service. The core and
  optional AI images replace the same container.
- Made non-AI operation the default. AI support is enabled explicitly and
  uses independently managed providers.
- Restricted local builds to the Docker engine's native architecture.
  Build support targets amd64 and arm64; arm64 has not yet been validated.
- Updated task up and ./dev to use the same native build and startup
  workflow.
- Moved persistent editor, shell, tmux, code-server settings, extensions,
  and project files to host directories.
- Updated the lifecycle and editor update workflows to retain existing
  settings and refresh bundled extensions explicitly.
Removed
- Separate dev container and duplicate runtime configuration.
- DockMon monitoring sidecar.
- Managed AI model-server containers and multiarchitecture image publishing.
Fixed
- Separated Neovim plugin installation from runtime startup to avoid
  intermittent build-time initialization failures.
- Stabilized Python language-server verification by waiting for Pyright
  and Ruff initialization and document readiness before testing diagnostics.
- Corrected code-server extension updates to use supported installation
  options.
- Corrected legacy state migration to use the stopped legacy container,
  preserve original volumes, and avoid overwriting existing host state.
Security
- Restricted published browser ports to host loopback and internal browser
  services to container loopback; rejected unexpected HTTP Host headers.
- Configured non-root runtime operation with host UID/GID detection.
- Added API key file support and restricted permissions for imported kubeconfig.
- Excluded local environment files, secrets, state, projects, backups,
  private context, Git history, and container images from source packages.
- Blocked AI client requests in core builds before network access and used
  local mocks for AI-provider verification.


