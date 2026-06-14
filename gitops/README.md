# GitOps repository — Nexus on Kubernetes via ArgoCD

This folder is structured the way you would lay out a real GitOps mono-repo. In a real engagement it would be its own Git repository (e.g. `infra-gitops`), and ArgoCD would point at it.

```
gitops/
├── argocd/                         # ArgoCD bootstrap + Application manifests
│   ├── 00-namespace.yaml
│   ├── 01-appproject-platform.yaml
│   ├── 02-application-nexus.yaml
│   └── 03-application-ingress-nginx.yaml
├── helm/
│   └── nexus/
│       ├── Chart.yaml              # umbrella chart that depends on sonatype/nexus-repository-manager
│       ├── values.yaml             # base values (demo profile)
│       ├── values-prod.yaml        # production overrides (do NOT apply in demo cluster)
│       └── templates/
│           ├── ingress.yaml        # Ingress with TLS (UI + docker connector)
│           ├── nexus-config-job.yaml  # post-install Job to seed repos via REST
│           └── backup-cronjob.yaml # nightly export task trigger
└── manifests/                      # raw K8s for "no Helm" comparison
    ├── 10-namespace.yaml
    ├── 20-pvc.yaml
    ├── 30-secret-admin.yaml
    ├── 40-statefulset.yaml
    ├── 50-service.yaml
    └── 60-ingress.yaml
```

## How a senior engineer reads this folder

1. `argocd/02-application-nexus.yaml` — entry point. ArgoCD pulls *this* repo, finds the Helm chart at `helm/nexus`, renders it with `values.yaml`, applies to namespace `nexus`.
2. `helm/nexus/Chart.yaml` — declares a dependency on the official `sonatype/nexus-repository-manager` chart, so we never fork it. Our chart only adds extras (Ingress, post-install seeding Job, backup CronJob).
3. `helm/nexus/values.yaml` — opinionated defaults safe for the demo cluster.
4. `helm/nexus/values-prod.yaml` — what changes in production (PostgreSQL, S3, OIDC, HPA off, replicas, larger heap).

## Apply order on a clean cluster

```mermaid
sequenceDiagram
    participant Op as Operator
    participant Cl as kind cluster
    participant A as ArgoCD
    participant N as Nexus

    Op->>Cl: kubectl create ns argocd
    Op->>Cl: kubectl apply -f argocd/install.yaml (upstream)
    Op->>A: kubectl apply -f gitops/argocd/00-namespace.yaml
    Op->>A: kubectl apply -f gitops/argocd/01-appproject-platform.yaml
    Op->>A: kubectl apply -f gitops/argocd/02-application-nexus.yaml
    A->>Cl: helm template + apply
    Cl->>N: StatefulSet, Service, Ingress, PVC
    N-->>A: healthy
    A-->>Op: Synced + Healthy
```

## Two-cluster narrative for the demo

To avoid the cliché single-cluster demo, mention (do not necessarily build) the production target:

- **Demo cluster** (`kind`) — runs ArgoCD + Nexus side by side. Fast feedback.
- **Production cluster pattern** — ArgoCD lives on a *management* cluster, Nexus is deployed onto one or more *workload* clusters via the `destination.server` field of each ArgoCD Application.

Same Git repo, different `Application` per environment — exactly the "promotion through Git" story your audience expects.


