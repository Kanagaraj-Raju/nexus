# 13. Advanced Topics

Material to deploy *only if the audience asks for it* or if you have time at the end. Each section is short, opinionated, and dense.

## 13.1 Nexus vs JFrog Artifactory

| Dimension | Nexus Repository (OSS / Pro) | JFrog Artifactory (OSS / Pro / Enterprise / Enterprise+) |
|---|---|---|
| First-class formats | Maven, Docker, npm, Helm, PyPI, NuGet, Yum, APT, Go, Conan, Raw, R, Conda, etc. | Same broad set, plus generic + custom layouts |
| OSS feature parity | High — proxy + hosted + group on all core formats | OSS is limited to fewer formats and no replication |
| HA model | Pro: active-active 2+ nodes, shared blob + Postgres | Enterprise: active-active, multi-site, replication out of the box |
| Multi-site replication | Pro (per-repo) | Enterprise+ (multi-site, multi-master) |
| Integrated SCA | Sonatype IQ (separate licence) | JFrog Xray (bundled at Enterprise) |
| Build metadata / BuildInfo | Lightweight | First-class BuildInfo objects with deep CI links |
| K8s deployment | Official Helm chart, single Java process | Official Helm chart, multi-pod (router + artifactory + xray) |
| Operational complexity | Lower — one JVM | Higher — multiple services per install |
| Ecosystem feel | "Boring Java app" | "Platform with its own ecosystem" |
| Pricing | Mid-five-figures for small Pro | Higher; tiered |

**One-line take:** Artifactory wins on out-of-the-box multi-site replication and the BuildInfo concept; Nexus wins on operational simplicity and a more feature-complete OSS edition. For most organisations either choice is defensible; the right answer is usually whichever you already operate.

## 13.2 Nexus vs Harbor

| Dimension | Nexus | Harbor |
|---|---|---|
| Format scope | All major formats | **OCI only** (containers, Helm-as-OCI, OCI artifacts) |
| Origin | Sonatype, 2008+ | CNCF graduated, originally VMware |
| Replication | Pro feature | First-class, free |
| Vulnerability scanning | Via IQ or external | Built-in Trivy / Clair |
| Image signing | Plugin / external | Built-in Notary (deprecated) and Cosign |
| When to pick | You need Maven, npm, PyPI, etc. *and* containers in one place | You only do containers and want a free CNCF stack |

**One-line take:** Harbor is the right answer if your entire build output is OCI; Nexus is the right answer if you also need Maven, npm, PyPI, raw, Helm classic. Many shops actually run both — Harbor for production container distribution, Nexus for everything else. We don't recommend that pattern for us because the operational overhead doubles for marginal gain.

## 13.3 Repository manager market positioning (2026)

```mermaid
quadrantChart
    title Repository manager landscape — 2026
    x-axis "Container-only" --> "Multi-format"
    y-axis "Free / OSS" --> "Commercial / Enterprise"
    quadrant-1 "Multi-format commercial"
    quadrant-2 "Multi-format OSS"
    quadrant-3 "Container-only OSS"
    quadrant-4 "Container-only commercial"
    "Nexus OSS": [0.85, 0.18]
    "Nexus Pro": [0.85, 0.7]
    "Artifactory OSS": [0.55, 0.25]
    "Artifactory Pro/EE": [0.9, 0.85]
    "Harbor": [0.15, 0.15]
    "Quay (Red Hat)": [0.2, 0.7]
    "GitHub Packages": [0.55, 0.55]
    "GitLab Package Registry": [0.55, 0.5]
    "Cloud-vendor registries (ECR/ACR/GAR)": [0.18, 0.6]
```

Trend lines worth mentioning:

- **Cloud-vendor registries** (ECR / ACR / GAR) keep eating the container-only commercial quadrant.
- **OCI for non-container artifacts** (Helm, WASM, ML models) is normalising — Nexus and Harbor both support it.
- **SBOM and provenance attestations** stored alongside artifacts is becoming table stakes.
- **Sigstore (cosign + Rekor)** is the de facto signing layer; all serious repo managers integrate with it.

