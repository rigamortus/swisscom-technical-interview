# Application deployment

This Helm chart targets only `swisscom-assessment`, namespace `robb-quokka-prod`. It uses the three verified GHCR application digests without rebuilding them. PostgreSQL, Redis, Kafka, and Keycloak each have one instance. This is a local interview environment, not host-level high availability.

## Deployment and secrets

```bash
bash scripts/bootstrap-app-secrets.sh
```

The script creates `assessment-credentials` directly in the assessment namespace. It generates independent database, identity-admin, client, and demo-user credentials, writes only a protected temporary file, and removes that file on exit. Existing credentials are retained. The Helm chart references Secret keys; Helm values and Git contain no passwords. No GitHub token enters the workloads. Back up these credentials securely alongside the future recovery procedure: regenerating a Secret does not rotate passwords in an existing database or identity store.

The Flux application Kustomization depends on `platform-core`. Its HelmRelease takes `charts/shortener` from the existing public GitRepository. Helm waits for workload readiness, then creates the Kafka topic and configures the Keycloak realm through ordered, idempotent post-install/post-upgrade Jobs. Jobs are retained for one hour for diagnosis. Failed initialization fails the Helm release. Flux uses native `RetryOnFailure` for this combined stateful stack, so it retries without repeatedly uninstalling resources or attempting to roll back to a release that never became healthy. Rollback remains a deliberate Git change. Native Helm drift detection is enabled. [Flux strategy documentation](https://fluxcd.io/flux/components/helm/helmreleases/#install-strategy).

## Resources and data

PostgreSQL uses a 2 GiB PVC and Kafka a 1 GiB PVC. The chart retains both on Helm uninstall; deleting a PVC, namespace, or Minikube profile can still destroy data. Redis is a bounded, rebuildable cache with no persistence. Keycloak identity state lives in its separate PostgreSQL database, not its container filesystem.

Shortener, statistics, and Keycloak use separate databases and non-superuser roles. Their roles can own/create tables because the supplied applications still use `ddl-auto=update`; migration/runtime privilege separation remains application follow-up. Public database connection privileges are revoked. Initialization runs only on an empty PostgreSQL data directory; changing init scripts does not migrate existing databases.

Every workload runs as a non-root user, drops Linux capabilities, disables privilege escalation, uses the default seccomp profile, and has no mounted Kubernetes API token. Root filesystems are read-only; specific data/tmp/configuration directories use PVCs or emptyDir volumes. Kafka and Keycloak use a small init container to populate the writable directories required by their upstream startup scripts. Workloads have CPU/memory requests and limits. Spring uses its existing health probes; redirect has only TCP probes, which do not prove dependency health.

The foundation default-deny policies remain active. The chart adds only the specific same-namespace application connections listed in values, with matching ingress and egress permissions. No NodePort, LoadBalancer, Ingress, or Gateway is created in this step. Operator port-forwards require Kubernetes permissions and are deliberate access, not public routes. Redis/Kafka transport authentication remains an application/platform limitation; network isolation is not encryption.

## Identity and access

Keycloak 26 uses hostname v2, a fixed browser URL, dynamic internal backchannel URLs, PostgreSQL, and a single-node local cache. The application realm is `shortener`; its client permits only the exact application callback and does not permit password grants. Demo users receive generated passwords. Application hosts remain `shortener.test` and `auth.shortener.test` for the upcoming Traefik/Gateway deployment. There are no pod DNS or host-alias workarounds.

## Security assessment

Helm lint, rendering, server-side dry-run validation, Gitleaks, and native Trivy configuration checks are run before activation. CI now lints and renders the chart. Trivy's ConfigMap check mistakes SQL/shell references to runtime password variables for stored credential values. A scoped, expiring false-positive entry covers only the two initialization templates; no real secret value is present, and Gitleaks remains active.

The upstream backing-service image scans are separate from the existing three application image gates. Their findings must be reviewed before this chart is activated; successful application image CI must not be presented as a clean scan of every third-party image.


### Vendor image decision

The [image review](evidence/backing-image-review.json) records the exact pinned digests and finding IDs. These are scanner findings, not claims that an exploit has been demonstrated.

| Image | HIGH | CRITICAL |
|---|---:|---:|
| PostgreSQL 15.20 Alpine | 25 | 1 |
| Redis 7.4.12 Alpine | 7 | 0 |
| Kafka 4.4.0 | 20 | 1 |
| Keycloak 26.8.3 | 1 | 0 |

PostgreSQL findings concern its bundled Go-built `gosu` helper; the deployment runs directly as UID 70 and does not use this root-switching helper. Redis/Kafka findings include distribution libraries; Kafka also has compression-library findings. Keycloak has one vendor-marked unfixed JRE finding. Latest supported upstream versions were checked; updating Kafka from the initial 4.2.2 candidate reduced its blocking entries from 30 to 21.

The local-demo alternative is to accept only these recorded findings for these exact image digests until 14 January 2027, retain the reports, and keep source/application CI gates active. The alternative is to build and maintain patched vendor-image variants before activation; Keycloak's unfixed vendor issue would still need review. The repository owner explicitly selected option 1 on 15 December 2026. Only the recorded findings in the four exact image digests are accepted for this isolated demo until 14 January 2027. Source and application image gates remain active; no blanket CVE ignore or new vendor-image build pipeline is added. Reassess the images and findings before a later promotion or expiry. This is a manual vendor-intake acceptance, not a claim that vendor images pass the application vulnerability gate. Deployment verification follows below.


## First-start correction

Kafka initially failed because its GC log directory defaulted to the read-only installation filesystem. The chart now sets `LOG_DIR=/tmp/kafka-logs` for the broker and topic Job and disables unused remote JMX. The corrected StatefulSet template reached the cluster, but Kubernetes retained the failed old pod; deleting only that pod let the StatefulSet recreate it from the new template. Both PVCs were retained throughout. Flux's initial rollback remediation had no healthy previous release to restore, so the final release uses native retry behavior. No database or Kafka volume was deleted.
