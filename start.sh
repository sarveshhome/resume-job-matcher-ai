#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

usage() {
  cat <<'EOF'
Usage: ./start.sh [options]

Starts the Resume & Job Matcher stack.

Options:
  --local      Run services locally instead of with Docker
  --detach     Run Docker containers in the background
  --down       Stop and remove containers
  -h, --help   Show this help

With no options, runs Docker Compose in the foreground.
EOF
}

MODE="docker"
DETACH=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local) MODE="local" ;;
    --detach|-d) DETACH=true ;;
    --down) MODE="down" ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done

print_urls() {
  echo ""
  echo "Frontend:    http://localhost:5173"
  echo "API:         http://localhost:8080/swagger"
  echo "AI service:  http://localhost:8000/docs"
  echo ""
}

wait_for() {
  local name="$1" url="$2"
  for _ in $(seq 1 60); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      echo "  $name ready"
      return 0
    fi
    sleep 1
  done
  echo "  Warning: timed out waiting for $name ($url)" >&2
  return 1
}

case "$MODE" in
  down)
    docker compose down
    exit 0
    ;;
  local)
    exec "$ROOT_DIR/.startproject.sh"
    ;;
  docker)
    command -v docker >/dev/null 2>&1 || {
      echo "Error: Docker is required (or use --local)." >&2
      exit 1
    }
    if ! docker info >/dev/null 2>&1; then
      echo "Error: Docker is not running. Start Docker Desktop and try again." >&2
      exit 1
    fi

    if [[ "$DETACH" == true ]]; then
      docker compose up --build -d
      echo "Waiting for services..."
      wait_for "AI service" "http://localhost:8000/health" || true
      wait_for "API" "http://localhost:8080/health" || true
      wait_for "Frontend" "http://localhost:5173" || true
      print_urls
      echo "Run ./start.sh --down to stop."
    else
      print_urls
      echo "Starting services (Ctrl+C to stop)..."
      docker compose up --build
    fi
    ;;
esac
