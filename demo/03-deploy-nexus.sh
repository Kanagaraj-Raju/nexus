#!/usr/bin/env bash
# 03-deploy-nexus.sh — apply the ArgoCD Applications that deploy Nexus.
#
# For the demo we point ArgoCD at this local repository via a hostPath workaround:
# we apply the rendered Application but use the official Sonatype Helm chart
# directly — so this script does NOT require pushing the repo to GitHub.
#
# In a real engagement you would push gitops/ to a Git repo and replace
# repoURL in gitops/argocd/02-application-nexus.yaml.

set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GITOPS_DIR="$(cd "${HERE}/../gitops" && pwd)"

echo "==> Creating namespaces and AppProject..."
kubectl apply -f "${GITOPS_DIR}/argocd/00-namespace.yaml"
kubectl apply -f "${GITOPS_DIR}/argocd/01-appproject-platform.yaml"

echo
echo "==> For the offline demo, we install Nexus directly via Helm."
echo "    (The ArgoCD Applications in gitops/argocd/ are the real-world version,"
echo "     pointing at a Git repo — push gitops/ to GitHub and apply those instead.)"
echo
helm repo add sonatype https://sonatype.github.io/helm3-charts/ 2>/dev/null || true
helm repo update

helm upgrade --install nexus sonatype/nexus-repository-manager \
  --namespace nexus \
  --create-namespace \
  --version 67.1.0 \
  -f "${GITOPS_DIR}/helm/nexus/values.yaml"

echo
echo "==> Waiting for Nexus pod to be ready (this can take 2-3 minutes on first start)..."
kubectl rollout status -n nexus statefulset/nexus-nexus-repository-manager --timeout=600s

echo
echo "==> Applying our umbrella chart's extra resources (Ingress + seed Job + backup CronJob)..."
helm template nexus-extras "${GITOPS_DIR}/helm/nexus" \
  --namespace nexus \
  --include-crds=false \
  --show-only templates/ingress.yaml \
  --show-only templates/nexus-config-job.yaml \
  --show-only templates/backup-cronjob.yaml \
  | kubectl apply -n nexus -f - || true

echo
echo "==> Done. Check ./04-get-passwords.sh for the bootstrap admin password."
echo "    Open https://nexus.demo.local once the hosts file is configured."


