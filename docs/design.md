# Design and operating plan

## Architecture

```mermaid
flowchart LR
    Browser --> Traefik
    Traefik --> Keycloak
    Traefik --> Shortener
    Traefik --> Redirect
    Shortener --> PostgreSQL
    Keycloak --> PostgreSQL
    Redirect --> Redis
    Redirect -->|URL lookup| Shortener
    Redirect -->|Hit event| Kafka
    Kafka --> Statistics
    Statistics --> PostgreSQL
```

Shortener manages each user's links. Redirect serves public links. Statistics counts hits from Kafka. There is no separate frontend: `/admin` returns JSON.

## Design choices

| Choice | Reason |
|---|---|
| Dedicated Minikube profile, Calico, 4 CPUs / 8 GiB | Keep costs at zero and demonstrate enforced NetworkPolicies without replacing the existing profile |
| Helm and Flux | Keep deployment settings in Git and reconcile changes automatically |
| GitHub Actions and GHCR | Build, test, scan and publish images; CI needs no access to the laptop |
| Traefik and Gateway API | Expose only the required application and login paths |
| Prometheus, Grafana and exporters | Monitor behavior and resources without changing application logic |
| Single-instance backing services | Keep the local demo small; no high-availability claim |
| Generated Kubernetes Secrets | Keep runtime credentials out of Git |

Application resources use `robb-quokka-prod`; the name is a supplied convention. Traefik uses `traefik`, monitoring uses `monitoring`. Java/Go logic and supplied tests are unchanged; dependency, credential, configuration and container fixes are documented in [security fixes](security-fixes.md).

## Delivery and operations

```text
Push / pull request → validate → test/build → scan → publish scanned images
Reviewed image-digest change in Git → Flux → Helm rollout → smoke checks
```

Use rolling deployments. Roll back by reverting the release change in Git, then check reconciliation and application behavior. Image rollback cannot reverse database changes. The [rollback exercise](releases.md) passed functional checks; full Helm recovery took 6 min 15 sec, exceeding the five-minute target.

For maintenance, rescan dependencies and refresh pinned images/tools through reviewed changes. For an urgent fix, keep tests and security gates, promote the scanned digest, verify the rollout, and revert if needed. Record the cause and add a check for the failure.

For incidents, inspect the alert, pod readiness/events/logs, then the affected dependency. The repository owner operates this demo; application logic fixes remain application-owner work.

Backup/restore is planned: dump the shortener, statistics and Keycloak databases; preserve roles and credentials; keep backups outside the cluster. Redis is rebuildable. Kafka replay and duplicate-count handling need separate validation. Local backups do not protect against host loss.

| Pending demonstration | Target, not a measured result |
|---|---|
| Redirect load | ≥99% correct responses; p95 <500 ms over five minutes at 5 requests/second |
| Database recovery | Restore data and pass smoke checks within 15 minutes |
| Backup freshness | Hourly while the demo runs; take a fresh backup before recovery tests |
