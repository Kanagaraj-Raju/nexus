# 10. Live Demo Script — 25 minutes

A precise, rehearsable script. Times are budget, not target — running short is fine.

## 10.1 Pre-demo checklist (do the night before)

- [ ] Laptop has at least **8 GB free RAM** and Docker / kind installed.
- [ ] `kind create cluster --config demo/kind-config.yaml` ran successfully.
- [ ] ArgoCD is up and the `nexus` Application is **Synced + Healthy**.
- [ ] Bootstrap admin password retrieved and saved to `~/.nexus.pw` (mode 600).
- [ ] `nexus.demo.local` and `docker.demo.local` resolve via `hosts` file.
- [ ] Sample app image, Helm chart, and a Maven JAR are pre-built locally — speeds up the live push.
- [ ] Browser tabs prepared: Nexus UI, ArgoCD UI, terminal in correct directory.
- [ ] **Plan B and Plan C scripts tested.**
- [ ] **5-minute screencast recorded** as Plan D.
- [ ] Dry-run the whole thing once — out loud, with the timer.

## 10.2 Demo flow at a glance

```mermaid
sequenceDiagram
    autonumber
    participant Me as Presenter
    participant ArgoCD
    participant K8s as Kubernetes
    participant Nexus
    participant CLI as Terminal

    Me->>ArgoCD: 0. Show Application = Synced + Healthy
    Me->>K8s: 1. kubectl get all -n nexus
    Me->>Nexus: 2. Open UI, log in, tour repos
    Me->>CLI: 3. docker pull through Nexus (proxy demo)
    Me->>CLI: 4. docker push internal image
    Me->>Nexus: 5. Show new image in docker-hosted
    Me->>CLI: 6. helm push internal chart
    Me->>CLI: 7. helm install from Nexus
    Me->>K8s: 8. App pulled image from Nexus, running
    Me->>Nexus: 9. Show RBAC, audit log, content selector
    Me->>ArgoCD: 10. Edit Git, watch drift + reconcile
```

## 10.3 The script

### [0:00 – 1:00] Frame the problem

> "Before I show anything, the problem in one sentence: every team in this company depends on binaries we did not build, hosted on infrastructure we do not control. Today I'll show how Nexus Repository, deployed via ArgoCD on Kubernetes, gives us a single trusted store for every binary — public *or* internal — that we use or produce. Same demo cluster, same patterns we'd use in production."

### [1:00 – 3:00] Show the GitOps deployment

```bash
# Confirm the cluster + ArgoCD app states
kubectl get applications -n argocd
kubectl get all -n nexus
```

Open the ArgoCD UI; show the `nexus` Application — Synced + Healthy. Click into it; show the rendered manifests, the StatefulSet, the Job that seeded the repos.

> "Notice three things: this isn't `helm install` — it's ArgoCD reconciling Git. There is one Application manifest in our infra-gitops repo. The umbrella Helm chart pulls in the official Sonatype chart, our seeding Job, and our backup CronJob. If I delete this StatefulSet by hand, ArgoCD recreates it within seconds. That's what self-healing GitOps looks like."

### [3:00 – 5:00] Tour the Nexus UI

Open `https://nexus.demo.local`, log in.

- Browse → repositories: walk through `maven-public`, `docker-group`, `helm-hosted`. Two sentences each.
- Admin → repository → cleanup policies: show one policy.
- Admin → security → realms: show the active realm chain.
- Admin → system → tasks: show the seeded `Admin - Compact blob store` and `Admin - Export databases` tasks.

> "These nine repositories are the *configuration* — the policy decisions about what we cache and what we host. They're seeded by a post-sync ArgoCD Job, so a fresh cluster looks identical to this one in seven minutes."

### [5:00 – 8:00] Docker proxy + hosted

```bash
# Trust the registry (one-time on the demo machine)
docker login docker.demo.local -u admin --password-stdin < ~/.nexus.pw

# Pull through Nexus -> proxies Docker Hub on first request
time docker pull docker.demo.local/library/alpine:3.20

# Re-pull -> served from cache, much faster
time docker pull docker.demo.local/library/alpine:3.20
```

Switch to the Nexus UI → `docker-hub` proxy → Browse → see `alpine`.

```bash
# Push an internal image
docker tag myapp:1.0.0 docker.demo.local/myapp:1.0.0
docker push docker.demo.local/myapp:1.0.0
```

In the UI → `docker-hosted` → Browse → see `myapp:1.0.0`.

