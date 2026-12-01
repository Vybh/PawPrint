#!/usr/bin/env bash
# End-to-end demo of both cross-service communication paths, through the gateway:
#   1. SYNCHRONOUS: release-service calls clinic-service directly (REST) to confirm the
#      patient is recovered before accepting the release.
#   2. ASYNCHRONOUS: release-service then publishes an "incident closed" event to RabbitMQ;
#      rescue-service consumes it on its own schedule and closes the incident. The incident's
#      status flips from REPORTED to CLOSED a moment *after* the release call returns -
#      proof the call wasn't synchronous.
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

auth() { curl -s -H "Authorization: Bearer $TOKEN" "$@"; }

echo
echo "==> Logging in"
TOKEN=$(curl -s -X POST "$GATEWAY_URL/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' | jq -r .token)
[ "$TOKEN" != "null" ] && [ -n "$TOKEN" ] || { echo "Login failed"; exit 1; }

echo
echo "==> 1. Report an incident (rescue-service)"
INCIDENT=$(auth -X POST "$GATEWAY_URL/incidents" -H "Content-Type: application/json" \
  -d '{"species":"Owl","location":"Oak Ridge Park"}')
echo "$INCIDENT" | jq .
INCIDENT_ID=$(echo "$INCIDENT" | jq -r .id)
echo "Incident $INCIDENT_ID status: $(echo "$INCIDENT" | jq -r .status)"

echo
echo "==> 2. Admit the animal as a patient (clinic-service calls rescue-service synchronously to validate the incident)"
PATIENT=$(auth -X POST "$GATEWAY_URL/patients" -H "Content-Type: application/json" \
  -d "{\"incidentId\":$INCIDENT_ID,\"species\":\"Owl\",\"treatment\":\"Wing splint\"}")
echo "$PATIENT" | jq .
PATIENT_ID=$(echo "$PATIENT" | jq -r .id)

echo
echo "==> 3. Mark the patient recovered"
auth -X PUT "$GATEWAY_URL/patients/$PATIENT_ID/recover" | jq .

echo
echo "==> 4. Release the animal (release-service -> clinic-service SYNC check, then an ASYNC event to rescue-service)"
RELEASE=$(auth -X POST "$GATEWAY_URL/releases" -H "Content-Type: application/json" \
  -d "{\"patientId\":$PATIENT_ID,\"site\":\"Oak Ridge Park\"}")
echo "$RELEASE" | jq .

echo
echo "==> 5. Incident $INCIDENT_ID status right after the release call returns (likely still REPORTED):"
auth "$GATEWAY_URL/incidents/$INCIDENT_ID" | jq -r '.status'

echo "    Waiting for rescue-service to consume the async event..."
sleep 3

echo "==> 6. Incident $INCIDENT_ID status a moment later (should now be CLOSED):"
auth "$GATEWAY_URL/incidents/$INCIDENT_ID" | jq -r '.status'
