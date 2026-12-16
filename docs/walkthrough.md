# Walkthrough

This explains the work completed so far. The aim was to demonstrate delivery, security and operations on a local cluster without paying for production infrastructure.

## 1. Understand the application

The system has three services:

- **Shortener:** lets logged-in users create and manage their own links.
- **Redirect:** sends visitors from a short link to its destination.
- **Statistics:** counts visits from events sent through Kafka.

PostgreSQL stores links, counts and identity data. Redis caches destinations. Kafka carries visit events. Keycloak handles login.

There is no separate frontend. The `/admin` page returns JSON, so seeing `[]` after login means the account has no links. Creating links requires an authenticated API request.

## 2. Establish the baseline

We built and ran the supplied system before changing it. The shortener's nine tests passed. Statistics and redirect built successfully but had no supplied project tests.

Runtime checks covered login, ownership, link changes, redirects and statistics. They also exposed problems: public diagnostic endpoints, embedded credentials and cached redirects that stayed valid after a link changed or was deleted.

Those results are kept in [baseline evidence](baseline.md), so later improvements can be compared with the starting point.

## 3. Prepare the local cluster

We created a separate Minikube profile called `swisscom-assessment`, preserving the original `minikube` profile. It uses four CPUs and 8 GiB RAM.

Calico supplies NetworkPolicy enforcement: rules controlling which workloads may communicate. Tests proved that blocked connections failed and permitted connections worked.

The start script also corrects two host-specific issues: an unenforced Docker CPU limit and an unreachable DNS upstream inside the assessment node.

## 4. Put deployment settings in Git

We created the public repository `rigamortus/swisscom-technical-interview`.

Helm describes the workloads and their settings. Flux runs inside Minikube, reads the repository and applies those settings. This is GitOps: Git records the desired deployment, and Flux keeps the cluster aligned with it.

We manually changed a harmless ConfigMap and confirmed Flux restored it. This proved reconciliation worked.

## 5. Apply dependency and security fixes

We updated vulnerable dependencies and build/runtime images, removed embedded credential defaults and the Java debugger, and removed privileged execution and Docker socket access.

Runtime credentials are generated outside Git. Containers run as non-root users with reduced permissions. Sensitive management endpoints and detailed error responses are restricted.

Java/Go business logic and supplied test code were preserved. Hash checks confirmed all 23 implementation/test files matched the baseline. [Security fixes](security-fixes.md) lists the changes.

## 6. Build a working CI pipeline

GitHub Actions runs the pipeline remotely; Minikube does not need to be reachable from GitHub.

```text
Validate → test/build → scan → publish approved images
```

Gitleaks checks Git history for secrets. Trivy checks deployment configuration, image vulnerabilities and image secrets. Tests, scanner errors, detected secrets and HIGH/CRITICAL findings without an exception block publication.

Successful builds publish the already-scanned images to GHCR, GitHub's container registry. They also produce scan reports and an SBOM: an inventory of packaged software.

Deployments reference image digests, which identify exact image contents. Publishing an image does not deploy it; a separate Git change selects the digest for Flux.

Repeated Maven wrapper downloads hit rate limits. Verification now uses a pinned Maven/JDK container with a writable cache. Gate decisions use standard scanner commands.

## 7. Record the remaining security risks

Some findings were accepted temporarily for this local demo:

- Two Spring MVC CVEs for an exact package/version, pending a major framework upgrade.
- Broad permissions in the generated Flux installation.
- Seven exact historical sample-credential findings, after replacing current credentials.
- Fifty-five findings in four exact backing-service image digests.

Review is due by **14 January 2027**. Trivy enforces its exception dates; historical Gitleaks fingerprints need manual review/removal. False positives are documented separately.

These decisions do not fix vulnerabilities or approve production use. New findings remain subject to the gates. [Exception details](security-exceptions.md).

## 8. Deploy the application with Helm and Flux

The Helm chart deploys all seven workloads in namespace `robb-quokka-prod`. A namespace groups related Kubernetes resources; this name comes from the supplied convention.

Bootstrap scripts generate Kubernetes Secrets without putting their values in Git. Initialization Jobs create the Kafka topic and configure the Keycloak realm and users.

