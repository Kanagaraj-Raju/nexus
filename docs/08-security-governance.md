# 8. Security and Governance

This is the section that turns the demo from a deployment exercise into an enterprise conversation. Cover it at the appropriate depth for the audience.

## 8.1 Threat model — what we are protecting against

```mermaid
flowchart TB
  subgraph THREATS[Threats]
    T1[Compromised dependency<br/>typosquat / malicious update]
    T2[Compromised registry<br/>Docker Hub outage / takeover]
    T3[Insider tampering<br/>artifact replaced post-test]
    T4[Credential theft<br/>publish/pull tokens leaked]
    T5[Unbounded retention<br/>disk fills, audit fails]
  end
  subgraph CTRL[Nexus controls]
    C1[Proxy + IQ scan + quarantine]
    C2[Local cache survives upstream outage]
    C3[Immutable hosted repos<br/>+ checksum verify]
    C4[Per-repo RBAC + token expiry<br/>+ audit log]
    C5[Cleanup policies + retention]
  end
  T1 --> C1
  T2 --> C2
  T3 --> C3
  T4 --> C4
  T5 --> C5
```

## 8.2 Authentication chain

Realms are evaluated in order. A typical production stack:

1. `SamlRealm` — primary, federated SSO (Entra ID / Okta / Keycloak).
2. `LdapRealm` — service accounts, kept off the SSO IdP for headless agents.
3. `DockerToken` — required for `docker login`.
4. `npmBearerToken` — required for `npm publish`.
5. `LocalAuthenticatingRealm` — break-glass admin only, no day-to-day users.

```mermaid
flowchart LR
  U[User / CI / kubelet] --> R{Realm chain}
  R -->|First SAML| IDP[SAML IdP]
  R -->|Then LDAP| AD[LDAP / AD]
  R -->|Then token| T[Docker / npm token]
  R -->|Last resort| L[Local users]
  IDP & AD & T & L --> ROLES[Roles]
  ROLES --> PR[Privileges]
  PR --> CS[Content selectors]
  CS --> ACT[Action allowed?]
```

## 8.3 RBAC pattern that scales

| Role | Privilege bundle | Mapped to |
|------|------------------|-----------|
| `nx-admin` | All privileges | Platform team only (max 4 humans) |
| `nx-anonymous` | None — disabled in prod | n/a |
| `repo-app-team-developer` | `read` on `*-public` groups, `read+add` on `*-snapshots` | `app-team-devs` AD group |
| `repo-app-team-releaser` | adds `read+add+edit` on `maven-releases` | `app-team-leads` AD group |
| `repo-ci-publisher` | `read+add+edit` on hosted repos for that team only | service account, scoped via content selector |
| `repo-readonly-cluster-puller` | `read` on `docker-group` only | kubelet pull-secret service account |

Demonstrate a content-selector (CEL-like expression) for path-scoped permission:

```text
format == "maven2" and path =^ "/com/mycompany/billing/"
```

That selector + a role lets you say "the billing team can push only to their own coordinates", without creating a separate repository per team.

## 8.4 LDAP / AD integration — practical settings

| Setting | Typical value |
|---------|---------------|
| Auth strategy | Simple |
| Connection URL | `ldaps://corp.example.com:636` |
| Search base | `OU=Users,DC=corp,DC=example,DC=com` |
| User filter | `(&(objectClass=user)(sAMAccountName={username}))` |
| Group filter | `(&(objectClass=group)(member={dn}))` |
| Group → role mapping | `cn=devops-platform-admins,...` → `nx-admin` |
| Connection timeout | 5 s |
| Cache TTL | 30 m |

## 8.5 SAML / OIDC SSO

- Configure Nexus as a SAML SP; map `groups` claim into Nexus roles.
- Set ACS URL: `https://nexus.corp.example.com/saml`.
- Use IdP-initiated SSO from your launchpad for a clean UX.
- Disable local accounts (except break-glass).

## 8.6 Audit logging

Every privilege-changing event is written to `audit.log` in JSON. Examples to grep for during the demo:

```bash
kubectl exec -n nexus statefulset/nexus -- \
  tail -n 5 /nexus-data/log/audit/audit.log
```

You'll see entries like `security.role`, `repository`, `task` with actor, before/after, and timestamp. Ship those into Loki/ELK and you have your SOC's audit feed.

## 8.7 Artifact immutability

- `writePolicy: ALLOW_ONCE` on `maven-releases`, `docker-hosted`, `helm-hosted` — once published, the artifact cannot be overwritten. The only path to change is to publish a new version.
- This is what makes "the artifact tested in stage is the artifact in prod" defensible.
- Combined with checksum verification on every download, you have a chain of custody.

## 8.8 Supply-chain controls

```mermaid
flowchart LR
  IN[External request<br/>maven / npm / docker] --> PRX[Nexus proxy]
  PRX --> IQ{Sonatype IQ /<br/>third-party scanner}
  IQ -->|Allowed| CACHE[(Cache + serve)]
  IQ -->|Quarantine| Q[(Quarantine area<br/>blocked from clients)]
  IQ -. webhook .-> CI[CI pipeline<br/>fail build]
  CACHE --> CL[Client]
```

Layer the controls:

1. **Proxy + cache** stops the unverified internet from reaching builds.
2. **Sonatype IQ** (or any modern SCA — Snyk, GitHub Advanced Security, Trivy) gates and quarantines.
3. **SBOM at publish time** (CycloneDX from Maven plugin / `syft` for images) is stored alongside the artifact.
4. **Sigstore / cosign** signs images and charts; verify on `kubelet image pull` via policy controllers (Kyverno, Connaisseur, sigstore policy-controller).
5. **Immutable hosted repos** preserve the chain.
6. **Audit log** proves who pulled what, when.

## 8.9 Anti-patterns to call out (and avoid)

- Anonymous read on production repos — disable.
- Single shared admin password — use SSO + named admins.
- One repo for everyone — use per-team prefixes + content selectors.
- "Deploy as admin" CI tokens — issue scoped service accounts, rotate quarterly.
- Skipping `forceBasicAuth: true` on Docker hosted — required for Docker auth chain to work.
- Letting `maven-releases` have `ALLOW` write policy — defeats immutability.

## 8.10 Speaker line

> "Most repository managers can store binaries. Nexus's value is that it makes the *story* of every binary defensible — where it came from, who approved it, who pulled it. That's what auditors actually ask for."


