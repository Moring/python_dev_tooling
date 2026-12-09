# syntax=docker/dockerfile:1
ARG PYTHON_IMAGE=python:3-slim-trixie
ARG CADDY_IMAGE=caddy:2
FROM ${CADDY_IMAGE} AS caddy
FROM ghcr.io/astral-sh/uv:latest AS uv
FROM ${PYTHON_IMAGE} AS base
ARG DEV_UID=1000
ARG DEV_GID=1000
ARG NVIM_VERSION=latest
ARG CODE_SERVER_VERSION=latest
ARG K9S_VERSION=latest
ARG TARGETARCH
ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 LC_ALL=C.UTF-8 TERM=xterm-256color \
    HOME=/home/dev \
    PATH=/opt/tools/bin:/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin \
    XDG_CONFIG_HOME=/home/dev/state/config \
    XDG_DATA_HOME=/home/dev/state/data \
    XDG_STATE_HOME=/home/dev/state/state \
    XDG_CACHE_HOME=/home/dev/state/cache \
    KUBECONFIG=/home/dev/state/kube/config \
    UV_CACHE_DIR=/home/dev/state/cache/uv \
    UV_PYTHON_INSTALL_DIR=/home/dev/state/python \
    PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 \
    AI_PROVIDER=ollama OLLAMA_URL= OLLAMA_NUM_THREADS=4
RUN case "$(uname -m):$TARGETARCH" in x86_64:amd64|aarch64:arm64) ;; *) echo 'Base image does not match the native target architecture' >&2; exit 2 ;; esac \
    && apt-get update && apt-get install -y --no-install-recommends \
    bash bash-completion ca-certificates curl wget git openssh-client \
    build-essential cmake ninja-build pkg-config gdb strace lsof procps \
    iproute2 iputils-ping dnsutils netcat-openbsd socat sqlite3 libsqlite3-dev \
    libpq-dev libffi-dev libssl-dev zlib1g-dev libbz2-dev liblzma-dev \
    ripgrep fd-find fzf jq tmux unzip zip less file locales \
    nodejs npm supervisor shellcheck lua5.1 btop \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s /usr/bin/fdfind /usr/local/bin/fd \
    && (getent group "$DEV_GID" >/dev/null || groupadd -g "$DEV_GID" dev) \
    && useradd -m -u "$DEV_UID" -g "$DEV_GID" -s /bin/bash dev
COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
COPY --from=uv /uv /uvx /usr/local/bin/
COPY scripts/install-tools.py /tmp/install-tools.py
RUN python /tmp/install-tools.py neovim/neovim "$NVIM_VERSION" \
    && python /tmp/install-tools.py coder/code-server "$CODE_SERVER_VERSION" \
    && python /tmp/install-tools.py go-task/task latest \
    && python /tmp/install-tools.py tree-sitter/tree-sitter latest \
    && python /tmp/install-tools.py tsl0922/ttyd latest \
    && python /tmp/install-tools.py derailed/k9s "$K9S_VERSION" \
    && python /tmp/install-tools.py jesseduffield/lazydocker latest \
    && python /tmp/install-tools.py jesseduffield/lazygit latest \
    && python /tmp/install-tools.py sxyazi/yazi latest \
    && ln -s /opt/code-server/lib/node /usr/local/bin/node
COPY requirements-tools.txt /opt/workbench/requirements-tools.txt
RUN uv venv /opt/tools \
    && uv pip install --no-cache --python /opt/tools/bin/python -r /opt/workbench/requirements-tools.txt \
    && npm install -g pyright bash-language-server vscode-langservers-extracted \
       yaml-language-server typescript typescript-language-server prettier \
    && uv pip freeze --python /opt/tools/bin/python > /opt/workbench/python-tools.lock \
    && npm list -g --depth=0 > /opt/workbench/node-tools.lock \
    && npm cache clean --force
COPY config /opt/workbench/config
COPY nvim /opt/workbench/defaults/nvim
COPY templates /opt/workbench/templates
COPY scripts /opt/workbench/scripts
COPY tests /opt/workbench/tests
ARG ENABLE_AI=false
RUN case "$ENABLE_AI" in true|false) ;; *) exit 2 ;; esac \
    && mkdir -p /opt/nvim/lazy /opt/nvim/parsers /workspace/projects /home/dev/state \
    && printf '%s\n' "$ENABLE_AI" > /opt/workbench/ai-enabled \
    && printf '%s\n' 'source "$HOME/state/config/bash/bashrc"' > /home/dev/.bashrc \
    && printf '%s\n' 'source-file /home/dev/state/tmux/tmux.conf' > /home/dev/.tmux.conf \
    && cp /opt/workbench/config/Taskfile.yml /workspace/Taskfile.yml \
    && chmod +x /opt/workbench/scripts/*.sh \
    && ln -s /opt/workbench/scripts/workbench.sh /usr/local/bin/workbench \
    && git clone --filter=blob:none --branch stable https://github.com/folke/lazy.nvim.git /opt/nvim/lazy/lazy.nvim \
    && chown -R "$DEV_UID:$DEV_GID" /opt/nvim /home/dev /workspace /opt/workbench
USER dev
WORKDIR /workspace/projects
RUN /opt/workbench/scripts/entrypoint.sh true \
    && WORKBENCH_BUILD=true nvim --headless -u /opt/workbench/scripts/bootstrap.lua '+Lazy! sync' '+qa!' \
    && WORKBENCH_BUILD=true nvim --headless '+luafile /opt/workbench/scripts/install-parsers.lua' \
    && code-server --user-data-dir /home/dev/state/code-server \
       --extensions-dir /opt/workbench/extensions \
       --install-extension ms-python.python \
       --install-extension ms-python.debugpy \
       --install-extension charliermarsh.ruff \
       --install-extension tamasfe.even-better-toml \
    && python -m unittest discover -s /opt/workbench/tests -p 'test_*.py' \
    && WORKBENCH_BUILD=true nvim --headless '+luafile /opt/workbench/tests/neovim.lua' \
    && python -m unittest discover -s /opt/workbench/tests -p 'integration_projects.py' \
    && python -m unittest discover -s /opt/workbench/tests -p 'integration_debugger.py' \
    && k9s version && yazi --version && lazygit --version && lazydocker --version \
    && cp /home/dev/state/config/nvim/lazy-lock.json /opt/workbench/defaults/nvim/lazy-lock.json
ENTRYPOINT ["/opt/workbench/scripts/entrypoint.sh"]
CMD ["serve"]
FROM base AS prod