PostgreSQL uses a 2 GiB persistent volume and Kafka a 1 GiB volume. These survive ordinary pod replacement. Redis is a disposable cache. Keycloak stores identity data in PostgreSQL.

Shortener, statistics and Keycloak have separate databases and non-superuser roles. Their current schema-update behavior still requires table-changing permissions. Versioned migrations remain future application work.

## 9. Restrict runtime access

NetworkPolicies block traffic by default, then permit required connections such as redirect → shortener and statistics → PostgreSQL.

Application containers have resource limits, read-only root filesystems, dropped Linux capabilities and no mounted Kubernetes API tokens. Writable data and temporary directories are mounted explicitly.

Java health checks help Kubernetes decide when a pod can receive traffic. Redirect has only a TCP check, which proves its port accepts connections, not that every dependency works.

## 10. Add browser routing and login

Traefik implements the Gateway API routes. A Windows hosts entry maps `shortener.test` and `auth.shortener.test` to localhost. A port-forward connects the browser to Traefik on port 8080.

Only required application and login paths are routed. Internal lookup, statistics, diagnostics, dashboards and Keycloak administration return 404 through the gateway.

Keycloak uses a dedicated realm, generated passwords and an exact login callback. Browser and internal identity URLs are configured separately, without pod DNS overrides.

Twenty-one gateway checks passed, including login, ownership restrictions, redirects and excluded paths. HTTP is used only for trusted local access.

## 11. Add monitoring and alerts

Prometheus collects measurements. Grafana displays them. Alertmanager receives alerts. Exporters supply checks without changing application logic.

The dashboard shows redirect success, ready Deployments, gateway traffic/errors/latency, pod CPU/memory, Kafka consumer lag and container restarts. Java health endpoints are checked internally.

A probe visits `/r/5` every 30 seconds and verifies the expected redirect without following the external destination. These requests increase that link's hit count. Prometheus keeps six hours of history.

Seven alert rules cover failures and warning conditions. We deliberately probed a missing path, confirmed an alert fired and reached Alertmanager, then removed the test and confirmed resolution. Notifications stay local; no email or Slack receiver is configured.

Grafana exceeded its original memory limit and restarted, breaking its port-forward. Its limit was increased from 256 MiB to 512 MiB. Access and restart instructions are in [monitoring](monitoring.md).

## 12. Prove release and rollback

We promoted a statistics image from a passed CI run and confirmed deployment succeeded. Then we deliberately pointed its readiness probe at a closed port.

The candidate pod remained unready. Helm reported the upgrade failure, while the previous replica stayed Ready. Reverting the exercise commits in Git restored the original image and working probe through Flux.

The statistics deployment recovered in **4 min 13 sec**. Full Helm reconciliation took **6 min 15 sec**, missing the five-minute target. All 199 sampled redirects succeeded, but sampling is not a continuous availability guarantee.

Login and functional checks passed afterwards. Both persistent volumes and existing counters were retained, new hits were processed, and CI passed for the restored configuration. [Rollback evidence](releases.md).

## 13. Operate the demo

Start the existing cluster:

```bash
bash scripts/start-assessment-cluster.sh
```

Run each forward in a separate terminal and leave it open:

```bash
bash scripts/access-gateway.sh
bash scripts/access-monitoring.sh
```

Open http://shortener.test:8080/admin or http://localhost:3000/d/shortener-operations. Password retrieval is documented in [gateway access](gateway.md) and [monitoring](monitoring.md).

For a problem, start with the alert and recent release, inspect pod readiness/events/logs, then check the affected dependency. Revert deployment changes through Git when appropriate. Stop the profile to save resources; deleting it can destroy data.

## 14. What remains

Backup/restore and load demonstrations are still pending. Image rollback does not recover lost data or reverse database changes.

Open application issues include CSRF protection, validation, timeouts, sensitive logging, cache invalidation and duplicate-event handling. Redis/Kafka transport security and stronger controller permissions also need work.

Production would require TLS, supported patched dependencies, resilient services, stronger secret management, off-host backups and tested recovery objectives. The current single-node demo demonstrates the delivery and operating approach without claiming those guarantees.
