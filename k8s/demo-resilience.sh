#!/usr/bin/env bash
# Resilience demo for the rubric: scales rescue-service to 0 replicas and shows that
# clinic-service and release-service - accessed through the gateway, same as always -
# keep answering normally. Then restores rescue-service.
#
# Requires: a running `k8s/deploy.sh` deployment, and `jq` on PATH.
#
# Uses `kubectl port-forward` rather than `minikube service --url`: on the Docker driver
# (the default on macOS/Windows), that command only tunnels traffic for as long as it stays
# running in the foreground, so capturing its URL with `$(...)` grabs a link to a tunnel that
# closes the instant the subshell exits. port-forward has no such caveat.
set -euo pipefail
NS=pawprint
LOCAL_PORT=18084

command -v jq >/dev/null || { echo "jq not found on PATH (brew install jq)"; exit 1; }

kubectl -n "$NS" port-forward svc/gateway-service "$LOCAL_PORT:8084" >/dev/null 2>&1 &
PF_PID=$!
trap 'kill "$PF_PID" 2>/dev/null' EXIT
for _ in $(seq 1 30); do
  curl -s -o /dev/null "http://localhost:$LOCAL_PORT/actuator/health" && break
  sleep 1
done

GATEWAY_URL="http://localhost:$LOCAL_PORT"
echo "Gateway: $GATEWAY_URL (port-forwarded, pid $PF_PID)"

echo
echo "==> Logging in to get a JWT"
TOKEN=$(curl -s -X POST "$GATEWAY_URL/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' | jq -r .token)
[ "$TOKEN" != "null" ] && [ -n "$TOKEN" ] || { echo "Login failed - is the gateway up?"; exit 1; }
echo "Got a token."

echo
echo "==> Before the outage: all three routes answer"
for path in incidents patients releases; do
  code=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$GATEWAY_URL/$path")
  echo "  /$path -> HTTP $code"
done

echo
echo "==> Scaling rescue-service to 0 replicas (simulating an outage)"
kubectl -n "$NS" scale deployment/rescue-service --replicas=0
sleep 5

echo
echo "==> During the outage"
for path in incidents patients releases; do
  code=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$GATEWAY_URL/$path")
  if [ "$path" = "incidents" ]; then
    echo "  /$path -> HTTP $code  (expected to fail - rescue-service is down)"
  else
    echo "  /$path -> HTTP $code  (expected 200 - independent of rescue-service)"
  fi
done

echo
echo "==> Restoring rescue-service"
kubectl -n "$NS" scale deployment/rescue-service --replicas=1
kubectl -n "$NS" rollout status deployment/rescue-service --timeout=120s

echo
echo "==> After recovery"
for path in incidents patients releases; do
  code=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" "$GATEWAY_URL/$path")
  echo "  /$path -> HTTP $code"
done
