# 2. Architecture Deep Dive

## 2.1 Nexus Repository — logical components

```mermaid
flowchart TB
    subgraph Clients["Clients"]
        D1[Developer<br/>mvn / npm / pip / docker / helm]
        D2[CI runners]
        D3[ArgoCD / kubelet image pulls]
    end

    subgraph NX["Nexus Repository Manager (single JVM)"]
        UI[Web UI / REST API<br/>port 8081]
        DR[Docker connector<br/>port 8082-8083]
        FMT[Format plugins<br/>maven, npm, docker, helm,<br/>pypi, raw, yum, nuget...]
        REPO[Repository engine<br/>hosted / proxy / group]
        SEC[Security subsystem<br/>users, roles, realms, RBAC]
        TASK[Scheduled tasks<br/>cleanup, blob compaction,<br/>health, IQ scans]
        DB[(Embedded H2 / PostgreSQL<br/>metadata)]
        BS1[(Blob store: file)]
        BS2[(Blob store: S3 / Azure)]
    end

    subgraph Backends["External backends"]
        S3[(S3 / Azure Blob /<br/>Google Cloud Storage)]
        PG[(PostgreSQL HA)]
        IQ[Sonatype IQ Server<br/>policy + SBOM]
        IDP[LDAP / AD / SAML / OIDC]
    end

    Clients --> UI
    Clients --> DR
    UI --> FMT
    DR --> FMT
    FMT --> REPO
    REPO --> BS1
    REPO --> BS2
    REPO --> DB
    BS2 --> S3
    DB --> PG
    SEC --> IDP
    TASK --> IQ
```

**Key insight to share with the audience:** Nexus is a single Java process. Everything else (PostgreSQL, S3, IQ, IdP) is optional but recommended for production. That makes the demo feasible on a laptop while the production story remains realistic.

## 2.2 Repository types — what each one is *for*

### Hosted repository
Stores artifacts your organisation **produces**. Examples:
- `maven-releases` — immutable, versioned JARs, only release versions
- `maven-snapshots` — mutable, overwrite-allowed for `-SNAPSHOT` builds
- `docker-hosted` — internal images
- `helm-hosted` — internal charts
- `raw-hosted` — generic binaries (installers, ML models, signed firmware)

### Proxy repository
Caches a **remote, third-party** repository. Examples:
- `maven-central` → proxies https://repo1.maven.org/maven2/
- `npm-public` → proxies https://registry.npmjs.org
- `docker-hub` → proxies https://registry-1.docker.io
- `pypi-proxy` → proxies https://pypi.org/simple

First request fetches and caches; subsequent requests serve from local blob store. Solves rate limits, outages, latency, and gives you an exact inventory of every external artifact ever consumed.

### Group repository
A **read-only virtual aggregate** of multiple hosted and proxy repos under a single URL. Clients are configured against the group; the order matters (first hit wins).

Example pattern (the one you should demo):

```
maven-public  (group)
├── maven-releases   (hosted)
├── maven-snapshots  (hosted)
└── maven-central    (proxy)
```

Developers point Maven at one URL, but get internal *and* public artifacts transparently. Same pattern for `npm-all`, `docker-all`, `helm-all`.

```mermaid
flowchart LR
  subgraph G[maven-public &lpar;group&rpar;]
    direction LR
    H1[maven-releases<br/>hosted]
    H2[maven-snapshots<br/>hosted]
    P1[maven-central<br/>proxy]
  end
  Dev[Developer<br/>~/.m2/settings.xml] -->|single URL| G
```

## 2.3 Blob stores

A **blob store** is the physical persistence layer. Repositories reference a blob store; multiple repos can share one, or each can have its own.

| Type | When to use |
|------|-------------|
| **File** (local filesystem / PVC) | Demo, small teams, single-instance Nexus |
| **S3 / Azure Blob / GCS** | Production at scale, multi-region durability, cheaper TB cost |
| **Group blob store** (Pro) | Tier hot/cold, write to one, read from many |

Important rules:
- A blob store cannot be split between two Nexus instances (corruption risk).
- Deletes go through a **soft-delete + compact task**, not direct file removal — this is what enables "undelete" and audit.
- The blob store path *must* be on persistent storage. In Kubernetes that means a PVC backed by an SC that survives pod restarts (NOT `emptyDir`).

## 2.4 Security model

Layered, in this order of evaluation:

1. **Realms** — authentication sources, ordered. Default: `LocalAuthenticatingRealm`. Enable in order: `SAML`, `LDAP`, `Docker Bearer Token`, `npm Bearer Token`.
2. **Users** — local or external (LDAP/SAML mapped).
3. **Roles** — collections of privileges. Roles can nest.
4. **Privileges** — fine-grained: `nx-repository-view-<format>-<repoName>-<action>`. Actions: `browse`, `read`, `add`, `edit`, `delete`.
5. **Anonymous access** — explicit toggle, off in production.
6. **Content selectors** — CEL-like expressions for path-based authorisation (e.g. only allow pulling `com/mycompany/**` from `maven-releases`).

```mermaid
flowchart LR
    U[User / Service Account] --> R{Realm chain}
    R -->|Local| L[(Local users)]
    R -->|LDAP| AD[(Active Directory)]
    R -->|SAML| IDP[Okta / Entra ID / Keycloak]
    L & AD & IDP --> ROLES[Roles]
    ROLES --> PRIV[Privileges]
    PRIV --> CS[Content Selectors]
    CS --> REPO[Repository action allowed/denied]
```

## 2.5 High-availability and scale architecture (Nexus Repository Pro)

```mermaid
flowchart TB
    subgraph LB[Load balancer / Ingress]
        ING[NGINX / HAProxy / ALB]
    end

    subgraph NXC[Nexus cluster - active-active in Pro HA]
        N1[Nexus node 1]
        N2[Nexus node 2]
        N3[Nexus node 3]
    end

    subgraph DATA[Shared data plane]
        PG[(PostgreSQL HA<br/>Primary + Replica)]
        S3[(S3 / Azure Blob)]
    end

    subgraph OBS[Observability]
        PROM[Prometheus]
        GRAF[Grafana]
        LOG[Loki / ELK]
    end

    ING --> N1 & N2 & N3
    N1 & N2 & N3 --> PG
    N1 & N2 & N3 --> S3
    N1 & N2 & N3 -. metrics .-> PROM
    PROM --> GRAF
    N1 & N2 & N3 -. logs .-> LOG
```

Critical caveats to mention up front (architects love when you pre-empt):

- **OSS edition is single-writer.** True active-active HA requires the **Pro** licence. OSS supports only active-passive failover.
- Even on Pro HA, the blob store is shared — durability is delegated to the object store, not to Nexus.
- PostgreSQL was added as the supported metadata DB in Nexus 3.71+. For new production builds use PostgreSQL, not the embedded OrientDB/H2.
- Sizing rule of thumb: 4 vCPU / 8 GB RAM is the floor; allocate JVM heap to 50–60 % of pod memory; Direct memory to 25 %.

## 2.6 Why this architecture is "boring" — and that is the point

The architecture deliberately uses well-understood building blocks:

- **Standard JVM app** — any team that runs Java apps can run Nexus.
- **Standard Postgres** — same DBA playbook as everything else.
- **Standard object storage** — same backup/DR playbook as everything else.
- **Standard Kubernetes primitives** — StatefulSet, Service, Ingress, PVC.

This is exactly what an architect wants to hear: no exotic operator, no custom CRDs, no "magic" — just patterns the platform team already operates.


