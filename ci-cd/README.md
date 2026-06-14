# CI/CD examples — publishing to and consuming from Nexus

Three equivalent pipelines that build a Java service, package a Docker image and a Helm chart, then push everything to Nexus. Pick one for your live demo (GitHub Actions is the most common in 2026), and reference the other two on the slide as proof that the integration is engine-agnostic.

| File | Engine | Demonstrates |
|------|--------|--------------|
| [github-actions/ci.yaml](github-actions/ci.yaml) | GitHub Actions | Maven build + Docker build + Helm push |
| [jenkins/Jenkinsfile](jenkins/Jenkinsfile) | Jenkins declarative | Same flow, with credential bindings |
| [gitlab/.gitlab-ci.yml](gitlab/.gitlab-ci.yml) | GitLab CI | Same flow, with `dependency_proxy` for Docker pulls |
| [maven/settings.xml](maven/settings.xml) | Maven | Resolve through Nexus group, deploy to hosted |
| [npm/.npmrc](npm/.npmrc) | npm | Resolve through Nexus group |
| [docker/daemon.json](docker/daemon.json) | Docker daemon | Trust the demo registry's self-signed cert |
| [helm/push-chart.sh](helm/push-chart.sh) | Helm | Push a chart to a hosted Helm repo |

All examples assume the Nexus instance from this package, served at:

- UI / Maven / Helm / npm / PyPI: `https://nexus.demo.local`
- Docker: `docker.demo.local`

In production, swap those for `nexus.corp.example.com` and `docker.corp.example.com`.
