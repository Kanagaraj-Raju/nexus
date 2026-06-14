# 14. Final Recommendation

## 14.1 Recommended demo architecture (verbatim, for the brief's section 14)

**Demonstrate Sonatype Nexus Repository on a single-node `kind` Kubernetes cluster, deployed via ArgoCD as an umbrella Helm chart that wraps the official `sonatype/nexus-repository-manager` chart. Expose Nexus through NGINX Ingress over self-signed TLS, with a PostgreSQL-free, file-blob-store profile that is identical in shape to the production deployment but scaled down to fit a laptop.**

### Why this exact shape

- **Most impressive to senior technical audience.** GitOps + Helm + Kubernetes is the same operational discipline they expect for every other platform service. Nexus shown as just another well-behaved tenant of the platform — that lands.
- **Most credible.** No "demo magic" — the same `Chart.yaml`, `values.yaml`, and `Application` manifest you would commit to your real `infra-gitops` repo. The production profile differs only in `values-prod.yaml`.
- **Most manageable.** Runs on 8 GB RAM. Boots in under 10 minutes from scratch. Tears down with one `kind delete cluster`.
- **Tells the supply-chain story end to end.** Proxy + hosted + group, Docker + Helm + Maven, RBAC + audit, all in one pass.
- **Has explicit Plan B, C, D.** If the cluster misbehaves you fall back to `helm install`, then `docker run`, then a recorded video — without losing the narrative.

### The architecture in one diagram

```mermaid
flowchart TB
    subgraph LOCAL[Laptop]
        subgraph KIND[kind Kubernetes cluster]
            subgraph NSARGO[ns argocd]
                A[ArgoCD<br/>server + repo + app controllers]
            end
            subgraph NSINGRESS[ns ingress-nginx]
                I[NGINX Ingress<br/>+ self-signed TLS]
            end
            subgraph NSNEXUS[ns nexus]
                N[Nexus StatefulSet<br/>3.71 OSS<br/>1 replica]
                P[(PVC 20 Gi<br/>file blob store)]
                J[Post-sync Job<br/>seeds repos via REST]
                B[Backup CronJob<br/>triggers DB export]
            end
        end
        BR[Browser]
        TR[Terminal<br/>docker / helm / mvn]
    end
    BR -->|nexus.demo.local| I
    BR -->|argocd via port-forward| A
    TR -->|docker push/pull| I
    TR -->|helm push/install| I
    A -. reconciles .-> N
    A -. reconciles .-> I
    N --> P
    J -. one-shot .-> N
    B -. nightly .-> N
```

## 14.2 What is in the box (this package)

| Asset | File |
|---|---|
| Master overview | [../README.md](../README.md) |
| Architecture deep dive | [02-architecture.md](02-architecture.md) |
| Production blueprint | [04-production-deployment.md](04-production-deployment.md) |
| ArgoCD AppProject + Application manifests | [../gitops/argocd/](../gitops/argocd/) |
| Umbrella Helm chart | [../gitops/helm/nexus/](../gitops/helm/nexus/) |
| Demo & prod values | [values.yaml](../gitops/helm/nexus/values.yaml), [values-prod.yaml](../gitops/helm/nexus/values-prod.yaml) |
| Raw K8s manifests (for the "no Helm" question) | [../gitops/manifests/](../gitops/manifests/) |
| CI/CD samples (Actions / Jenkins / GitLab / Maven / npm) | [../ci-cd/](../ci-cd/) |
| Demo helper scripts | [../demo/](../demo/) |
| 18-slide Marp deck with speaker notes | [../slides/nexus-presentation.md](../slides/nexus-presentation.md) |
| Live demo script (25 min) | [10-live-demo-script.md](10-live-demo-script.md) |
| Q&A preparation | [12-qa-preparation.md](12-qa-preparation.md) |
| Advanced topics | [13-advanced-topics.md](13-advanced-topics.md) |

## 14.3 The 60-second pitch (for the very start of the presentation)

> "Today we use the internet as our default artifact source. That's a single point of failure and a single point of un-governed risk. I'm going to show how Nexus Repository, deployed via ArgoCD on Kubernetes, turns that into something we own — a single, governed, observable store for every binary we use or produce, with the same operational model as the rest of our platform. The demo runs on my laptop today; the same chart, with three values overrides, runs unchanged in production."

## 14.4 What success looks like after this presentation

- The Team Lead leaves with a defensible **rollout plan** they can pitch upward.
- The Solution Architect leaves with a **production architecture** they cannot poke obvious holes in.
- The Senior Engineers leave with **runnable code** they could clone tomorrow.
- You leave with the assignment to **own this initiative**.

## 14.5 Continuous improvement — what to refine before the next engagement

A customer-engagement mindset (which the original brief emphasised):

- **Pre-engagement checklist** — verify the customer's K8s flavour, Ingress controller, secret manager, IdP, and existing CI tooling before designing the demo. The demo cluster should mirror their stack.
- **Customer readiness questions** before starting:
  - Which artifact formats are in scope on day one?
  - What is the IdP, and do we have an SP entry already provisioned?
  - What is the backup / DR target (RPO/RTO)?
  - Is there an existing repository manager being migrated from?
  - Is the target environment air-gapped?
- **Risk and validation:**
  - "What could go wrong" list rehearsed: failed sync, PVC failure, IdP misconfig, TLS chain trust issues.
  - Success criteria written before the demo: artifact published *and* consumed, audit log entry visible, RBAC enforced, drift self-healed.
- **Continuous improvement loop:**
  - Capture every question asked during the demo — those are the gaps in v2 of this package.
  - Refresh the chart and image versions every quarter.
  - Re-run the smoke test on a clean cluster monthly and date-stamp the result in this repo.
  - Keep an "AI usage transparency" line in the README so reviewers always know which artefacts were assistant-drafted.

## 14.6 Closing line

> *"A good demo proves the tool works. A great demo proves the team works."*


