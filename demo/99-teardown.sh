#!/usr/bin/env bash
# 99-teardown.sh — remove the demo cluster.
set -euo pipefail
echo "==> Deleting kind cluster 'nexus-demo'..."
kind delete cluster --name nexus-demo
echo "Done."
