# 1. Executive Summary

## 1.1 The problem Nexus solves

Modern software is **assembled, not written**. A typical microservice depends on:

- ~150 transitive open-source libraries (Maven, npm, PyPI, Go modules)
- 5–10 base container images
- Internal shared libraries from sister teams
- Helm charts and Terraform modules

If every build pulls those directly from public internet:

| Pain | Real-world impact |
|------|-------------------|
| **Public registry outage** (npm, Docker Hub rate limits, PyPI) | Builds fail enterprise-wide for hours |
| **No reproducibility** | A library version disappears (`left-pad`, `colors.js`, `npm unpublish`) and old builds break |
| **No provenance** | You cannot prove which artifact reached production |
| **No supply-chain control** | A typo-squatted or compromised package enters the build with no gate |
| **No internal sharing** | Teams email JARs/ZIPs or commit binaries to Git |
| **Slow builds** | Every CI runner re-downloads the internet |

**Nexus Repository Manager** is the single, governed, on-network store for every binary your organisation builds, consumes, or distributes. It is the **system of record for the binary side of your software**, the way Git is the system of record for source code.

## 1.2 Why enterprises use artifact repositories

Five enterprise drivers, in order of how often they show up in customer conversations:

1. **Build reliability and speed** — proxy/cache public repos so internet outages and rate limits stop breaking the pipeline.
2. **Software supply-chain security** — one chokepoint where you can scan, sign, quarantine, and audit every binary entering the SDLC.
3. **Internal artifact distribution** — teams publish reusable libraries, base images, and Helm charts to a known address.
4. **Release governance and traceability** — promotion between Dev → QA → Prod repositories provides immutable, auditable handoffs.
5. **Air-gapped and regulated environments** — Nexus is often the *only* path to public artifacts for banks, defence, telco, healthcare.

## 1.3 Business value and ROI

| Lever | Conservative measurable impact |
|-------|--------------------------------|
| CI build time reduction (cache hits vs internet pulls) | 20–40 % faster pipelines |
| Engineer hours recovered (no more "Docker Hub is down" tickets) | 1–2 FTE / year per 200 developers |
| Reduced egress / bandwidth costs in cloud | Single-digit % of CI cloud spend |
| Faster MTTR on supply-chain incidents (Log4Shell-class) | From days to hours — single inventory to query |
| Audit & compliance evidence (SOX, ISO 27001, SOC 2, NIS2, EU CRA) | Pre-built audit logs, no spreadsheet |
| Avoided re-architecture cost when going air-gapped | A repository manager is mandatory anyway — cheaper to introduce early |

## 1.4 Storing artifacts in Git vs in Nexus

A question that *will* come up. Have a crisp answer.

| Concern | Git (LFS or plain) | Nexus Repository |
|---------|--------------------|--------------------|
| Designed for binaries | No — Git is a content-addressed *source* store | Yes — built for large mutable/immutable binary blobs |
| Deduplication of layers (Docker) | None | Native |
| Native client protocols (`mvn`, `npm`, `docker pull`, `helm pull`, `pip`) | None — needs custom tooling | Native, drop-in |
| Repository size at scale | Degrades after a few GB; clones become painful | TB-scale blob stores, S3-backed |
| Caching of public registries | Not possible | Core feature (proxy repos) |
| Retention / cleanup policies | Manual `git filter-repo` (destructive) | Built-in scheduled tasks |
| RBAC per artifact type / repo | Per-Git-repo only | Fine-grained per repository, path, action |
| Vulnerability scanning integration | Bolt-on | Native via Nexus IQ / IQ for SCM, or hooks |
| Audit log of *who pulled what* | None | Yes |

**One-liner for the slide deck:** *"Git stores how the software was built; Nexus stores what was built. Mixing the two breaks both."*

## 1.5 Where Nexus sits in the SDLC

```mermaid
flowchart LR
    Dev[Developer IDE] -->|git push| SCM[(Git: GitHub/GitLab)]
    SCM --> CI[CI: Jenkins / Actions / GitLab]
    CI -->|pull deps| NX[(Nexus Proxy<br/>Maven Central, Docker Hub,<br/>npm, PyPI)]
    CI -->|publish build output| NXH[(Nexus Hosted<br/>maven-releases, docker-internal,<br/>helm-internal)]
    NXH -->|promote| NXP[(Nexus Hosted<br/>release / prod)]
    NXP -->|pull| CD[ArgoCD / Flux / Spinnaker]
    CD --> K8s[Kubernetes clusters]
    NX -. scan .-> IQ[Nexus IQ / Scanner]
    IQ -. policy .-> CI
```

Speaker line: *"Nexus is the airlock between the public internet and our build farm, and the airlock between our build farm and our production clusters."*

## 1.6 Key takeaways for executives

- One platform replaces four problems: caching, hosting, governance, and distribution.
- Pays for itself on developer-time savings alone within a year at ~150 engineers.
- Foundational requirement, not optional, for any organisation pursuing **SBOM**, **SLSA**, **ISO 27001 Annex A.8.28**, **EU Cyber Resilience Act**, or air-gapped delivery.
- Compatible with everything your teams already use — no developer retraining cost.