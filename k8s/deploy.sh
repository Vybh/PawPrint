#!/usr/bin/env bash
# Builds all four PawPrint services' Docker images straight into Minikube's Docker daemon
# (no registry needed) and applies every manifest in this directory.
#
# Prerequisites: minikube (started: `minikube start`), kubectl, docker, mvn.
set -euo pipefail
cd "$(dirname "$0")/.."

SERVICES=(rescue-service clinic-service release-service gateway-service)

command -v minikube >/dev/null || { echo "minikube not found on PATH"; exit 1; }
command -v kubectl >/dev/null || { echo "kubectl not found on PATH"; exit 1; }

echo "==> Building jars"
for svc in "${SERVICES[@]}"; do
  echo "--- $svc ---"
  (cd "$svc" && mvn -q clean package -DskipTests)
done

echo "==> Pointing this shell's Docker CLI at Minikube's Docker daemon"
eval "$(minikube docker-env)"

echo "==> Building images inside Minikube"
for svc in "${SERVICES[@]}"; do
  echo "--- pawprint/$svc:latest ---"
  docker build -t "pawprint/$svc:latest" "./$svc"
done

echo "==> Applying namespace"
kubectl apply -f k8s/00-namespace.yaml

echo "==> Applying the rest of the manifests"
kubectl apply -f k8s/

echo "==> Waiting for rollouts"
for dep in rabbitmq rescue-service clinic-service release-service gateway-service; do
  kubectl -n pawprint rollout status "deployment/$dep" --timeout=180s
done

echo
echo "All deployments ready. Gateway URL:"
minikube service gateway-service -n pawprint --url