## 13.4 Scalability deep dive

| Bottleneck | Symptom | Mitigation |
|---|---|---|
| JVM heap | GC pauses, slow UI | Raise `-Xmx` to ~50 % of pod memory; switch to G1GC; profile |
| Blob store IOPS | Slow Docker pushes | Move to S3 / Azure Blob; use a CSI with provisioned IOPS |
| Metadata DB | Slow searches, lock contention | Move to PostgreSQL HA; tune `max_connections`; add read replica |
| Network | Saturated Ingress | Split read and write hostnames; enable HTTP/2; CDN for proxy reads |
| Concurrent users | Login latency | Cache LDAP/SAML lookups; raise realm cache TTL |
| Repository count | UI lag, REST timeouts | Group repos by team; archive unused; tune `nexus.search.*` |
| Cleanup not running | Disk fills | Schedule + monitor cleanup task; alert on blob count growth |

## 13.5 Disaster recovery in detail

Layered, as on slide 8.

| Tier | Tool | Recovery primitive |
|---|---|---|
| L1 — application | Nexus `Admin - Export databases` task | Logical export of DB |
| L2 — volume | Velero scheduled backup | Namespace + PVC snapshot |
| L3 — storage | CSI volume snapshots | Crash-consistent block snapshot |
| L4 — database | Postgres WAL + base backups | PITR |
| L5 — blob store | S3 versioning + replication | Object-level recovery, cross-region |
| L6 — off-site | Bucket in different region, MFA-delete | Survives region loss + accidental delete |

**Restore drill checklist:**

1. Stand up a fresh cluster from the GitOps repo at the same commit SHA.
2. Restore PVC from latest Velero backup.
3. Restore Postgres to closest valid timestamp (PITR).
4. Point Nexus at the restored S3 bucket (object name unchanged).
5. Verify writability via REST `/service/rest/v1/status/writable`.
6. Verify a known artifact via `mvn dependency:get`.

Run this quarterly. Document the wall-clock time. That is the number you give to risk committees.

## 13.6 Enterprise best practices — opinionated checklist

- **Naming convention** for repositories: `<format>-<purpose>-<env>`, e.g. `maven-billing-snapshots`, `docker-payments-releases`.
- **Group repos before publishing the URL** — never let teams discover the hosted URL directly; always go through a group.
- **One blob store per logical lifecycle** — `releases` vs `snapshots` get separate blob stores so cleanup of one cannot affect the other.
- **Cleanup policies on every repo from day one** — retention is a policy decision, not a fire drill.
- **Block anonymous read** in production.
- **Enable token-based auth** for Docker and npm; disable basic for those formats.
- **Limit `nx-admin` to fewer than five named humans**, plus one break-glass account in a sealed envelope.
- **Mirror Sonatype's recommended JVM flags** — don't tune blind.
- **Patch quarterly minimum**, monthly preferred.
- **Synthetic monitor every 60 s** against `/service/rest/v1/status/writable`.
- **Alert on every audit log entry where role assignment changed** — pipe to SOC.
- **Run a chaos drill once a quarter** — kill the pod, kill the PVC, restore from backup, measure.

## 13.7 The conversation to have *next*

After Nexus is live, the natural next conversations are:

1. **Sonatype IQ Server** — for SCA gating with policy.
2. **Sigstore (cosign + policy-controller)** — for image signing and admission verification.
3. **Kyverno / OPA Gatekeeper** — to enforce "FROM only `docker-base/*`" and "image registry must be `docker.corp.example.com`".
4. **Trivy / Grype scheduled scans of Nexus** — catch dormant CVEs in cached artifacts.
5. **SBOM aggregation** — Dependency-Track or Anchore Enterprise to centralise the SBOMs Nexus already stores.

That's a 12–18 month roadmap, all of which builds *on* Nexus rather than around it.


