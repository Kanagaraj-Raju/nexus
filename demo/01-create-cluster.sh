#!/usr/bin/env bash
# 01-create-cluster.sh — bring up the kind cluster + ingress controller + cert-manager.
set -euo pipefail

CLUSTER_NAME="nexus-demo"
HERE="$(cd "$(dirname "$0")" && pwd)"

echo "==> Creating kind cluster '${CLUSTER_NAME}'..."
if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
  echo "Cluster already exists, skipping."
else
  kind create cluster --config "${HERE}/kind-config.yaml"
fi

echo "==> Installing ingress-nginx..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/kind/deploy.yaml

echo "==> Waiting for ingress-nginx to be ready..."
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=180s

echo "==> Installing cert-manager (optional, for production-shape demo)..."
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.15.3/cert-manager.yaml
kubectl wait --namespace cert-manager \
  --for=condition=Available deployment --all --timeout=180s

echo
echo "Cluster is ready."
echo "Add the lines from demo/hosts-entries.txt to your hosts file before opening the UI."


