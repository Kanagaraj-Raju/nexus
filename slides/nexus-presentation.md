---
marp: true
theme: default
class: lead
paginate: true
backgroundColor: "#0b1220"
color: "#e6edf3"
header: 'Sonatype Nexus Repository — Enterprise GitOps Demo'
footer: 'Internal • DevOps Engineering'
style: |
  section { font-family: 'Segoe UI', sans-serif; }
  h1, h2, h3 { color: #58a6ff; }
  table { font-size: 0.7em; }
  code { background: #161b22; padding: 0 4px; border-radius: 3px; }
  pre  { background: #161b22; padding: 12px; border-radius: 6px; font-size: 0.65em; }
  .small { font-size: 0.75em; }
  .columns { display: grid; grid-template-columns: 1fr 1fr; gap: 1rem; }
---

<!-- _class: lead -->
<!-- _paginate: false -->

# Sonatype Nexus Repository
## The Binary Backbone of a Modern DevOps Platform

**Demo and architecture walkthrough**
Presented by: *DevOps Engineering*
Audience: Team Lead • Solution Architect • Senior Engineers

<!--
SPEAKER NOTES — Slide 1 (Title)
- Open with confidence, not apologies. Don't say "I hope this works".
- 30 seconds. Introduce yourself, your role, and the goal of the next 25 minutes.
- Frame: "I'll show what Nexus is, why it matters in a Kubernetes + GitOps world, and demo it live. Hold questions until the end unless something is unclear."
- The deck is in Git alongside the demo manifests — say that. It tells the audience you treat slides like code.
-->

---

# The problem we're here to solve

- Modern apps are **assembled**, not written — 150+ transitive deps per service.
- Public registries (`npm`, Docker Hub, Maven Central, PyPI) are **outside our control**.
- Outages, rate limits, deletions, and supply-chain attacks already cost us build time.
- We have no single place that says *"this binary is approved for production"*.

> **One sentence:** there is no system of record for the **binary** side of our software.

<!--
SPEAKER NOTES — Slide 2
- This is the "why we're here" slide. Sell the pain BEFORE the product.
- Quote a tangible memory: "Remember the npm registry outage in March that cost us half a day?" Make it real.
- The last line is the slide's punchline — say it slowly.
-->

---

# What Nexus Repository is

A single, governed, on-network store for every binary the organisation **uses** or **produces**.

<div class="columns">

**Caches**
- Maven Central, Docker Hub
- npm, PyPI, NuGet, Go, ...

**Hosts**
- Internal libraries
- Container images
- Helm charts, raw binaries

</div>

**Native protocols**: clients use `mvn`, `npm`, `docker pull`, `helm pull`, `pip` — no new CLI to learn.

<!--
SPEAKER NOTES — Slide 3
- Stress "native protocols". This is the friction-killer. No developer retraining.
- Mention that Sonatype offers OSS + Pro. We will use OSS for the demo and explain what Pro changes.
- Quick mention: Nexus has been the de-facto Maven repo since ~2008. Mature, well-understood.
-->

---

# Business value — five levers

| Lever | Conservative impact |
|---|---|
| CI build time (cache hits) | **20–40 % faster** pipelines |
| Engineer-hours recovered | **1–2 FTE / year** per 200 devs |
| Cloud egress reduction | Single-digit % of CI spend |
| MTTR on supply-chain incidents (Log4Shell-class) | **Days → hours** |
| Audit evidence (SOX, ISO 27001 A.8.28, EU CRA) | Pre-built audit logs |

> A repository manager pays for itself on developer-time savings inside the first year at ~150 engineers.

<!--
SPEAKER NOTES — Slide 4
- Numbers are conservative, defensible. Don't oversell.
- Mention EU CRA explicitly — it lands in 2027 and the audience will start hearing about it from compliance.
- "1-2 FTE recovered" is the easiest number to defend; tie it to specific tickets like "Docker Hub rate-limited us" or "npm publish failure took 4 hours to debug".
-->

---

# Why not just put binaries in Git?

| Concern | Git (LFS) | Nexus |
|---|---|---|
| Native client protocols (`mvn`, `npm`, `docker`, `helm`, `pip`) | ❌ | ✅ |
| Caching of public registries | ❌ | ✅ |
| TB-scale, dedup, S3-backed blob store | ❌ | ✅ |
| Retention / cleanup policies | Destructive `git filter-repo` | Scheduled tasks |
| Per-artifact RBAC + audit log | ❌ | ✅ |
| Pull statistics / who-pulled-what | ❌ | ✅ |

> **Git stores how the software was built. Nexus stores what was built.**

<!--
SPEAKER NOTES — Slide 5
- This question always comes up. Pre-empt it.
- The italic line is the slide's takeaway — pause after saying it.
- Don't trash Git LFS — it has its place for design assets, ML weights up to a few GB, etc. But it is not the right hammer for software binaries.
-->

---

# Repository types in one picture

```mermaid
flowchart LR
  subgraph G["maven-public (group)"]
    direction LR
    H1[maven-releases<br/>hosted]
    H2[maven-snapshots<br/>hosted]
    P1[maven-central<br/>proxy]
  end
  Dev[Developer / CI] -->|one URL| G
  P1 -. caches .-> EXT[(repo1.maven.org)]
```

- **Hosted** — what *we* produce. Releases (immutable), snapshots (mutable).
- **Proxy** — caches a remote (Maven Central, Docker Hub).
- **Group** — virtual aggregate behind *one URL*.

<!--
SPEAKER NOTES — Slide 6
- The SVG is generated from the Mermaid in docs/02-architecture.md. If the file is missing, just describe it.
- The group pattern is the single most important operational concept. Tell the story:
  "Developers point Maven at one URL. They get our internal libraries AND Maven Central. Tomorrow we add Spring milestones — they don't change a setting."
- Show the same pattern applies to npm, Docker, Helm.
-->

---

# Logical architecture

```mermaid
flowchart LR
  Clients["Developers / CI / kubelets"] --> NX["Nexus<br/>(single JVM)"]
  NX --> FMT["Format plugins<br/>maven, npm, docker,<br/>helm, pypi, raw..."]
  NX --> SEC["Realms + RBAC"]
  NX --> BS1["File blob store"]
  NX --> BS2["S3 / Azure Blob<br/>blob store"]
  NX --> DB[("PostgreSQL /<br/>embedded H2")]
  SEC --> IdP["LDAP / SAML"]
```

- One JVM. Everything else is optional but recommended for production.
- That is what makes the demo fit on a laptop and production fit on the same chart.

<!--
SPEAKER NOTES — Slide 7
- "Boring architecture" is the right tone. Nothing exotic.
- Single JVM = same operational playbook as any other Java service.
- Database: H2 for demo, PostgreSQL for prod (required by Nexus 3.71+ for new prod deployments).
- Blob store: file for demo, S3/Azure for prod.
-->

---

# Production-grade architecture

```mermaid
flowchart TB
  EXT[Developers + CI + clusters] --> ING[NGINX Ingress + cert-manager]
  ING --> NX[Nexus StatefulSet]
  NX --> PG[(PostgreSQL HA)]
  NX --> S3[(S3 / Azure Blob)]
  NX -. auth .-> AD[LDAP / SAML]
  NX -. scan .-> IQ[Sonatype IQ]
  VEL[Velero schedule] -. snapshot .-> NX & PG
  VEL --> DR[(Off-site bucket<br/>versioned, MFA-delete)]
```

**The OSS edition is single-writer. True active-active HA = Pro licence.**

<!--
SPEAKER NOTES — Slide 8
- This is the architect's slide. Spend more time here.
- Volunteer the OSS-vs-Pro caveat. Don't let them surface it as a gotcha.
- Talk through RPO/RTO: 24h with snapshots, 1h with WAL + S3 replication.
- "We test restores quarterly" is the line that wins points.
-->

---

# Installation strategy — five options ranked

| # | Approach | Demo wow-factor |
|---|---|---|
| 1 | Native install on Ubuntu VM | Low |
| 2 | Docker / Compose | Low |
| 3 | Plain K8s manifests | Medium |
| 4 | Helm chart | Medium-high |
| 5 | **Helm via ArgoCD (GitOps)** | **Highest** |

We chose **#5** because it shows operational maturity — the same way we deploy every other platform service.

<!--
SPEAKER NOTES — Slide 9
- Briefly justify ranking. Anyone can `docker run` — that's not the conversation a senior wants.
- The point of #5: same operational model as the rest of the platform spine. Audit, rollback, drift detection — for free.
- Mention fallback strategy: Plan A (this), Plan B (helm), Plan C (docker), Plan D (recorded video).
-->

---

# GitOps deployment flow

```mermaid
sequenceDiagram
    participant Dev as Engineer
    participant Git as infra-gitops repo
    participant ArgoCD
    participant K8s as Kubernetes
    Dev->>Git: PR — change Helm values
    Git->>Git: PR review, lint, kubeconform, OPA
    Git-->>ArgoCD: webhook
    ArgoCD->>K8s: helm template + apply
    K8s-->>ArgoCD: Healthy
    ArgoCD-->>Dev: Synced
```

- No human runs `kubectl apply` in the production path.
- Rollback = `git revert`. Audit = `git log`. Drift = ArgoCD self-heal.

<!--
SPEAKER NOTES — Slide 10
- This is the slide where you sell GitOps as a discipline, not just a tool.
- Promise that the live demo will show drift + self-heal — set expectation.
-->

---

# Repository layout — separation of concerns

```text
infra-gitops/          ← Platform team
  argocd/apps/nexus.yaml
  helm/nexus/          ← umbrella chart
    Chart.yaml
    values.yaml
    values-prod.yaml
    templates/
      ingress.yaml
      nexus-config-job.yaml
      backup-cronjob.yaml

app-team-repo/         ← Application teams
  src/, Dockerfile, helm/myapp/
  .github/workflows/ci.yaml
```

- Platform owns Nexus. Apps **consume** it.
- They meet at a contract: repo URLs + SSO-issued credentials + RBAC roles.

<!--
SPEAKER NOTES — Slide 11
- This is the multi-tenancy story. ArgoCD AppProject scopes which repos / clusters / namespaces each team may touch.
- Mention CODEOWNERS for the platform repo, and that app teams cannot bypass via PR to the platform repo.
-->

---

# CI/CD integration — engine-agnostic

<div class="columns">

**GitHub Actions** — `docker/login-action@v3`, `actions/setup-java`, `helm push`

**Jenkins** — `withCredentials([usernamePassword(...)])`, declarative pipeline

**GitLab CI** — masked variables, `docker:dind`, equivalent stages

</div>

Every engine talks to Nexus through its **native protocol**.
Same pipeline shape: **resolve → build → SBOM → publish → promote**.

<!--
SPEAKER NOTES — Slide 12
- We have full pipeline files in ci-cd/ — point at them.
- Promotion is REST API calls between repos, NOT rebuilds. The tested bytes are the deployed bytes.
- Service accounts, not personal tokens. Rotate quarterly.
-->

---

# Artifact types — one platform, many formats

| Format | Hosted | Proxy | Group |
|---|---|---|---|
| Maven | ✅ | ✅ | ✅ |
| Docker | ✅ | ✅ | ✅ |
| Helm | ✅ | ✅ | — |
| npm | ✅ | ✅ | ✅ |
| PyPI | ✅ | ✅ | ✅ |
| NuGet / Go / Conan / Yum / APT | ✅ | ✅ | ✅ (most) |
| Raw / generic | ✅ | — | — |

> **One platform replaces five or six format-specific tools.**

<!--
SPEAKER NOTES — Slide 13
- The audience knows their language. Make eye contact with the Java person when you say Maven, the Python person when you say PyPI.
- Raw repo deserves a beat: ML models, signed firmware, internal CLI binaries, ISOs.
-->

---

# Security & governance

- **Auth chain**: SAML → LDAP → DockerToken → npmBearerToken → Local (break-glass)
- **RBAC**: roles → privileges, scoped by **content selectors** (CEL-like path filters)
- **Immutability**: hosted repos set `writePolicy: ALLOW_ONCE`
- **Audit log**: JSON, ships to Loki / ELK / SIEM
- **Supply chain**: Sonatype IQ quarantines bad components before they reach builds
- **Signatures**: cosign on images and charts; verified at admission by Kyverno

<!--
SPEAKER NOTES — Slide 14
- This is dense but the audience will appreciate brevity. Read it, don't expand.
- Mention "we disable anonymous read in prod" proactively.
- Content selectors are the unsung hero — show one in the demo.
-->

---

# DevSecOps use cases

```mermaid
flowchart LR
  D[(snapshots)] -->|smoke OK| S[(staging)]
  S -->|UAT sign-off| P[(releases)]
  P -. immutable .-> ARGO[ArgoCD]
  BASE[(golden base images)] -->|FROM enforced| APPS[App images]
  PUB[Internet] --> SYNC[Sync host] --> ENC[Air-gapped Nexus]
```

- **Promotion** — bytes flow, never rebuild.
- **Golden images** — central, scanned, inherited.
- **Air-gap** — Nexus is the airlock; tested workflow.
- **SBOM/SLSA/EU CRA** — Nexus stores provenance next to the artifact.

<!--
SPEAKER NOTES — Slide 15
- Pick the use case most relevant to your audience. Don't try to cover all four equally.
- If you don't know which one matters most — ask, then linger there.
-->

---

# Live demo — what you're about to see

1. ArgoCD shows **nexus** Application: Synced + Healthy
2. Nexus UI tour: repos, realms, tasks
3. `docker pull` through proxy → cache hit on second pull
4. `docker push` internal image, see it in `docker-hosted`
5. `helm push` chart, `helm install` from Nexus
6. Pod runs — image came from Nexus, no internet involved
7. Create a role + content selector, show audit log
8. **Edit Git → ArgoCD self-heal → `git revert` rollback**

<!--
SPEAKER NOTES — Slide 16
- Last slide before switching to the terminal.
- Don't promise more than you can deliver — if you're short on time, drop step 7.
- If anything breaks, narrate calmly. The audience respects composure more than perfection.
- Switch screens NOW.
-->

---

# What changes for production

| Layer | Demo | Production |
|---|---|---|
| Metadata DB | Embedded H2 | **PostgreSQL HA** |
| Blob store | File on PVC | **S3 / Azure Blob** |
| Auth | Local admin | **SAML + LDAP + service accts** |
| Secrets | K8s Secret | **External Secrets / Vault** |
| TLS | Self-signed | **cert-manager + real DNS** |
| Backup | Manual | **Velero + Nexus export + cross-region replication** |
| HA | Single pod | **Pro licence + 2-3 nodes** |
| Observability | logs only | **Prometheus + Loki + alerts** |

<!--
SPEAKER NOTES — Slide 17
- Don't read every row. Hit four: DB, blob store, auth, backup.
- Explicitly say "the Helm chart is the same — only the values change". That's the GitOps payoff.
-->

---

# Key takeaways

1. Nexus is the **system of record for binaries** — and we don't have one today.
2. **GitOps + Helm + ArgoCD** is how we deploy it, same as the rest of the platform.
3. **Promotion of bytes, not rebuilds** — defensible release management.
4. **Supply-chain ready** — SBOM, signatures, quarantine, audit out of the box.
5. **One platform, every format** — Maven, Docker, Helm, npm, PyPI, raw.
6. Pays for itself on **developer time saved** in year one.

## Questions?

<!--
SPEAKER NOTES — Slide 18 (Wrap)
- Land the six takeaways slowly. The first one is the most important — it reframes the conversation from "tool" to "platform discipline".
- Then OPEN the floor: "What did I not address?" — actively invite challenges.
- Have your Q&A doc open on a second monitor.
-->