> "Two repos, one hostname. Public images are cached the moment someone asks for them; internal images go to a separate hosted repo with `ALLOW_ONCE` write — once published, never overwritten. Same hostname, two stories."

### [8:00 – 12:00] Helm chart publish + consume

```bash
# Push the chart
./ci-cd/helm/push-chart.sh demo/sample-chart 1.0.0

# Consume it
helm repo add nx-internal https://nexus.demo.local/repository/helm-hosted/ \
  --username admin --password-stdin < ~/.nexus.pw
helm repo update
helm search repo nx-internal

# Install it — image will be pulled from Nexus too
kubectl create namespace sample
helm install sample nx-internal/sample --version 1.0.0 -n sample

kubectl get pods -n sample -w
```

Wait until the pod is `Running` (it will be — we just pushed the image to the same Nexus). Show `kubectl describe pod` — the image reference begins with `docker.demo.local/...`.

> "This is the key moment: the chart came from Nexus, the image came from Nexus, the cluster doesn't need internet to deploy the app. Air-gap-ready, by design."

### [12:00 – 15:00] Repository grouping

In the UI → `maven-public` group → show membership: `maven-releases` + `maven-snapshots` + `maven-central`.

Run, in a terminal:

```bash
mvn -s ci-cd/maven/settings.xml dependency:get \
  -Dartifact=org.apache.commons:commons-lang3:3.14.0
```

Switch to UI → `maven-central` proxy → Browse → see the artifact has been cached.

> "One URL for developers. Three repositories behind it. Tomorrow we add a fourth — Spring's milestone repo — and not a single client setting changes."

### [15:00 – 18:00] Security configuration

In the UI:

- Security → users → create `team-billing-deploy` (local for demo).
- Security → roles → create `repo-billing-publisher`:
  - Privileges: `nx-repository-view-maven2-maven-releases-add`, `-edit`
  - Content selector: `format == "maven2" and path =^ "/com/billing/"`
- Assign role to user.

Show `audit.log`:

```bash
kubectl exec -n nexus statefulset/nexus -- \
  tail -n 20 /nexus-data/log/audit/audit.log
```

> "We just gave one user write access to one path inside one repository, with full audit. Same pattern scales to thousands of users via SAML group mapping in production — no per-user clicks."

### [18:00 – 21:00] GitOps drift demo

In your IDE, edit `gitops/helm/nexus/values.yaml`, change a benign field (e.g. `seed.retentionDays: 7` → `14`).

```bash
git commit -am "demo: bump backup retention to 14 days"
git push    # or: argocd app sync nexus  -- if using a local repo
```

Switch to ArgoCD UI; watch the app go OutOfSync → Syncing → Synced.

```bash
git revert HEAD
git push
```

Watch it roll back.

> "That's our deployment story end-to-end. PR, review, merge, sync. Rollback is `git revert`. The cluster is honest about what's actually running because ArgoCD compared it to Git the whole time."

### [21:00 – 24:00] What we'd change for production

Keep this verbal. One slide, three sentences each:

1. **PostgreSQL** for metadata, **S3 / Azure Blob** for blobs.
2. **SAML SSO + LDAP** for auth, secrets via External Secrets / Vault.
3. **Velero schedule + Nexus export task** + cross-region object store replication.
4. **Sonatype IQ** for SCA gating, **Kyverno** for admission-time signature verification.
5. **Pro licence** if active-active HA is non-negotiable.

### [24:00 – 25:00] Wrap

> "To recap: Nexus solves four enterprise problems — caching, hosting, governance, distribution — for every artifact format we use. Deployed via ArgoCD it inherits the same operational model as the rest of the platform. The demo you saw runs on a laptop today; the same Helm chart, with the production overlay, runs unchanged in a real cluster. Questions?"

## 10.4 Recovery cues if something breaks

| Symptom | Quick fix | If that fails |
|---------|-----------|---------------|
| `kubectl` slow / cluster cold | wait 30 s, narrate the `nexus.properties` slide | switch to Plan B |
| Nexus UI 502 | `kubectl rollout restart statefulset/nexus -n nexus` | pull up screencast |
| Docker push fails on TLS | `docker logout`, re-login; verify hosts file | use port-forward `kubectl port-forward svc/nexus 8082:8082` |
| ArgoCD stuck "Progressing" | `argocd app sync nexus --force` | walk through manifests instead of demoing live |
| Wi-Fi drops | proxy still works because images cached locally | continue without internet |


