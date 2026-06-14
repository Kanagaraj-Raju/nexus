# 12. Q&A Preparation

Likely questions grouped by the asker's perspective. Each answer is what you say *first* — the 30-second version. Follow-ups can be deeper if asked.

## 12.1 From the Team Lead

> **"Why now? What's wrong with what we do today?"**
Today every team handles dependencies their own way: some pull straight from public registries, some have a half-configured Nexus in a corner, some commit JARs to Git. Result: outages break us, audits embarrass us, and the same vulnerability is patched five times. One governed Nexus, deployed via GitOps, gives us a single answer to all of those.

> **"What's the effort for the team to adopt this?"**
On the developer side, near-zero — they change a registry URL in one config file. On the platform side, the operational cost is similar to running any other Java service on Kubernetes. The biggest investment is *policy* — naming conventions, retention rules, RBAC mapping — and that's a one-week exercise, not engineering work.

> **"What does the rollout plan look like?"**
Three waves. Wave 1: stand up Nexus, proxy public registries, point CI at it (no behaviour change for developers). Wave 2: start publishing internal artifacts to hosted repos. Wave 3: turn off direct internet access from CI — Nexus becomes the only path. Each wave is two to four weeks and is independently valuable.

> **"What happens when Nexus is down?"**
If Nexus is down, builds fail for the duration. That is why HA is non-negotiable for the production deployment and why we run it with PostgreSQL HA, S3 blob storage, and PDBs. We also keep ephemeral CI cache (Maven, Gradle build cache) on the runners so short outages don't immediately propagate.

> **"How does this fit with our existing CI tooling?"**
Drop-in. Jenkins, GitHub Actions, GitLab CI — all use native package-manager clients. There is no Nexus-specific plugin you must install. The work is configuration, not migration.

> **"Do we need the Pro licence?"**
Not on day one. OSS gives us everything in the demo. Pro is worth it when (a) we need active-active HA, (b) we want staging repositories with their built-in promotion workflow, (c) we need the integration with Sonatype IQ at scale, or (d) we need 24×7 vendor support. For a phased rollout, we start on OSS and revisit at the end of year one with real usage data.

## 12.2 From the Solution Architect

> **"Why Nexus over JFrog Artifactory or Harbor?"**
Short answer: any of them solve the immediate problem. Nexus is the strongest fit for us because (1) it's the most format-broad single product, (2) the OSS edition is fully featured for our day-1 needs, (3) Sonatype's tight integration with IQ Server gives us a credible upgrade path for SCA, (4) the operational shape is "boring Java app on Kubernetes" — no exotic CRDs or custom operators required. Artifactory is the strongest competitor; I've put a comparison on the next slide. Harbor is great as a container-only registry but doesn't cover Maven/npm/Helm/PyPI in one place.

> **"How does this scale to 1,000+ developers?"**
The 2026 reference architecture for that scale uses Nexus Repository Pro with 2–3 active-active nodes behind an L7 load balancer, PostgreSQL in HA, and S3-class object storage for blobs. Per-node sizing is 8 vCPU / 32 GB RAM. The scaling axes are concurrent requests and blob throughput — both addressed by horizontal load balancing on Pro and by S3's elastic backend. The OSS edition tops out around 200–250 active developers comfortably; beyond that you want Pro.

> **"What about multi-region or multi-cloud?"**
Two patterns. First, one Nexus per region with content replication (Pro feature for hosted repos; for proxy repos the cache rebuilds itself on first request). Second, single Nexus with read-replicas at the edge via a CDN in front of the Docker connector and the Maven group URL. We'd start with pattern 1 because it survives a region outage without DNS gymnastics.

> **"Disaster recovery — RPO and RTO?"**
With nightly Nexus export + Velero PVC snapshots + S3 versioning, RPO is 24 hours and RTO is around 4 hours for a full region rebuild. With WAL archiving on PostgreSQL and S3 cross-region replication, we can hit RPO ≈ 1 hour, RTO ≈ 1 hour. The architectural decision is "how much DR cost do we want to spend before we're paying more than the outage". Numbers I've seen in similar shops: 24/4 is right for non-Tier-1 services, 1/1 for Tier-1.

> **"How do you handle secrets in GitOps without leaking them?"**
Never plain Secret YAMLs in Git. Three production-acceptable patterns: External Secrets Operator pulling from Vault / AWS Secrets Manager / Azure Key Vault; SealedSecrets where the cluster's controller is the only entity that can decrypt; or SOPS-encrypted files with KMS-issued keys. We'd use External Secrets here because it integrates cleanly with the IdP we already use and rotates secrets without re-committing files.

> **"What's the upgrade story?"**
The Helm chart pin is the upgrade lever. We bump the chart version in `values.yaml`, raise a PR, review the changelog, merge, and ArgoCD rolls the StatefulSet. The new image starts, runs DB migrations, and we observe. Roll back = `git revert`. The hard rule: never upgrade Nexus and Postgres in the same change.

