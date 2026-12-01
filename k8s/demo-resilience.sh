#!/usr/bin/env bash
# Resilience demo for the rubric: scales rescue-service to 0 replicas and shows that
# clinic-service and release-service - accessed through the gateway, same as always -
# keep answering normally. Then restores rescue-service.
#
# Requires: a running `k8s/deploy.sh` deployment, and `jq` on PATH.
set -euo pipefail
NS=pawprint

command -v jq >/dev/null || { echo "jq not found on PATH (brew install jq)"; exit 1; }

GATEWAY_URL=$(minikube service gateway-service -n "$NS" --url)
echo "Gateway: $GATEWAY_URL"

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
