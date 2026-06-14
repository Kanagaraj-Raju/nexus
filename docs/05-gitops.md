# 5. GitOps Demonstration

## 5.1 Why GitOps for Nexus

The core idea of GitOps is simple:

1. **Git is the source of truth** for desired state (manifests, Helm values).
2. A **reconciliation agent** running *inside* the cluster (ArgoCD here) continually compares actual state with desired state and applies the difference.
3. **No human ever runs `kubectl apply`** in the production path. Changes flow through PRs, reviews, merges.

Applied to Nexus, this gives a deployment that is:

- **Reviewable** — every change is a Git diff seen by a peer.
- **Repeatable** — the same Git revision rebuilds an identical Nexus on a fresh cluster.
- **Recoverable** — `git revert` is your rollback button.
- **Self-healing** — drift (someone hand-edits the StatefulSet) gets reverted automatically.
- **Auditable** — `git log` is your change log.

```mermaid
sequenceDiagram
    participant Dev as Engineer
    participant Git as infra-gitops repo
    participant CI as PR review (humans + checks)
    participant ArgoCD as ArgoCD
    participant K8s as Kubernetes / Nexus

    Dev->>Git: PR raises Nexus values change
    Git->>CI: Run helm lint, kubeconform, OPA / conftest
    CI-->>Dev: Approve & merge
    Git-->>ArgoCD: webhook (or 3-min poll)
    ArgoCD->>K8s: helm template + apply
    K8s-->>ArgoCD: status -> Healthy
    ArgoCD-->>Dev: Synced + Healthy
```

## 5.2 Recommended repository layout

We model **two** repositories — the realistic enterprise pattern. (For the demo, you can keep them as folders inside one repo.)

```
infra-gitops/                       <-- platform team owns this
├── argocd/
│   ├── bootstrap/                  <-- App-of-apps that creates everything below
│   │   └── root-app.yaml
│   ├── apps/                       <-- one Application per platform service
│   │   ├── nexus.yaml
│   │   ├── ingress-nginx.yaml
│   │   ├── cert-manager.yaml
│   │   └── monitoring.yaml
│   └── projects/
│       └── platform.yaml           <-- AppProject scope
├── helm/
│   ├── nexus/                      <-- umbrella chart (this package)
│   │   ├── Chart.yaml
│   │   ├── values.yaml             <-- demo / dev
│   │   ├── values-stage.yaml
│   │   └── values-prod.yaml
│   └── ...
├── policies/                       <-- OPA / Kyverno bundles
│   └── allowed-registries.yaml
└── README.md

app-team-repo/                      <-- application team owns this
├── src/
├── Dockerfile
├── helm/myapp/                     <-- chart published TO Nexus
├── .github/workflows/
│   ├── ci.yaml                     <-- build, test, push to Nexus
│   └── release.yaml                <-- promote artifacts
└── argocd/                         <-- their own Application(s) referencing Nexus
    └── myapp.yaml
```

**Key separation of concerns to call out on the slide:**

- **Platform team** owns `infra-gitops` — Nexus itself, Ingress, cert-manager, ArgoCD.
- **Application teams** own their app repo — they *consume* Nexus, they don't *operate* it.
- They meet at a **contract**: the Nexus repository URL, credentials issued via SSO, RBAC roles allocated by the platform team.

## 5.3 The "App of Apps" bootstrap pattern

To bring up an empty cluster, you only need to apply *one* manifest — the root Application. It then declares all the others. This is what makes "rebuild the platform from Git in 10 minutes" credible.

```mermaid
flowchart TD
    ROOT[Application: root<br/>points at argocd/apps/]
    ROOT --> A1[Application: ingress-nginx]
    ROOT --> A2[Application: cert-manager]
    ROOT --> A3[Application: nexus]
    ROOT --> A4[Application: monitoring]
    A3 --> CHART[helm/nexus chart<br/>+ values.yaml]
    CHART --> K[Kubernetes objects<br/>StatefulSet, Service, Ingress, PVC, Job, CronJob]
```

Example root Application (kept in [gitops/argocd/](../gitops/argocd/) is the per-app version; for the demo we apply each app directly to keep the narrative simple, but mention this pattern):

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: root
  namespace: argocd
spec:
  project: platform
  source:
    repoURL: https://github.com/your-org/infra-gitops.git
    targetRevision: main
    path: gitops/argocd            # directory containing all child Applications
    directory:
      recurse: true
  destination:
    server: https://kubernetes.default.svc
    namespace: argocd
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

## 5.4 Promotion model (Dev → Stage → Prod)

GitOps shines when the same chart drives multiple environments via overlay values:

```mermaid
flowchart LR
    subgraph DevEnv[Dev cluster]
      DA[Application: nexus<br/>values.yaml + values-dev.yaml]
    end
    subgraph StageEnv[Stage cluster]
      SA[Application: nexus<br/>values.yaml + values-stage.yaml]
    end
    subgraph ProdEnv[Prod cluster]
      PA[Application: nexus<br/>values.yaml + values-prod.yaml]
    end
    Repo[(infra-gitops repo<br/>main branch)] --> DA
    Repo --> SA
    Repo --> PA
```

A **promotion** is just a PR that bumps a version in `values-stage.yaml`, then later in `values-prod.yaml`. No magic, no scripts.

## 5.5 Mid-demo "wow" moment

After Nexus is healthy and ArgoCD shows green, do this on stage:

1. Edit `helm/nexus/values.yaml` in your IDE — change `seed.enabled: true` to `false` (or vice-versa), or change the Ingress hostname.
2. `git commit -am "demo: change Nexus ingress host"`
3. `git push` (or just refresh ArgoCD if you use a local repo).
4. Watch ArgoCD detect drift, sync, apply.
5. Roll back with `git revert HEAD && git push`.

Speaker line: *"This is what production change management looks like — a pull request, a review, a merge. The cluster did the rest."*

## 5.6 What to avoid (and call out before being asked)

- **Putting secrets in plain Git.** Use SealedSecrets, External Secrets, or SOPS. Mention this proactively.
- **Auto-sync on `prune: true` for critical PVCs.** A wrong `helm` change could request volume deletion. We mitigate via `PrunePropagationPolicy=foreground` and Velero backups.
- **Letting application teams write to platform values.** Use `AppProject` scoping and CODEOWNERS in the platform repo.
- **Dev clusters reading prod-tier credentials.** Separate AppProjects + clusters per env, even when the chart code is shared.


