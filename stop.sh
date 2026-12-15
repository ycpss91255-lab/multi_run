#!/usr/bin/env bash
# stop.sh - Stop all multi_run containers

set -euo pipefail

# shellcheck source=script/lib.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/script/lib.sh"

usage() {
    cat >&2 <<'EOF'
Usage: ./stop.sh [-h]

Stop all multi_run containers and clean up.

Options:
  -h, --help    Show this help
EOF
    exit 0
}

[[ "${1:-}" =~ ^(-h|--help)$ ]] && usage

[[ -f "${GENERATED_COMPOSE}" ]] || _error "No active session."

_log "Stopping containers..."
project=$(docker compose -f "${GENERATED_COMPOSE}" config --format json |
    python3 -c 'import json, sys; print(json.load(sys.stdin)["name"])')
docker compose -f "${GENERATED_COMPOSE}" down --remove-orphans

project_filter="label=com.docker.compose.project=${project}"
networks=$(docker network ls --filter "${project_filter}" --quiet --no-trunc)
while IFS= read -r network; do
    [[ -n "${network}" ]] || continue
    docker network rm "${network}" || true
done <<< "${networks}"

remaining=$(docker ps -aq --filter "${project_filter}")
[[ -z "${remaining}" ]] || _error "Containers remain in Compose project ${project}."

remaining=$(docker network ls --filter "${project_filter}" --quiet)
[[ -z "${remaining}" ]] || _error "Networks remain in Compose project ${project}."

rm -f "${GENERATED_COMPOSE}" "${STATE_FILE}" "${PENDING_COMPOSE}"
_log "All containers stopped."
