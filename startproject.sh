#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

LOG_DIR="$ROOT_DIR/.startproject-logs"
AI_LOG="$LOG_DIR/ai-service.log"
API_LOG="$LOG_DIR/api.log"
UI_LOG="$LOG_DIR/frontend.log"
AI_VENV="$ROOT_DIR/services/ai-service/.venv"

mkdir -p "$LOG_DIR"

pids=()

info() { printf '[startproject] %s\n' "$*"; }
die() { printf '[startproject] ERROR: %s\n' "$*" >&2; exit 1; }

cleanup() {
  local status=$?
  trap - EXIT INT TERM
  info "Stopping local services..."
  for pid in ${pids[@]+"${pids[@]}"}; do
    kill "$pid" 2>/dev/null || true
  done
  sleep 1
  for pid in ${pids[@]+"${pids[@]}"}; do
    kill -KILL "$pid" 2>/dev/null || true
  done
  wait 2>/dev/null || true
  info "Stopped. Logs are in $LOG_DIR"
  exit "$status"
}
trap cleanup EXIT INT TERM

port_open() {
  (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

check_port() {
  if port_open "$1"; then
    die "Port $1 is already in use. Stop the process using it, or run ./start.sh --down if it is the Docker stack."
  fi
}

PYTHON_BIN="${PYTHON_BIN:-}"
if [[ -z "$PYTHON_BIN" ]]; then
  for candidate in python3.12 python3.11 python3.10 python3; do
    if command -v "$candidate" >/dev/null 2>&1; then
      PYTHON_BIN="$candidate"
      break
    fi
  done
fi

for cmd in dotnet node npm curl; do
  command -v "$cmd" >/dev/null 2>&1 || die "$cmd is required but was not found in PATH."
done
[[ -n "$PYTHON_BIN" ]] || die "Python 3 is required but was not found in PATH."

check_port 8000
check_port 8080
check_port 5173

info "Using $PYTHON_BIN ($($PYTHON_BIN --version 2>&1))"
info "Installing AI service dependencies..."
if [[ ! -x "$AI_VENV/bin/uvicorn" ]]; then
  "$PYTHON_BIN" -m venv "$AI_VENV" || die "Failed to create the Python virtual environment."
fi
"$AI_VENV/bin/pip" install -q -r "$ROOT_DIR/services/ai-service/requirements.txt" \
  || die "Failed to install AI service dependencies."

info "Building API..."
( cd "$ROOT_DIR/services/api" && dotnet build -c Debug --nologo -v q ) >"$LOG_DIR/api-build.log" 2>&1 \
  || die "API build failed. See $LOG_DIR/api-build.log"

info "Starting AI service on http://localhost:8000 ..."
(
  cd "$ROOT_DIR/services/ai-service"
  exec .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
) >"$AI_LOG" 2>&1 &
pids+=($!)

info "Starting API on http://localhost:8080 ..."
(
  cd "$ROOT_DIR/services/api"
  exec dotnet bin/Debug/net10.0/ResumeMatcher.Api.dll --urls http://localhost:8080
) >"$API_LOG" 2>&1 &
pids+=($!)

info "Installing frontend dependencies..."
if [[ ! -x "$ROOT_DIR/frontend/node_modules/.bin/vite" ]]; then
  if [[ -f "$ROOT_DIR/frontend/package-lock.json" ]]; then
    ( cd "$ROOT_DIR/frontend" && npm ci ) >"$LOG_DIR/frontend-install.log" 2>&1 \
      || die "Failed to install frontend dependencies. See $LOG_DIR/frontend-install.log"
  else
    ( cd "$ROOT_DIR/frontend" && npm install ) >"$LOG_DIR/frontend-install.log" 2>&1 \
      || die "Failed to install frontend dependencies. See $LOG_DIR/frontend-install.log"
  fi
fi

info "Starting frontend on http://localhost:5173 ..."
(
  cd "$ROOT_DIR/frontend"
  exec ./node_modules/.bin/vite --host 0.0.0.0
) >"$UI_LOG" 2>&1 &
pids+=($!)

wait_for() {
  local name="$1" url="$2" log="$3" pid="$4" i
  for i in $(seq 1 90); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      info "$name is ready"
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "--- last 30 lines of $log ---" >&2
      tail -n 30 "$log" >&2 || true
      die "$name exited during startup."
    fi
    sleep 1
  done
  echo "--- last 30 lines of $log ---" >&2
  tail -n 30 "$log" >&2 || true
  die "Timed out waiting for $name."
}

wait_for "AI service" "http://localhost:8000/health" "$AI_LOG" "${pids[0]}"
wait_for "API" "http://localhost:8080/health" "$API_LOG" "${pids[1]}"
wait_for "Frontend" "http://localhost:5173" "$UI_LOG" "${pids[2]}"

cat <<EOF

All services are running locally:

  Frontend:    http://localhost:5173
  API:         http://localhost:8080/swagger
  AI service:  http://localhost:8000/docs

Logs: $LOG_DIR
Press Ctrl+C to stop.
EOF

while true; do
  for pid in "${pids[@]}"; do
    if ! kill -0 "$pid" 2>/dev/null; then
      die "A local service exited unexpectedly. See $LOG_DIR."
    fi
  done
  sleep 2
done
