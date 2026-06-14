#!/usr/bin/env bash
# 04-get-passwords.sh — print the ArgoCD and Nexus admin passwords.
set -euo pipefail

echo "===== ArgoCD admin password ====="
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" 2>/dev/null | base64 -d || echo "(secret not present — already rotated?)"
echo

echo "===== Nexus admin password ====="
# The Sonatype Helm chart writes 'admin.password' file inside /nexus-data on first start.
POD=$(kubectl -n nexus get pod -l app.kubernetes.io/name=nexus-repository-manager -o jsonpath='{.items[0].metadata.name}')
kubectl -n nexus exec "${POD}" -- cat /nexus-data/admin.password 2>/dev/null \
  || echo "(file already removed — password was changed at first login)"
echo