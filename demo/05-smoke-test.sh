#!/usr/bin/env bash
# 05-smoke-test.sh — end-to-end smoke test:
#   - login to Nexus Docker registry
#   - pull through proxy
#   - push internal image
#   - push Helm chart
#   - install chart, verify pod runs
#
# Requires: docker, helm, curl, kubectl, the cluster from 01-create-cluster.sh,
# and Nexus from 03-deploy-nexus.sh, with hosts file entries applied.

set -euo pipefail

NEXUS_HOST="${NEXUS_HOST:-nexus.demo.local}"
DOCKER_HOST="${DOCKER_HOST:-docker.demo.local}"
NEXUS_USER="${NEXUS_USER:-admin}"
NEXUS_PASS="${NEXUS_PASS:?Set NEXUS_PASS env var (see 04-get-passwords.sh)}"

HERE="$(cd "$(dirname "$0")" && pwd)"
SAMPLE_CHART="${HERE}/sample-chart"

echo "==> 1/5 docker login"
echo "${NEXUS_PASS}" | docker login "${DOCKER_HOST}" -u "${NEXUS_USER}" --password-stdin

echo "==> 2/5 docker pull through Nexus proxy (alpine:3.20)"
time docker pull "${DOCKER_HOST}/library/alpine:3.20"

echo "==> 3/5 build & push internal image"
TMP=$(mktemp -d)
cat > "${TMP}/Dockerfile" <<'DOCKERFILE'
FROM alpine:3.20
CMD ["echo", "hello from nexus demo"]
DOCKERFILE
docker build -t "${DOCKER_HOST}/demo/hello:1.0.0" "${TMP}"
docker push "${DOCKER_HOST}/demo/hello:1.0.0"

echo "==> 4/5 push Helm chart"
TAG=1.0.0
helm package "${SAMPLE_CHART}" -d "${TMP}"
curl -fsS -u "${NEXUS_USER}:${NEXUS_PASS}" \
  --upload-file "${TMP}"/sample-*.tgz \
  "https://${NEXUS_HOST}/repository/helm-hosted/$(basename "${TMP}"/sample-*.tgz)"

echo "==> 5/5 install chart and verify pod"
helm repo add nx-internal "https://${NEXUS_HOST}/repository/helm-hosted/" \
  --username "${NEXUS_USER}" --password "${NEXUS_PASS}" --force-update
helm repo update
kubectl create namespace sample --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install sample nx-internal/sample -n sample --version "${TAG}"
kubectl -n sample rollout status deployment/sample --timeout=120s
kubectl -n sample logs deployment/sample --tail=5

echo
echo "Smoke test passed."