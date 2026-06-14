# 9. Modern DevSecOps Use Cases

Six scenarios you can drop into the conversation when an architect probes for breadth. Each is a paragraph of context, a tiny diagram, and the Nexus capability that solves it.

## 9.1 Artifact promotion (Dev → Stage → Prod)

```mermaid
flowchart LR
  D[(maven-snapshots<br/>docker-dev)] -->|smoke OK| S[(maven-rc<br/>docker-stage)]
  S -->|UAT sign-off| P[(maven-releases<br/>docker-prod)]
  P -. immutable bytes .-> ARGO[ArgoCD]
```

- Implemented with Nexus REST API or staging plugin.
- Bytes are *moved/copied*, not rebuilt — the tested artifact is the deployed artifact.
- Each step gated by approvals stored in CI / change-management tooling.

## 9.2 Release management

- Use **release branches** in Git mapped to **release repositories** in Nexus.
- Tag the artifact with the Git commit SHA in metadata at publish time.
- Use Nexus's Cleanup Policies to retain N most recent releases per major version line plus *all* "released to prod" tags forever.

## 9.3 Golden images and golden charts

- Maintain `docker-base/` and `helm-base/` repositories with vetted, scanned base images and charts (Java 21 JRE, Python 3.12 slim, hardened Alpine, OpenTelemetry sidecar).
- Force application teams to FROM only those — enforced via a Kyverno / OPA Gatekeeper policy at admission time.
- Result: 80 % of vulnerabilities patched once, centrally, and inherited by every team.

```mermaid
flowchart LR
  PUB[Public sources<br/>Docker Hub, Maven Central] --> SCAN[Scan + harden]
  SCAN --> NX[(Nexus golden repos<br/>docker-base, helm-base)]
  NX --> APPS[Application images / charts]
  KY[Kyverno admission policy] -. enforces FROM .-> APPS
```

## 9.4 Air-gapped environments

The classic regulated-industry use case. Only one machine has internet; it acts as the bridge.

```mermaid
flowchart LR
  PUB[Internet] --> SYNC[Sync host with Nexus]
  SYNC -->|export blob store + DB| MEDIA[Encrypted media / one-way diode]
  MEDIA --> NXOFF[(Nexus inside the secure enclave)]
  NXOFF --> DEVOFF[Dev / CI / Kubernetes inside the enclave]
```

- Nexus's blob store + DB are exportable. A tested workflow imports them on the offline side.
- Cleanup policies prevent the inside Nexus from growing unbounded.
- This is *why* you might pick Nexus on day one: changing repository managers later is painful, choosing one that supports air-gap natively is cheap insurance.

## 9.5 Multi-environment deployments

```mermaid
flowchart LR
  REPO[helm-hosted] --> ARGOdev[ArgoCD: dev]
  REPO --> ARGOstg[ArgoCD: stage]
  REPO --> ARGOprd[ArgoCD: prod]
  ARGOdev --> Kdev[Dev cluster]
  ARGOstg --> Kstg[Stage cluster]
  ARGOprd --> Kprd[Prod cluster]
```

- One chart in Nexus, three Applications in ArgoCD, three values overlays.
- The chart version pinned per environment is the only thing that differs — clean promotion model.

## 9.6 Software supply-chain management (SLSA / SBOM / EU CRA)

- **Provenance**: Nexus records the *who/when* of every publish and pull.
- **SBOMs**: stored as siblings of the artifact (CycloneDX `.json`) — point your auditors at one place.
- **Signatures**: cosign image signatures and Helm provenance files live in Nexus next to the artifact.
- **SLSA Level 2 → 3**: hosted + immutable + provenance covers L2; with hardened CI runners and signed builds you reach L3.
- **EU Cyber Resilience Act (in force from 2027)**: requires manufacturers to maintain SBOM and vulnerability response for the lifetime of the product. A repository manager is the only practical place to hold those.

## 9.7 What this section signals to the audience

- You think about software *as a supply chain*, not as a build script.
- You are aware of regulatory wind direction (CRA, SOC2, ISO 27001 Annex A.8.28).
- You can connect a tactical tool (Nexus) to a strategic outcome (compliance, faster MTTR on supply-chain incidents).



