#!/usr/bin/env bash
set -euo pipefail

# Initialize state directory structure
mkdir -p "$HOME/state"/{logs,cache,data,state,config,tmux,code-server/User} /workspace/projects

# Check projects directory is writable
if [[ ! -w /workspace/projects ]]; then
  echo 'projects/ is not writable. Set DEV_UID/DEV_GID to your host IDs in .env and rebuild.' >&2
  exit 1
fi

# Initialize Code Server settings
if [[ ! -f "$HOME/state/code-server/User/settings.json" ]]; then
  cp /opt/workbench/config/code-settings.json "$HOME/state/code-server/User/settings.json"
fi

# Initialize Neovim config
if [[ ! -d "$HOME/state/config/nvim" ]]; then
  mkdir -p "$HOME/state/config"
  cp -r /opt/workbench/nvim.template "$HOME/state/config/nvim"
fi

# Initialize Tmux config
if [[ ! -f "$HOME/state/tmux/tmux.conf" ]]; then
  mkdir -p "$HOME/state/tmux"
  cp /opt/workbench/config/tmux.conf.template "$HOME/state/tmux/tmux.conf"
fi

# Initialize tool configs (lazygit, lazydocker, yazi, harlequin) if they don't exist
# These use XDG_CONFIG_HOME and will be created on first run by the tools themselves
mkdir -p "$HOME/state/config"/{lazygit,lazydocker,yazi,harlequin}

# Start services or run command
if [[ ${1:-serve} == serve ]]; then
  exec /usr/bin/supervisord -c /opt/workbench/config/supervisord.conf
fi
exec "$@"
