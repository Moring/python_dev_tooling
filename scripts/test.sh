#!/usr/bin/env bash
set -euo pipefail
cd /opt/workbench
workbench service start caddy
workbench service start terminal
workbench service start code
shellcheck scripts/entrypoint.sh scripts/workbench.sh scripts/test.sh scripts/host.sh scripts/package-source.sh
caddy validate --config config/Caddyfile --adapter caddyfile
python -m unittest discover -s tests -p 'test_*.py' -v
nvim --headless '+luafile /opt/workbench/tests/neovim.lua'
python -m unittest discover -s tests -p 'integration_*.py' -v
python scripts/healthcheck.py
k9s version
yazi --version
lazygit --version
lazydocker --version
python -m unittest discover -s tests -p 'provider_*.py' -v
