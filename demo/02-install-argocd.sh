#!/usr/bin/env bash
# 02-install-argocd.sh — install ArgoCD into the cluster.
set -euo pipefail

NAMESPACE="argocd"
ARGOCD_VERSION="v2.11.7"

echo "==> Installing ArgoCD ${ARGOCD_VERSION} into namespace '${NAMESPACE}'..."
kubectl create namespace "${NAMESPACE}" --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n "${NAMESPACE}" -f \
  "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

echo "==> Waiting for ArgoCD to be ready..."
kubectl rollout status -n "${NAMESPACE}" deployment/argocd-server --timeout=300s
kubectl rollout status -n "${NAMESPACE}" deployment/argocd-repo-server --timeout=300s

echo "==> ArgoCD is ready."
echo
echo "Open the ArgoCD UI by running, in a separate terminal:"
echo "  kubectl port-forward -n argocd svc/argocd-server 8080:443"
echo
echo "Then go to https://localhost:8080  (accept the self-signed cert)"
echo "Username: admin"
echo "Password: see ./04-get-passwords.sh"


