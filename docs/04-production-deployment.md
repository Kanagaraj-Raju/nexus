# 4. Production-Grade Deployment

A blueprint deliberately designed to be **what you would actually run**, scaled down only where the demo cluster forces it. Each section says explicitly which knobs change between demo and production.

## 4.1 Target architecture

```mermaid
flowchart TB
    subgraph EXT[External]
        DEV[Developers]
        CI[CI Runners]
        K8S_PULL[Other K8s clusters<br/>image pulls]
    end

    subgraph EDGE[Edge - DMZ namespace]
        DNS[External DNS<br/>nexus.corp.example.com<br/>docker.corp.example.com]
        WAF[WAF / CDN]
        ING[NGINX Ingress<br/>+ cert-manager]
    end

    subgraph PLATFORM[Kubernetes - platform namespace]
        ARGO[ArgoCD]
        NX_SS[Nexus StatefulSet<br/>resources requested + limits<br/>readiness + liveness probes]
        NX_SVC[Service ClusterIP]
        PVC[(PVC<br/>RWO, fast SSD<br/>backed by CSI)]
        SECRET[Sealed/External Secrets<br/>admin pw, DB pw, S3 keys]
        SA[ServiceAccount + RBAC]
    end

    subgraph DATA[Data tier]
        PG[(PostgreSQL HA<br/>managed service or operator)]
        S3[(Object storage<br/>S3 / Azure Blob)]
    end

    subgraph BACKUP[Backup & DR]
        VEL[Velero<br/>scheduled volume + namespace backups]
        BO[(Off-site bucket<br/>versioned, MFA-delete)]
    end

    subgraph IDP[Identity & Policy]
        AD[LDAP / AD]
        SAML[SAML / OIDC IdP]
        IQ[Sonatype IQ Server]
    end

    DEV & CI & K8S_PULL --> DNS --> WAF --> ING
    ING --> NX_SVC --> NX_SS
    NX_SS --> PVC
    NX_SS --> PG
    NX_SS --> S3
    NX_SS -. auth .-> AD & SAML
    NX_SS -. policy .-> IQ
    SECRET -.-> NX_SS
    ARGO -. apply .-> NX_SS & ING & SECRET & SA
    VEL -. snapshot .-> PVC
    VEL -. snapshot .-> PG
    VEL --> BO
```

## 4.2 Kubernetes object inventory

Minimum viable production set, all delivered through ArgoCD:

| Object | Purpose | Demo value | Prod value |
|--------|---------|-----------|------------|
| `Namespace nexus` | Isolation | same | same |
| `ServiceAccount nexus` | Pod identity | default | dedicated, no auto-mount unless needed |
| `StatefulSet nexus` | Stable identity, ordered restart | replicas=1 | replicas=1 (OSS) / 2-3 (Pro HA) |
| `Service nexus` | ClusterIP, ports 8081/8082/8083 | same | same |
| `Ingress nexus` | TLS termination, routes | self-signed | cert-manager + DNS-01 |
| `PersistentVolumeClaim` | `/nexus-data` | 20 Gi | 200 Gi+ on fast SSD, snapshottable CSI |
| `Secret nexus-admin` | bootstrap admin password | sealed | external-secrets from Vault/ASM |
| `ConfigMap nexus-properties` | `nexus.properties` overrides | same | same |
| `NetworkPolicy` | Restrict ingress | optional | mandatory — only Ingress + CI namespaces |
| `PodDisruptionBudget` | Safe drains | n/a | minAvailable=1 |
| `HorizontalPodAutoscaler` | Not used — Nexus does not horizontally scale on OSS | n/a | n/a |
| `CronJob nexus-backup` | DB + blob snapshot trigger | weekly | nightly + WAL/CDC |
| `ServiceMonitor` | Prometheus scraping | optional | mandatory |

## 4.3 Storage choices

```mermaid
flowchart LR
    subgraph DEMO[Demo profile]
        D1[StorageClass: standard]
        D2[Single PVC 20 Gi]
        D3[File blob store on PVC]
    end
    subgraph PROD[Production profile]
        P1[StorageClass: gp3-ssd / Premium SSD]
        P2[PVC for /nexus-data state only]
        P3[S3 / Azure Blob for blob stores]
        P4[PostgreSQL for metadata]
    end
    DEMO -. promote .-> PROD
```

