#!/usr/bin/env bash
# Starts RabbitMQ (via Docker) and all four PawPrint services in the background with
# `mvn spring-boot:run`, plus the dashboard (frontend/index.html) on http://localhost:8080.
#   ./run-all.sh        start everything and wait until it is up
#   ./run-all.sh stop   stop everything
# Logs are written to ./logs/<service>.log
#
# RabbitMQ backs the asynchronous "incident closed" event (release-service -> rescue-service).
# Without it, POST /releases will fail - the other endpoints are unaffected.

set -euo pipefail
cd "$(dirname "$0")"

SERVICES=("rescue-service:8081" "clinic-service:8082" "release-service:8083" "gateway-service:8084")
FRONTEND_PORT=8080
RABBITMQ_CONTAINER=pawprint-rabbitmq

stop_all() {
  for entry in "${SERVICES[@]}"; do
    name="${entry%%:*}"; port="${entry##*:}"
    pids=$(lsof -ti "tcp:${port}" -sTCP:LISTEN 2>/dev/null || true)
    if [ -n "$pids" ]; then
      echo "Stopping ${name} (port ${port})"
      kill $pids
    else
      echo "${name} is not running"
    fi
  done
  pids=$(lsof -ti "tcp:${FRONTEND_PORT}" -sTCP:LISTEN 2>/dev/null || true)
  if [ -n "$pids" ]; then echo "Stopping dashboard (port ${FRONTEND_PORT})"; kill $pids; fi
  if command -v docker >/dev/null && docker ps -q -f "name=^${RABBITMQ_CONTAINER}$" | grep -q .; then
    echo "Stopping RabbitMQ container"
    docker stop "$RABBITMQ_CONTAINER" >/dev/null
  fi
}

if [ "${1:-}" = "stop" ]; then
  stop_all
  exit 0
fi

command -v mvn >/dev/null || { echo "mvn not found on PATH"; exit 1; }
mkdir -p logs

if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  if docker ps -q -f "name=^${RABBITMQ_CONTAINER}$" | grep -q .; then
    echo "RabbitMQ container already running"
  elif docker ps -aq -f "name=^${RABBITMQ_CONTAINER}$" | grep -q .; then
    echo "Starting existing RabbitMQ container"
    docker start "$RABBITMQ_CONTAINER" >/dev/null
  else
    echo "Starting RabbitMQ container (management UI: http://localhost:15672, guest/guest)"
    docker run -d --name "$RABBITMQ_CONTAINER" -p 5672:5672 -p 15672:15672 rabbitmq:3-management-alpine >/dev/null
  fi
else
  echo "Docker not available/running - skipping RabbitMQ. POST /releases will fail until a broker is reachable on localhost:5672."
fi

for entry in "${SERVICES[@]}"; do
  name="${entry%%:*}"; port="${entry##*:}"
  if lsof -ti "tcp:${port}" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Port ${port} is already in use - skipping ${name}"
    continue
  fi
  echo "Starting ${name} on port ${port} (log: logs/${name}.log)"
  (cd "$name" && nohup mvn -q spring-boot:run > "../logs/${name}.log" 2>&1 &)
done

echo "Waiting for services to come up..."
for entry in "${SERVICES[@]}"; do
  name="${entry%%:*}"; port="${entry##*:}"
  for _ in $(seq 1 90); do
    if curl -s -o /dev/null "http://localhost:${port}/"; then
      echo "  ${name} is up on http://localhost:${port}"
      continue 2
    fi
    sleep 1
  done
  echo "  ${name} did not start within 90s - check logs/${name}.log"
done

if lsof -ti "tcp:${FRONTEND_PORT}" -sTCP:LISTEN >/dev/null 2>&1; then
  echo "Port ${FRONTEND_PORT} is already in use - not starting the dashboard server"
elif command -v python3 >/dev/null; then
  nohup python3 -m http.server "${FRONTEND_PORT}" --bind 127.0.0.1 --directory frontend > logs/frontend.log 2>&1 &
  sleep 1
  echo "Dashboard: http://localhost:${FRONTEND_PORT}"
else
  echo "python3 not found - open frontend/index.html directly in your browser instead"
fi

echo "Done. Stop everything with: ./run-all.sh stop"
