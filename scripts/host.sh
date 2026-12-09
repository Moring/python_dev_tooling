#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
command -v docker >/dev/null || { echo 'Install Docker with Compose first.' >&2; exit 1; }
docker compose version >/dev/null
if [[ ! -f .env ]]; then cp .env.example .env; fi
# Read literal dotenv values without executing shell code or exporting system variables.
while IFS= read -r line || [[ -n "$line" ]]; do
  line=${line%$'\r'}
  case "$line" in ''|\#*) continue ;; esac
  key=${line%%=*}
  value=${line#*=}
  case "$key" in
    DEV_UID|DEV_GID|PROJECTS_DIR|STATE_ROOT|DOCKER_SOCKET|TERMINAL_PORT|CODE_PORT|TZ|PYTHON_IMAGE|CADDY_IMAGE|NVIM_VERSION|CODE_SERVER_VERSION|K9S_VERSION|AI_ENABLED|AI_PROVIDER|OLLAMA_URL|OLLAMA_NUM_THREADS|AI_BASE_URL|AI_MODEL|AI_API_KEY|AI_API_KEY_FILE)
      if [[ "$value" == \"*\" || "$value" == \'*\' ]]; then value=${value:1:${#value}-2}; fi
      if [[ -z ${!key+x} ]]; then export "$key=$value"; fi
      ;;
  esac
done < .env
engine=$(docker info --format '{{.OSType}} {{.Architecture}}')
case "$engine" in
  'linux x86_64'|'linux amd64') WORKBENCH_ARCH=amd64 ;;
  'linux aarch64'|'linux arm64') WORKBENCH_ARCH=arm64 ;;
  *) echo "Unsupported Docker engine: $engine. Use native Linux amd64 or arm64 containers." >&2; exit 1 ;;
esac
export WORKBENCH_ARCH WORKBENCH_PLATFORM="linux/$WORKBENCH_ARCH"
if [[ -n ${DOCKER_DEFAULT_PLATFORM:-} && "$DOCKER_DEFAULT_PLATFORM" != "$WORKBENCH_PLATFORM" ]]; then
  echo "DOCKER_DEFAULT_PLATFORM conflicts with native $WORKBENCH_PLATFORM; remove that override." >&2
  exit 1
