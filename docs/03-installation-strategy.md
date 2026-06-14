# 3. Installation Strategy

## 3.1 The five candidate paths

| # | Approach | Effort | Realism | Demo wow-factor | Best for |
|---|----------|--------|---------|------------------|----------|
| 1 | Native install on Ubuntu VM | Low | Medium | Low | A solo developer trial |
| 2 | Docker / Docker Compose | Very low | Medium | Low | Local dev, smoke test |
| 3 | Plain Kubernetes manifests | Medium | High | Medium | Teaching K8s primitives |
| 4 | Helm chart | Low | High | Medium-high | Most production teams |
| 5 | **Helm chart delivered via ArgoCD (GitOps)** | Medium | Highest | **Highest** | This presentation |

## 3.2 Detail on each path

### Option 1 — Ubuntu VM, native install

```bash
# illustrative only — do not run as part of the demo
sudo apt-get update && sudo apt-get install -y openjdk-17-jre-headless
sudo useradd -r -s /bin/false nexus
sudo mkdir -p /opt && cd /opt
curl -fsSL https://download.sonatype.com/nexus/3/latest-unix.tar.gz | sudo tar xz
sudo mv nexus-3.* nexus
sudo chown -R nexus: /opt/nexus /opt/sonatype-work
sudo tee /etc/systemd/system/nexus.service <<'EOF'
[Unit]
Description=nexus
After=network.target
[Service]
Type=forking
ExecStart=/opt/nexus/bin/nexus start
ExecStop=/opt/nexus/bin/nexus stop
User=nexus
Restart=on-abort
[Install]
WantedBy=multi-user.target
EOF
sudo systemctl enable --now nexus
```

Pros: closest to what a small ops team might actually run; no abstraction.
Cons: pet, not cattle. No GitOps story. Manual upgrades. Not interesting to a Solution Architect in 2026.

### Option 2 — Docker / Docker Compose

```yaml
# docker-compose.yml — illustrative
services:
  nexus:
    image: sonatype/nexus3:3.71.0
    ports: ["8081:8081", "8082:8082"]
    volumes: ["nexus-data:/nexus-data"]
    environment:
      INSTALL4J_ADD_VM_PARAMS: "-Xms2g -Xmx2g -XX:MaxDirectMemorySize=3g"
volumes:
  nexus-data: {}
```

Pros: 60-second start. Great for a developer laptop.
Cons: still a pet. No HA. Backup story is "tar the volume". Hard to demonstrate operational maturity.

### Option 3 — Plain Kubernetes manifests

Every primitive (StatefulSet, Service, PVC, Ingress, Secret) hand-written. Educational, but verbose. Useful if your audience wants to see the *raw* K8s objects — we include them in [gitops/manifests/](../gitops/manifests/) for that purpose.

### Option 4 — Helm chart

Use the official Sonatype Helm chart `sonatype/nexus-repository-manager`. One `values.yaml`, one `helm install`, you have a working Nexus on K8s with PVC, Service, Ingress and resources properly templated. This is the **realistic production baseline**.

### Option 5 — Helm via ArgoCD (recommended)

Same Helm chart, but the desired state lives in Git, ArgoCD reconciles it. You get:

- Audit (every change is a Git commit with author + reviewer)
- Rollback (`git revert`)
- Drift detection (someone hand-edits the StatefulSet — ArgoCD shows it red)
- Self-service for app teams (PR a values change, get review, merge → live)

This is the path the rest of this package builds out.

## 3.3 Which option will impress your audience the most — and why

For an audience of a Team Lead, Solution Architect, and Senior Engineers, the ranking is unambiguous:

```mermaid
quadrantChart
    title Demo paths — impact on senior technical audience
    x-axis "Low effort" --> "High effort"
    y-axis "Low impression" --> "High impression"
    quadrant-1 "High value, plan time"
    quadrant-2 "Best ROI"
    quadrant-3 "Avoid"
    quadrant-4 "Easy but unimpressive"
    "Native VM": [0.2, 0.15]
    "Docker": [0.1, 0.2]
    "K8s manifests": [0.55, 0.5]
    "Helm only": [0.4, 0.6]
    "Helm + ArgoCD (GitOps)": [0.65, 0.92]
```

**Why ArgoCD wins the room:**

1. **It tells the strategic story your seniors care about.** Nexus is shown not as a tool but as a *platform component* delivered the same way every other service is delivered — via the platform's GitOps spine. That is the conversation a Solution Architect wants to have.
2. **It demonstrates operational maturity.** Anyone can `docker run`. Showing you know how to *operate* the thing — drift, rollback, multi-env promotion — is what differentiates senior from junior.
3. **It gives you free demo material.** Mid-demo, edit the Git repo, change `replicaCount` or a Nexus repository definition, watch ArgoCD apply it. That's a 30-second moment that lands.
4. **It's still simple under the hood.** The whole stack runs on a `kind` cluster on a laptop with 8 GB RAM.

## 3.4 Demo-day fallback strategy

Production-shaped does not mean fragile. Layer your fallbacks so you are never stuck:

```mermaid
flowchart LR
    A[Plan A: ArgoCD on kind cluster] -->|fails| B[Plan B: helm install directly]
    B -->|fails| C[Plan C: docker run sonatype/nexus3]
    C -->|fails| D[Plan D: pre-recorded screencast + slides]
```

- **Plan A** is what you present. Have it deployed, healthy, and warmed up *the night before*.
- **Plan B**: a single `helm upgrade --install nexus sonatype/nexus-repository-manager -f values.yaml` command in a script. Same UI, no ArgoCD.
- **Plan C**: `docker compose up` script. Loses the K8s narrative but Nexus itself works.
- **Plan D**: a 5-minute screen recording of the working demo, stored locally (not on the network). Architects respect a presenter who does not panic when the demo gods are unkind.

## 3.5 Versions used in this package

| Component | Version (pin in values, do not float) |
|-----------|----------------------------------------|
| Nexus Repository | 3.71.0 (or latest 3.x at time of demo) |
| Helm chart | `sonatype/nexus-repository-manager` 67.x |
| Kubernetes (kind) | 1.30+ |
| ArgoCD | 2.11+ |
| NGINX Ingress | 1.10+ |
| cert-manager | 1.15+ |

Verify versions the morning of the demo. *Pinned* versions are an architecture decision; "latest" is not.


