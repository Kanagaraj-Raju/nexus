# Sonatype Nexus Repository — Enterprise Demo & Presentation Package

> Audience: Team Lead, Solution Architect, Senior Engineers
> Author: DevOps Engineer
> Goal: Demonstrate Nexus Repository as a first-class citizen of a modern GitOps + Kubernetes + DevSecOps platform.

---

## How to navigate this package

| Folder | Purpose |
|--------|---------|
| [docs/](docs/) | All written content — sections 1–14 of the brief |
| [gitops/](gitops/) | ArgoCD `Application` + `AppProject`, Helm values, raw K8s manifests |
| [ci-cd/](ci-cd/) | Jenkins, GitHub Actions and GitLab CI examples that publish/consume from Nexus |
| [demo/](demo/) | Step-by-step live demo script + helper shell scripts |
| [slides/](slides/) | Marp markdown deck (exports cleanly to PPTX/PDF) with speaker notes |

## Reading order recommended for the presenter

1. [docs/01-executive-summary.md](docs/01-executive-summary.md)
2. [docs/02-architecture.md](docs/02-architecture.md)
3. [docs/03-installation-strategy.md](docs/03-installation-strategy.md)
4. [docs/04-production-deployment.md](docs/04-production-deployment.md)
5. [docs/05-gitops.md](docs/05-gitops.md)
6. [docs/06-cicd-integration.md](docs/06-cicd-integration.md)
7. [docs/07-artifact-types.md](docs/07-artifact-types.md)
8. [docs/08-security-governance.md](docs/08-security-governance.md)
9. [docs/09-devsecops-usecases.md](docs/09-devsecops-usecases.md)
10. [docs/10-live-demo-script.md](docs/10-live-demo-script.md)
11. [slides/nexus-presentation.md](slides/nexus-presentation.md)
12. [docs/12-qa-preparation.md](docs/12-qa-preparation.md)
13. [docs/13-advanced-topics.md](docs/13-advanced-topics.md)
14. [docs/14-final-recommendation.md](docs/14-final-recommendation.md)

## TL;DR — Recommended demo architecture

```mermaid
flowchart LR
  subgraph Git["Git (source of truth)"]
    R1[infra-gitops repo<br/>helm values + ArgoCD apps]
    R2[app repo<br/>Dockerfile + Helm chart]
  end

  subgraph K8s["Kubernetes cluster (kind / minikube / k3d)"]
    A[ArgoCD]
    N[Nexus Repository<br/>StatefulSet + PVC]
    I[NGINX Ingress + cert-manager]
    CI[GitHub Actions runner]
  end

  R1 -- sync --> A
  A -- apply --> N
  A -- apply --> I
  R2 -- workflow --> CI
  CI -- mvn deploy / docker push / helm push --> N
  Dev[Developer / kubectl] -- pull --> N
```

Why this is the most impressive demo for the audience:

- **GitOps-native** — every change visible in Git, ArgoCD reconciles it (ticks the "modern delivery" box).
- **Production-shaped** — StatefulSet, PVC, Ingress, TLS, RBAC, backup CronJob — not a toy `docker run`.
- **Supply-chain story** — proxies central registries, hosts internal artifacts, becomes the single trusted source.
- **Multi-format** — same demo shows Maven, Docker, Helm, npm, PyPI in one platform.
- **Manageable** — runs on a laptop with `kind` + 8 GB RAM.

See [docs/14-final-recommendation.md](docs/14-final-recommendation.md) for the full justification and the fallback paths if the cluster misbehaves on demo day.

## Transparency on AI usage

This package was drafted with the help of an AI coding assistant (GitHub Copilot / Claude). The assistant:

- Generated the folder skeleton, Mermaid diagrams, and Markdown structure.
- Produced first-draft Helm values, ArgoCD `Application` manifests, and CI pipeline snippets, which were then reviewed against the official Sonatype documentation.
- Suggested the Q&A questions and answer points; the presenter validated the technical claims before the demo.

All commands, manifests, and version numbers must be verified against your environment before the live demo. Treat the AI output as a senior pair-programmer's first draft, not as authoritative truth.