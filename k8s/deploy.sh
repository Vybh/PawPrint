#!/usr/bin/env bash
# Builds all four PawPrint services' Docker images with the host's Docker daemon, loads
# them into Minikube with `minikube image load` (no registry needed), and applies every
# manifest in this directory.
#
# Note: this intentionally does NOT use `eval $(minikube docker-env)` + `docker build` -
# on a containerd-runtime Minikube (the default on newer minikube/Docker Desktop setups),
# that docker-env is an experimental SSH shim that breaks buildx ("404 page not found").
# Building on the host and `minikube image load`-ing works regardless of the cluster's
# container runtime.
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

echo "==> Building images with the host Docker daemon"
for svc in "${SERVICES[@]}"; do
  echo "--- pawprint/$svc:latest ---"
  docker build -t "pawprint/$svc:latest" "./$svc"
done

echo "==> Loading images into Minikube"
for svc in "${SERVICES[@]}"; do
  echo "--- pawprint/$svc:latest ---"
  minikube image load "pawprint/$svc:latest"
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
