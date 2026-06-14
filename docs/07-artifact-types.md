# 7. Artifact Types Supported

Nexus Repository supports first-class formats for almost every package manager an enterprise touches. The list below covers the ones you will mention live; the official format list is longer.

```mermaid
flowchart LR
  subgraph FORMATS[Formats]
    M[Maven]
    N[npm]
    D[Docker]
    H[Helm]
    P[PyPI]
    R[Raw / generic]
    Y[Yum / APT]
    G[Go modules]
    NU[NuGet]
    C[Conan]
  end
  subgraph CLIENTS[Native clients]
    MV[mvn / gradle]
    NP[npm / yarn / pnpm]
    DC[docker / podman / crane]
    HE[helm]
    PI[pip / poetry]
    CR[curl / wget / aria2]
    DN[apt / yum / dnf]
    GO[go]
    DO[dotnet]
    CO[conan]
  end
  M --> MV
  N --> NP
  D --> DC
  H --> HE
  P --> PI
  R --> CR
  Y --> DN
  G --> GO
  NU --> DO
  C --> CO
```

**Single most important takeaway:** clients use their *native* protocol. There is no Nexus-specific CLI to install. That is the reason adoption is low-friction.

## 7.1 Maven

| Repo | Type | Purpose |
|------|------|---------|
| `maven-central` | Proxy | Cache of `repo1.maven.org` |
| `maven-releases` | Hosted (`ALLOW_ONCE`) | Immutable release JARs |
| `maven-snapshots` | Hosted (`ALLOW`) | Mutable `-SNAPSHOT` builds |
| `maven-public` | Group | Single URL for clients |

Demo commands:

```bash
# Resolve via group
mvn -s ~/.m2/settings.xml dependency:get -Dartifact=org.apache.commons:commons-lang3:3.14.0

# Publish a release
mvn -s ~/.m2/settings.xml -DskipTests deploy
```

Look at the `maven-central` proxy after the resolve — you'll see the artifact cached. That is the *first* "wow" moment of the demo.

## 7.2 Docker

| Repo | Type | Port (internal) | Hostname (external) |
|------|------|-----------------|----------------------|
| `docker-hosted` | Hosted (`ALLOW_ONCE`) | 8082 | `docker.demo.local` (push path) |
| `docker-hub` | Proxy | n/a | n/a (consumed via group) |
| `docker-group` | Group | 8083 | `docker.demo.local` (pull path) |

Demo commands:

```bash
docker login docker.demo.local -u admin -p '<password>'

# Pull through Nexus (proxies Docker Hub on first request)
docker pull docker.demo.local/library/alpine:3.20

# Push internal image
docker tag myapp:1.0.0 docker.demo.local/myapp:1.0.0
docker push docker.demo.local/myapp:1.0.0
```

Caveats to mention:
- Docker requires HTTPS (or `insecure-registries`). cert-manager + a real DNS name in production solves this cleanly.
- Push and pull can share a hostname or be split (write/read) — splitting is recommended at scale to apply different rate limits / WAF rules.

## 7.3 Helm

| Repo | Type | Purpose |
|------|------|---------|
| `helm-hosted` | Hosted | Internal charts |
| `helm-proxy` (optional) | Proxy | Cache external chart repos (e.g. Bitnami) |

Demo commands:

```bash
# Add the Nexus Helm repo to local config
helm repo add nx-internal https://nexus.demo.local/repository/helm-hosted/ \
  --username admin --password '<password>'
helm repo update

# Search and install
helm search repo nx-internal
helm install myapp nx-internal/myapp --version 0.1.0
```

Push uses `curl --upload-file` (above) or the `helm-push` plugin. Nexus's hosted Helm repository is a flat index — simple and reliable.

## 7.4 npm

```bash
npm config set registry https://nexus.demo.local/repository/npm-group/
npm login --registry=https://nexus.demo.local/repository/npm-hosted/

# Resolve through group (proxy + hosted)
npm install lodash

# Publish to hosted
npm publish --registry=https://nexus.demo.local/repository/npm-hosted/
```

## 7.5 PyPI

```bash
pip install --index-url https://nexus.demo.local/repository/pypi-proxy/simple/ requests

# pip.conf example
# [global]
# index-url = https://nexus.demo.local/repository/pypi-proxy/simple/
# trusted-host = nexus.demo.local
```

## 7.6 Raw / generic

Used for *anything* that doesn't have a native package format: signed firmware, ML model weights, ISO files, installers.

```bash
# Upload
curl -u admin:'<pw>' --upload-file model.bin \
  https://nexus.demo.local/repository/raw-hosted/models/v1/model.bin

# Download
curl -O https://nexus.demo.local/repository/raw-hosted/models/v1/model.bin
```

This is also how teams distribute internal CLI binaries to laptops without the App Store / Chocolatey overhead.

## 7.7 What to actually demo live

Two formats are enough to make the point convincingly without time-boxing yourself out:

1. **Docker** — most visible, `docker pull` shows in the UI immediately.
2. **Helm** — connects directly to the GitOps story.

Mention Maven, npm, PyPI, raw — show the configured repos in the UI — but don't run the build live unless you have time.