fi
export DEV_UID=${DEV_UID:-$(id -u)} DEV_GID=${DEV_GID:-$(id -g)}
[[ "$DEV_UID" =~ ^[0-9]+$ && "$DEV_UID" != 0 && "$DEV_GID" =~ ^[0-9]+$ ]] || {
  echo 'DEV_UID must be a non-root numeric UID and DEV_GID must be numeric.' >&2; exit 1;
}
export PROJECTS_DIR=${PROJECTS_DIR:-./projects} STATE_ROOT=${STATE_ROOT:-./state}
for variable in PROJECTS_DIR STATE_ROOT; do
  path=${!variable}
  [[ "$path" == /* ]] || path="$root/$path"
  mkdir -p "$path"
  path=$(cd "$path" && pwd -P)
  [[ "$path" != "$root" && "$path" != / && -w "$path" ]] || {
    echo "$variable must be a writable dedicated directory, not the source root or /." >&2; exit 1;
  }
  export "$variable=$path"
done
[[ "$PROJECTS_DIR" != "$STATE_ROOT" && "$PROJECTS_DIR" != "$STATE_ROOT/"* && "$STATE_ROOT" != "$PROJECTS_DIR/"* ]] || {
  echo 'PROJECTS_DIR and STATE_ROOT must be separate directories.' >&2; exit 1;
}
mkdir -p "$STATE_ROOT/workbench"
[[ -w "$STATE_ROOT/workbench" ]] || { echo "Not writable: $STATE_ROOT/workbench" >&2; exit 1; }
export DOCKER_SOCKET=${DOCKER_SOCKET:-/var/run/docker.sock}
[[ -S "$DOCKER_SOCKET" ]] || { echo "Docker socket not found: $DOCKER_SOCKET. Set DOCKER_SOCKET to your local engine socket." >&2; exit 1; }
DOCKER_GID=$(stat -Lc %g "$DOCKER_SOCKET" 2>/dev/null || stat -Lf %g "$DOCKER_SOCKET")
export DOCKER_GID
export AI_ENABLED=${AI_ENABLED:-false}
operation=${1:-doctor}
shift || true
case "$operation" in
  build|prod:build|core:up) AI_ENABLED=false ;;
  ai:build|ai:up) AI_ENABLED=true ;;
esac
case "$AI_ENABLED" in true) WORKBENCH_VARIANT=ai ;; false) WORKBENCH_VARIANT=core ;; *) echo 'AI_ENABLED must be true or false.' >&2; exit 1 ;; esac
export AI_ENABLED WORKBENCH_VARIANT
compose() { docker compose --project-directory "$root" --env-file "$root/.env" -f "$root/compose.yaml" "$@"; }
compose config --quiet
migrate_state() {
  local legacy container kind
  if [[ -n $(ls -A "$STATE_ROOT/workbench") ]]; then return; fi
  for container in python-workbench-dev-1 python-workbench-prod-1; do
    if docker inspect "$container" >/dev/null 2>&1; then
      kind=$(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/home/dev/state"}}{{.Type}}{{end}}{{end}}' "$container")
      [[ "$kind" == volume ]] || continue
      docker stop "$container" >/dev/null
      docker cp "$container:/home/dev/state/." - | tar -xf - -C "$STATE_ROOT/workbench" --exclude='./cache' --exclude='./models'
      echo "Copied saved settings from $container to $STATE_ROOT/workbench. Original volume retained."
      return
    fi
  done
  for legacy in python-workbench_dev-state python-workbench_prod-state; do
    if docker volume inspect "$legacy" >/dev/null 2>&1; then
      echo "Saved volume $legacy exists without a legacy container. Restore it into $STATE_ROOT/workbench before startup; the volume has not been changed." >&2
      exit 1
    fi
  done
}
case "$operation" in
  doctor)
    echo "Native build: $WORKBENCH_PLATFORM; selected variant: $WORKBENCH_VARIANT"
    echo "Projects: $PROJECTS_DIR"
    echo "Persistent state: $STATE_ROOT/workbench"
    echo "Container user: $DEV_UID:$DEV_GID; Compose service: prod (one container)"
    ;;
  build|prod:build|ai:build) compose build --pull prod ;;
  up|prod:up|core:up|ai:up)
    compose build prod
    migrate_state
    compose up -d --wait --no-build --remove-orphans prod
    ;;
  update)
    compose build --pull --no-cache prod
    migrate_state
    compose up -d --wait --no-build --force-recreate --remove-orphans prod
    ;;
  state:migrate) migrate_state ;;
  state:backup)
    mkdir -p "$root/backups"
    archive="$root/backups/workbench-state-$(date +%Y%m%d-%H%M%S).tar.gz"
    tar -czf "$archive" -C "$STATE_ROOT" workbench
    echo "Saved $archive"
    ;;
  state:reset)
    [[ ${WB_CONFIRM:-} == reset ]] || { echo 'Use task state:reset CONFIRM=reset to back up and reseed editable configs.' >&2; exit 2; }
    backup="$STATE_ROOT/config-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup"
    compose stop prod
    for item in config tmux; do
      if [[ -d "$STATE_ROOT/workbench/$item" ]]; then mv "$STATE_ROOT/workbench/$item" "$backup/$item"; fi
    done
    compose up -d --wait --no-build --remove-orphans prod
    echo "Previous configs retained at $backup"
    ;;
  kube:import)
    [[ -f ${WB_CONFIG:-} ]] || { echo 'CONFIG must name an existing portable kubeconfig file.' >&2; exit 2; }
    mkdir -p "$STATE_ROOT/workbench/kube"
    cp "$WB_CONFIG" "$STATE_ROOT/workbench/kube/config"
    chmod 600 "$STATE_ROOT/workbench/kube/config"
    echo 'Saved kubeconfig in persistent workbench state.'
    ;;
  down) compose down --remove-orphans ;;
  test)
    compose config --format json | compose exec -T prod python /opt/workbench/scripts/check-compose.py
    compose exec -T prod /opt/workbench/scripts/test.sh
    ;;
  test:persistence)
    probe=$(mktemp "${TMPDIR:-/tmp}/workbench-persistence.XXXXXX")
    compose exec -T prod python /opt/workbench/scripts/persistence-probe.py write > "$probe"
    compose up -d --wait --no-build --force-recreate --remove-orphans prod
    compose exec -T prod python /opt/workbench/scripts/persistence-probe.py verify < "$probe"
    rm "$probe"
    ;;
  compose) compose "$@" ;;
  *) echo "Unknown host action: $operation" >&2; exit 2 ;;
esac
