#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

IMAGE_NAME="free-claude-code-isolated:latest"
CONTAINER_NAME="free-claude-code-isolated"
OMNIROUTE_NETWORK="${OMNIROUTE_NETWORK:-hermes-net}"
OMNIROUTE_CONTAINER_NAME="${OMNIROUTE_CONTAINER_NAME:-omniroute}"
UPSTREAM_REPO="${UPSTREAM_REPO:-https://github.com/Alishahryar1/free-claude-code.git}"
UPSTREAM_REF="${UPSTREAM_REF:-e0e45a6a6a68e218f96e70c8b050bbfb2f08d89b}"
FCC_BASE_URL="${FCC_BASE_URL:-http://127.0.0.1:18082}"

if [[ ! -f .env.container ]]; then
  echo "Missing .env.container. Create it from .env.container.example first."
  echo "  cp .env.container.example .env.container"
  exit 1
fi

ensure_omniroute_ready() {
  if ! docker container inspect "$OMNIROUTE_CONTAINER_NAME" >/dev/null 2>&1; then
    echo "Required OmniRoute container is missing: $OMNIROUTE_CONTAINER_NAME"
    echo "Start OmniRoute first (for this host: /vm-kb/hermes/run-hermes.sh)."
    exit 1
  fi

  if [[ "$(docker inspect -f '{{.State.Running}}' "$OMNIROUTE_CONTAINER_NAME")" != "true" ]]; then
    echo "Starting required OmniRoute container: $OMNIROUTE_CONTAINER_NAME"
    docker start "$OMNIROUTE_CONTAINER_NAME" >/dev/null
  fi

  omni_health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$OMNIROUTE_CONTAINER_NAME")"
  if [[ "$omni_health" != "healthy" && "$omni_health" != "none" ]]; then
    echo "Required OmniRoute container is not healthy: $OMNIROUTE_CONTAINER_NAME ($omni_health)"
    exit 1
  fi

  omni_networks="$(docker inspect -f '{{json .NetworkSettings.Networks}}' "$OMNIROUTE_CONTAINER_NAME")"
  if [[ "$omni_networks" != *"\"$OMNIROUTE_NETWORK\":"* ]]; then
    echo "Required OmniRoute container is not connected to network: $OMNIROUTE_NETWORK"
    echo "Connect it first: docker network connect $OMNIROUTE_NETWORK $OMNIROUTE_CONTAINER_NAME"
    exit 1
  fi
}

ensure_omniroute_ready

docker build \
  --build-arg "UPSTREAM_REPO=$UPSTREAM_REPO" \
  --build-arg "UPSTREAM_REF=$UPSTREAM_REF" \
  -t "$IMAGE_NAME" \
  .
docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
docker run -d \
  --name "$CONTAINER_NAME" \
  --env-file .env.container \
  --network "$OMNIROUTE_NETWORK" \
  --add-host host.docker.internal:host-gateway \
  -p 18082:8082 \
  "$IMAGE_NAME"

AUTH_TOKEN="$(sed -n 's/^ANTHROPIC_AUTH_TOKEN=//p' .env.container | head -n 1)"
if [[ -z "$AUTH_TOKEN" ]]; then
  echo "Missing ANTHROPIC_AUTH_TOKEN in .env.container."
  exit 1
fi

echo "Container started: $CONTAINER_NAME"
echo "Host endpoint: $FCC_BASE_URL (root requires API key)"
echo "Check logs: docker logs -f $CONTAINER_NAME"
BASE_URL="$FCC_BASE_URL" AUTH_TOKEN="$AUTH_TOKEN" ./verify.sh

if [[ "${FCC_LAUNCH_CLAUDE:-1}" == "0" ]]; then
  echo "FCC proxy is ready. Set FCC_LAUNCH_CLAUDE=1 to launch Claude Code."
  exit 0
fi

if ! command -v claude >/dev/null 2>&1; then
  echo "FCC proxy is ready, but the host Claude Code CLI is not installed or not on PATH."
  echo "Install Claude Code, or run with FCC_LAUNCH_CLAUDE=0 for server-only startup."
  exit 1
fi

echo "Launching Claude Code through FCC..."
exec env \
  ANTHROPIC_BASE_URL="$FCC_BASE_URL" \
  ANTHROPIC_AUTH_TOKEN="$AUTH_TOKEN" \
  claude "$@"