> **"How do you prevent the platform team from being a bottleneck?"**
Two levers. First, content selectors + role assignment driven by IdP group membership — adding a team is an AD group + a PR to a YAML mapping, not a manual click in Nexus UI. Second, expose a small self-service API: app teams open a PR in the platform repo against a `teams/<name>.yaml` file declaring their format needs; the PR is reviewed, merged, and ArgoCD provisions the role + selector via a controller. We don't have to build that on day one — manual is fine at low team counts.

## 12.3 From a Senior Engineer

> **"Why a StatefulSet and not a Deployment?"**
Two reasons. First, the OSS edition is single-writer to the blob store — a StatefulSet's `ReadWriteOnce` PVC enforces that. Second, the pod has stable identity and an ordered restart guarantee, which is what we want for a stateful service. A Deployment with `replicas=1` would *seem* to work but would silently allow two pods during rolling updates, which corrupts the blob store.

> **"What's the actual disk pattern under `/nexus-data`?"**
Three subdirectories matter: `db/` for the embedded H2 (replaced by PostgreSQL in prod), `blobs/<store>/` for the artifact bytes, and `log/` for nexus/request/audit logs. Backups must capture all three consistently — that's why we trigger the in-product export task before snapshotting.

> **"Will `helm install` survive a corrupted PVC?"**
No, and that's deliberate. A corrupted PVC means we restore from snapshot — which is exactly the DR scenario the architecture is designed for. The chart re-installs idempotently; it does not destructively migrate data.

> **"How do you handle Docker connector ports cleanly with Ingress?"**
Two patterns. Pattern A: separate hostnames, `nexus.example.com` → 8081, `docker.example.com` → 8082 — what we're showing. Pattern B: single hostname with path-based routing, which works but breaks Docker's URL contract. Always pick A in production.

> **"What about proxy cache staleness for fast-moving packages?"**
Each proxy has two TTLs: `contentMaxAge` (how long to trust cached artifacts) and `metadataMaxAge` (how long to trust the index). For Docker Hub the defaults of 1440 minutes are too long for `latest` tags — we override to 60 for metadata. For Maven Central it doesn't matter because release coordinates are immutable; only the index TTL matters.

> **"Why curl-based seed Job instead of a config-as-code controller?"**
Because the REST API is stable, the Job is 50 lines, and we don't introduce a new operator into the cluster. There are community-maintained Nexus operators; they add value at scale but cost is owning yet another controller. We can swap in an operator later without changing the Helm chart shape.

> **"What happens if ArgoCD itself is broken?"**
ArgoCD running it is a deployment convenience, not a runtime dependency. Once Nexus is on the cluster, it runs without ArgoCD. We could `kubectl apply` the StatefulSet directly and it would keep working. That's the GitOps payoff — ArgoCD is the *deliverer*, not the *runtime*.

> **"Sonatype telemetry — is the demo phoning home?"**
We disable user-prefs telemetry via `nexus.scripts.allowCreation=false` and avoid enabling the "improve product" tick at first login. For production on a closed network we explicitly block outbound to `sonatype.com` at the egress controller.

> **"PostgreSQL on the same cluster as Nexus?"**
For demos yes. For production no — use a managed PostgreSQL (RDS, Cloud SQL, Azure Database for PostgreSQL). That keeps the database lifecycle separate from the workload cluster, and we get HA + PITR + backups from the cloud provider. If we must self-host, use an operator like CloudNativePG.

## 12.4 Tricky questions you might get

> **"Have you done a load test?"**
For the demo, no — it's a 1-pod kind cluster. For production sizing we'd run a 24-hour synthetic load using `nexus-stress` or a JMeter scenario that mixes Maven resolves, Docker pulls, and Helm pulls in the ratio our CI fleet uses. Sonatype publishes capacity guidance per node; we'd validate it for our workload before go-live.

> **"What about cost — Pro licence and S3?"**
Pro licence cost depends on user count; budget mid-five-figures annually for a starter Pro tier at our size, with discounts for multi-year. S3 cost at 200 GB of artifacts is single-digit dollars per month, even with cross-region replication. The dominant cost is engineer time, not the tool.

> **"Are we locking ourselves into Sonatype?"**
The artifacts are stored in the blob store as standard files in their native format — Maven repo layout, Docker registry v2 layout, etc. A migration to Artifactory or Harbor is mostly metadata re-import; the bytes themselves transfer with `aws s3 sync`. Lock-in risk is real but bounded.

> **"What's the licence model again?"**
OSS — Eclipse Public Licence v1.0, free, no usage limits. Pro — commercial, per-user/feature tier. We start on OSS and have a clear decision point for upgrade at ~12 months.

> **"Has Sonatype had any security incidents?"**
The product is mature with a regular CVE cadence — keep it patched like any other JVM service. Sonatype's IQ is itself a SCA tool, so their disclosure hygiene is good. Subscribe to their security advisories and gate upgrades on CVE severity in the changelog.

## 12.5 If asked something you don't know

Have a clean phrase ready:

> "Good question — I don't have a defensible answer in the room. Let me confirm with the Sonatype docs and the architecture team and follow up by end of week."

Architects respect "I don't know, I'll find out" more than confident guessing.


