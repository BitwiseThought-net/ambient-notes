#!/usr/bin/env bash
# Build the service image, installing Docker first if needed.
# Usage: ./scripts/build.sh [--with-ollama]
set -euo pipefail
source "$(dirname "$0")/common.sh"
parse_args "$@"
ensure_docker
ensure_env
compose build
