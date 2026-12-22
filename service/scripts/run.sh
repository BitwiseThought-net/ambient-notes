#!/usr/bin/env bash
# Build if needed, start the stack and wait until it is healthy.
# Usage: ./scripts/run.sh [--with-ollama]
set -euo pipefail
source "$(dirname "$0")/common.sh"
parse_args "$@"
ensure_docker
ensure_env
compose up -d --build

echo "Waiting for the service to become healthy..."
for _ in $(seq 1 60); do
  if compose exec -T ambient-notes-service python -c \
    "import urllib.request; urllib.request.urlopen('http://localhost:8080/api/v1/health', timeout=3)" >/dev/null 2>&1; then
    address=$(compose port ambient-notes-service 8080)
    echo "Service is up on port ${address##*:}. Your API key is API_KEYS in service/.env"
    exit 0
  fi
  sleep 2
done
die "Not healthy in time. Check: docker compose logs ambient-notes-service"
