#!/usr/bin/env bash
set -euo pipefail
action=${1:-nvim}
shift || true
case "$action" in
  serve) exec /opt/workbench/scripts/entrypoint.sh serve ;;
  tasks)
    cd /workspace/projects
    task --taskfile /workspace/Taskfile.yml --list
    printf '\nRun task <name> to begin; task nvim opens the editor.\n\n'
    exec bash -i
    ;;
  nvim|shell|check)
    project=${1:-}
    if [[ "$action" == check && -z "$project" ]]; then
      echo 'Set PROJECT to the project to check.' >&2
      exit 2
    fi
    if [[ -n "$project" && ! "$project" =~ ^[a-z][a-z0-9_-]*$ ]]; then
      echo 'Project must be a simple lowercase name, e.g. payments-api.' >&2
      exit 2
    fi
    cd "/workspace/projects${project:+/$project}"
    case "$action" in
      nvim) exec nvim . ;;
      shell) exec bash -i ;;
      check)
        uv sync --locked
        uv run --no-sync ruff check .
        uv run --no-sync ruff format --check .
        uv run --no-sync mypy src
        exec uv run --no-sync pytest
        ;;
    esac
    ;;
  new) exec python /opt/workbench/scripts/project.py "$@" ;;
  model) exec python /opt/workbench/scripts/models.py "$@" ;;
  service)
    operation=${1:?start, stop, restart or status required}
    service=${2:-all}
    case "$operation" in start|stop|restart|status) ;; *) exit 2 ;; esac
    case "$service" in terminal|code|caddy|all) ;; *) exit 2 ;; esac
    if [[ "$operation" == status ]]; then
      output=$(supervisorctl -c /opt/workbench/config/supervisord.conf status "$service") || {
        result=$?
        printf '%s\n' "$output"
        if [[ "$result" == 3 && "$output" != *FATAL* && "$output" != *BACKOFF* && "$output" != *EXITED* ]]; then
          exit 0
        fi
        exit "$result"
      }
      printf '%s\n' "$output"
      exit 0
    fi
    if [[ "$operation" == start ]]; then
      targets=("$service")
      if [[ "$service" == all ]]; then targets=(caddy terminal code); fi
      for target in "${targets[@]}"; do
        state=$(supervisorctl -c /opt/workbench/config/supervisord.conf status "$target" || true)
        if [[ "$state" != *RUNNING* ]]; then
          supervisorctl -c /opt/workbench/config/supervisord.conf start "$target"
        fi
      done
      exit 0
    fi
    exec supervisorctl -c /opt/workbench/config/supervisord.conf "$operation" "$service"
    ;;
  *) exec "$action" "$@" ;;
esac
