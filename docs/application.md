# Application deployment

[charts/shortener](../charts/shortener) deploys seven workloads in `robb-quokka-prod`: shortener, redirect, statistics, PostgreSQL, Redis, Kafka and Keycloak. Each has one instance. Application images use verified GHCR digests.

## Deploy

After [platform setup](platform.md), run from the repository root:

```bash
bash scripts/bootstrap-app-secrets.sh
.tools/bin/flux --context=swisscom-assessment reconcile kustomization application --with-source --timeout=15m
bash scripts/verify-application.sh
```

The bootstrap generates `assessment-credentials` outside Git and preserves it on rerun. Workloads reference its keys. Back up these credentials with the data; generating a new Secret does not rotate existing database or identity passwords.

Flux reconciles the Helm release. Ordered post-install/upgrade Jobs create the Kafka topic and Keycloak realm. Failed initialization fails the release. Native retry and drift detection are enabled.

## Storage and identity

| Service | Data |
|---|---|
| PostgreSQL | 2 GiB PVC; separate shortener, statistics and Keycloak databases/roles |
| Kafka | 1 GiB PVC; one broker, topic `statistics` |
| Redis | Bounded, disposable cache |
| Keycloak | Identity data in PostgreSQL; realm `shortener`, exact callback, generated demo passwords, password grants disabled |

Helm uninstall retains both PVCs. Namespace, PVC or profile deletion can still destroy data. Database initialization runs only on empty storage. Application roles are non-superusers but retain DDL permissions because the supplied services use `ddl-auto=update`.

## Runtime controls

All workloads run non-root with read-only root filesystems, dropped capabilities, no privilege escalation or API tokens, and bounded resources. Writable data/tmp directories are mounted explicitly. Spring uses health probes; redirect uses TCP probes, which only establish that its port accepts connections.

Services are internal. NetworkPolicies allow specific callers and dependencies. [Gateway routes](gateway.md) provide browser access. Redis/Kafka transport authentication and TLS remain gaps.

Kafka uses `/tmp/kafka-logs` for GC logs so its read-only installation directory is not written. Its advertised broker address is fully qualified for cross-namespace discovery.

## Vendor image review

| Pinned vendor image | HIGH | CRITICAL |
|---|---:|---:|
| PostgreSQL 15.20 Alpine | 25 | 1 |
| Redis 7.4.12 Alpine | 7 | 0 |
| Kafka 4.4.0 | 20 | 1 |
| Keycloak 26.8.3 | 1 | 0 |

The owner accepted these 55 recorded findings for the four exact digests until 14 January 2027, for this local demo. PostgreSQL's affected `gosu` helper is unused by the non-root deployment. These are accepted risks; application CI success does not establish clean vendor images. See [review](evidence/backing-image-review.json) and [exceptions](security-exceptions.md).

## Verification

All seven workloads became Ready, both PVCs were Bound and initialization completed. Twenty-five functional assertions passed: two OIDC logins, ownership isolation, CRUD, redirects, Kafka/statistics and management restrictions. Network and database-role isolation passed; Helm corrected a changed ConfigMap. Both PVCs survived failed first starts.

All 23 Java/Go implementation and supplied test files matched baseline hashes. [Deployment evidence](evidence/application-deployment.json).

```bash
kubectl --context=swisscom-assessment -n robb-quokka-prod get helmrelease,pods,pvc,services
kubectl --context=swisscom-assessment -n flux-system get kustomizations
```