Production rules:

- Keep the OS / config volume small and fast.
- Move artifact bytes to **object storage** — cheaper, durable across AZs, snapshot-friendly, decouples the database recovery from the artifact recovery.
- Move metadata to **PostgreSQL** — required for any modern Nexus 3 production deployment.

## 4.4 Networking and TLS

- **Ingress controller**: NGINX Ingress (or your existing ALB/AKS App Gateway). Enable `proxy-body-size: 0` — Docker layer pushes can be hundreds of MB.
- **Hostnames**:
  - `nexus.corp.example.com` → UI + Maven/npm/Helm/PyPI
  - `docker.corp.example.com` → Docker connector (port 8082 in cluster)
  - Optionally `docker-pull.corp.example.com` and `docker-push.corp.example.com` for split read/write
- **TLS**: cert-manager with `ClusterIssuer` = Let's Encrypt (DNS-01) for public-facing, or your internal PKI ACME for private.
- **Headers**: forward `X-Forwarded-Proto: https` and set Nexus `nexus.scripts.allowCreation=false` (defence in depth).

## 4.5 Backup and disaster recovery

The brief explicitly asks about backup. Have a layered answer.

```mermaid
flowchart LR
    subgraph LAYER1[Layer 1 - Application-aware]
        T1[Nexus 'Admin - Export databases' task<br/>nightly]
        T2[Reconcile blob store task<br/>weekly]
    end
    subgraph LAYER2[Layer 2 - Infrastructure]
        V1[Velero schedule<br/>namespace + PVC snapshot]
        V2[CSI volume snapshots]
    end
    subgraph LAYER3[Layer 3 - Data tier]
        DB[PostgreSQL PITR<br/>WAL archiving]
        OBJ[Object store versioning<br/>+ replication]
    end
    LAYER1 --> LAYER2 --> LAYER3
    LAYER3 --> DR[(Off-site bucket<br/>different region<br/>MFA-delete)]
```

**Recovery primitives:**

- **RPO target (demo answer)**: 24 h with nightly snapshot; 1 h with WAL + S3 replication.
- **RTO target**: ≤ 1 h for single-pod restart; ≤ 4 h for full region rebuild from off-site bucket.
- **Test restores quarterly** — a backup you have not restored is a wish, not a backup. Mention this proactively; architects love it.

## 4.6 Observability

| Signal | Source | Tool |
|--------|--------|------|
| JVM metrics, requests, blob-store stats | Nexus `/service/metrics/prometheus` (with metrics plugin) | Prometheus + Grafana dashboard |
| Logs | `nexus.log`, `request.log`, `audit.log` | Loki / ELK |
| Traces | OpenTelemetry Java agent (sidecar config) | Tempo / Jaeger |
| Synthetic | curl `/service/rest/v1/status` from a probe | Blackbox exporter |
| Storage | PVC fill %, blob count, S3 metrics | CloudWatch / Azure Monitor |

Alert rules to mention:
- PVC > 80 % full
- 5xx rate > 1 % over 5 min
- Blob compaction task last-run > 7 days
- Heap usage > 85 % for 10 min

## 4.7 Capacity planning starter table

| Profile | Users | Repos | Daily traffic | CPU | RAM | PVC | Blob backend |
|---------|-------|-------|---------------|-----|-----|-----|--------------|
| Demo (this package) | 1–5 | ~10 | < 1 GB/day | 1 | 4 Gi | 20 Gi | File on PVC |
| Small team | 25 | 30 | 10 GB/day | 2 | 8 Gi | 100 Gi | File on PVC |
| Medium org | 250 | 100 | 100 GB/day | 4 | 16 Gi | 200 Gi + S3 | S3 / Azure |
| Large org (Pro HA) | 2,500 | 500+ | 1 TB/day | 8 × 3 nodes | 32 Gi × 3 | 200 Gi each + S3 | S3 / Azure + PG HA |

## 4.8 What this section signals to a Solution Architect

- You think in **layers** (app, infra, data, identity, observability) rather than in features.
- You distinguish **demo from production** explicitly.
- You volunteer **DR test discipline**, not just DR plans.
- You make the **OSS vs Pro** trade-off visible up front instead of pretending OSS scales to enterprise unlimited.


