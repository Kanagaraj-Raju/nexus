#!/usr/bin/env bash
# Push a Helm chart to Nexus helm-hosted.
# Usage: ./push-chart.sh path/to/chart [tag]
# Env: NEXUS_USER, NEXUS_PASS, NEXUS_HOST (default nexus.demo.local)

set -euo pipefail

CHART_DIR="${1:?usage: $0 <chart-dir> [tag]}"
TAG="${2:-}"
NEXUS_HOST="${NEXUS_HOST:-nexus.demo.local}"
: "${NEXUS_USER:?NEXUS_USER must be set}"
: "${NEXUS_PASS:?NEXUS_PASS must be set}"

if [[ -n "$TAG" ]]; then
  yq -i ".appVersion = strenv(TAG)" "$CHART_DIR/Chart.yaml"
  yq -i ".image.tag = strenv(TAG)"  "$CHART_DIR/values.yaml"
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

helm dependency update "$CHART_DIR"
helm package "$CHART_DIR" -d "$WORKDIR"

for f in "$WORKDIR"/*.tgz; do
  echo "Uploading $(basename "$f") to https://${NEXUS_HOST}/repository/helm-hosted/"
  curl -fsS -u "$NEXUS_USER:$NEXUS_PASS" \
    --upload-file "$f" \
    "https://${NEXUS_HOST}/repository/helm-hosted/$(basename "$f")"
done

echo "Done."
