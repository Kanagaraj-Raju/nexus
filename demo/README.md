# Demo helper scripts and configs

Idempotent, self-documenting, opinionated. Run them in this order on demo day:

| File | What it does |
|------|--------------|
| [kind-config.yaml](kind-config.yaml) | kind cluster with port mappings for Ingress |
| [01-create-cluster.sh](01-create-cluster.sh) | Create the kind cluster + ingress + cert-manager |
| [02-install-argocd.sh](02-install-argocd.sh) | Install ArgoCD upstream + UI port-forward |
| [03-deploy-nexus.sh](03-deploy-nexus.sh) | Apply the ArgoCD Applications from this repo |
| [04-get-passwords.sh](04-get-passwords.sh) | Print the ArgoCD + Nexus admin passwords |
| [05-smoke-test.sh](05-smoke-test.sh) | Push image, push chart, install chart end-to-end |
| [99-teardown.sh](99-teardown.sh) | Delete the cluster |
| [hosts-entries.txt](hosts-entries.txt) | Lines to add to your hosts file |
| [sample-chart/](sample-chart/) | Tiny Helm chart used by the smoke test |

> Every script begins with `set -euo pipefail` and prints what it is doing so the audience can follow along on stage.


