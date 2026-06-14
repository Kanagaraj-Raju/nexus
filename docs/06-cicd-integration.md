# 6. CI/CD Integration

The point of Nexus is that *every* CI tool talks to it the same way — through native package-manager protocols. The pipeline doesn't know it's Nexus, only that the registry URL points there.

## 6.1 Build → publish → consume → deploy flow

```mermaid
flowchart LR
    subgraph DEV[Developer]
      C[git push]
    end
    subgraph CI[CI runner]
      B1[1. Resolve deps from<br/>maven-public / npm-group]
      B2[2. Build & test]
      B3[3. Package - JAR / image / chart]
      B4[4. Sign + SBOM]
      B5[5. Publish to Nexus<br/>maven-snapshots / docker-hosted / helm-hosted]
    end
    subgraph CD[Argo CD / Helm]
      D1[6. Pull chart from Nexus]
      D2[7. Pull image from Nexus]
      D3[8. Apply to cluster]
    end
    DEV --> CI --> CD
    CI --> NX[(Nexus)]
    NX --> CD
```

Three integrations follow — Jenkins, GitHub Actions, GitLab CI — all doing the same thing against the same Nexus.

## 6.2 Common Nexus URLs in CI

| Format | URL pattern (in this demo) | Example |
|--------|----------------------------|---------|
| Maven group (read) | `https://nexus.demo.local/repository/maven-public/` | `<repository>` in `settings.xml` |
| Maven hosted (write, snapshots) | `https://nexus.demo.local/repository/maven-snapshots/` | `<distributionManagement>` |
| Maven hosted (write, releases) | `https://nexus.demo.local/repository/maven-releases/` | release builds |
| Docker (push) | `docker.demo.local` | `docker push docker.demo.local/myapp:1.0.0` |
| Docker (pull, group) | `docker.demo.local` (port 8083 internally) | `docker pull docker.demo.local/library/alpine:3.20` |
| Helm hosted | `https://nexus.demo.local/repository/helm-hosted/` | `helm push` (via plugin) |
| npm group | `https://nexus.demo.local/repository/npm-group/` | `.npmrc` `registry=` |
| PyPI proxy | `https://nexus.demo.local/repository/pypi-proxy/simple/` | `pip install -i ...` |
| Raw | `https://nexus.demo.local/repository/raw-hosted/` | `curl -u ... --upload-file file.bin <url>` |

See concrete pipeline files in [ci-cd/](../ci-cd/).

## 6.3 What "good" looks like in a CI pipeline

A reviewer-quality pipeline that publishes to Nexus does five things, in order:

1. **Authenticates** with a service account, not a personal token. Credentials come from the CI tool's secret store.
2. **Resolves dependencies through Nexus**, not directly from the internet — so the build is reproducible and audited.
3. **Builds, tests, and produces an SBOM** alongside the artifact (e.g. CycloneDX from Maven plugin or syft for containers).
4. **Tags artifacts deterministically** — semver + git SHA, never just `latest`.
5. **Publishes to Nexus** with retries and a clear failure message; on success emits a deployment-ready manifest reference.

## 6.4 Promotion in CI

```mermaid
flowchart LR
    SNAP[maven-snapshots / dev-images] -->|smoke OK| RC[maven-rc / staging-images]
    RC -->|sign-off| REL[maven-releases / prod-images]
    REL -. immutable .-> ARGO[ArgoCD picks up]
```

Implemented in CI as **REST calls** to Nexus that copy or move artifacts between repos — never as rebuilds. Rebuilding to "promote" is a smell: bytes that reach prod must be the bytes that were tested.

## 6.5 Speaker line

> "Nexus turns a CI pipeline from a script that hopes the internet is up into a pipeline that depends only on services we operate. That's the difference between an experiment and a production system."


