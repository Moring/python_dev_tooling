#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$HOME/state"/{logs,cache,data,state,config/bash,tmux,kube,secrets,code-server/User} /workspace/projects
for directory in "$HOME/state" /workspace/projects; do
  if [[ ! -w "$directory" ]]; then
    echo "Not writable: $directory. Match DEV_UID/DEV_GID to the host directory owner." >&2
    exit 1
  fi
done
if [[ ! -f "$HOME/state/code-server/User/settings.json" ]]; then
  cp /opt/workbench/config/code-settings.json "$HOME/state/code-server/User/settings.json"
fi
if [[ ! -d "$HOME/state/config/nvim" ]]; then
  cp -a /opt/workbench/defaults/nvim "$HOME/state/config/nvim"
fi
mkdir -p "$HOME/state/data/nvim/lazy"
for plugin in /opt/nvim/lazy/*; do
  if [[ -d "$plugin" && ! -e "$HOME/state/data/nvim/lazy/${plugin##*/}" ]]; then
    cp -a "$plugin" "$HOME/state/data/nvim/lazy/"
  fi
done
if [[ ! -f "$HOME/state/config/bash/bashrc" ]]; then
  cp /opt/workbench/config/bashrc "$HOME/state/config/bash/bashrc"
fi
if [[ ! -f "$HOME/state/tmux/tmux.conf" ]]; then
  cp /opt/workbench/config/tmux.conf "$HOME/state/tmux/tmux.conf"
fi
if [[ ! -d "$HOME/state/code-server/extensions" && -d /opt/workbench/extensions ]]; then
  cp -a /opt/workbench/extensions "$HOME/state/code-server/extensions"
fi
if [[ ${1:-serve} == serve ]]; then
  exec /usr/bin/supervisord -c /opt/workbench/config/supervisord.conf
fi
exec "$@"
