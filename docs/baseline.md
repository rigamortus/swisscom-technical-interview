# Baseline assessment

Date: 15 December 2026. Scope: inspect the supplied system, assess local readiness, and attempt its existing build/test path without modifying application source, dependency manifests, tests, Dockerfiles, or Compose configuration.

## Environment verified

| Item | Observed result |
|---|---|
| Host | Linux amd64 under WSL2; approximately 15 GiB RAM and 14 logical CPUs visible |
| Minikube | v1.38.1; existing profile `minikube`, Docker driver/runtime |
| Kubernetes | v1.35.1; one Ready control-plane node; only system pods running |
| Cluster networking | CNI configuration uses bridge, host-local IPAM, portmap, and firewall plugins; no NetworkPolicy controller identified |
| Storage | Default `standard` hostpath StorageClass; reclaim policy `Delete`, immediate binding, no expansion; no PVCs present |
| Docker | Host client/server 29.4.3; Compose v5.1.3 |
| Local delivery/build tools | GitHub CLI present; Helm, Flux, Java, Maven, and Go not found on PATH |
| GitHub | `rigamortus/swisscom-technical-interview` created and verified public; no project files pushed during this baseline |
| Local Git checkout | `git status` reports this directory is not a Git repository; local Git setup is still required |

The existing profile and its workloads have not been changed. A separate assessment profile with Calico is the planned route to demonstrable NetworkPolicy enforcement. Begin resource planning with 4 CPUs and 8 GiB for that profile, then measure the deployed stack; the current node reports the host's available resources rather than this proposed assessment budget.

Hostpath persistence is local to the node. Its availability does not establish backup protection, portability, or recovery after cluster deletion. Test backup/restore separately before claiming recovery capability.

## Build and test results

| Check | Result |
|---|---|
| Compose configuration parsing | Passed |
| Shortener `mvn verify` | Passed; 9 tests, no failures/errors/skips; JAR packaged |
| Statistics `mvn verify` | Passed; JAR packaged, but no tests exist to run |
| Supplied redirect Dockerfile builder stage | Passed without edits; `go version` inside the resulting builder reports `go1.17.13 linux/amd64` |
| Full runtime smoke test | Passed; 18 assertions across OIDC login, owner isolation, link CRUD, redirect, and Kafka/statistics flow |

The Go builder version differs from `go.mod` (1.17 versus declared 1.23), but this build actually succeeds. The mismatch is a maintenance/reproducibility finding, not a demonstrated build blocker. No toolchain or source substitution was needed. Both Maven wrapper files have mode 0644, so the README's direct `./mvnw` command would need executable permission; `sh ./mvnw` avoids that permission issue without editing file contents.

`docker compose config --quiet` passed. This validates Compose configuration parsing; it does not demonstrate service startup or end-to-end functionality.

The Java services are tested using `maven:3.9.9-eclipse-temurin-17`, with Maven 3.9.9 and Java 17. This replaces missing host tools for the verification only; the bundled Maven wrapper selects 3.9.4. A passing containerized build is not evidence that the wrapper path has been exercised.

Builds run against temporary source copies with separate Maven cache/output. Containers use a non-root UID, dropped capabilities, no Docker socket, and CPU/memory bounds. The runtime test uses a separate `assessment-baseline` Compose project derived in a temporary directory. It does not deploy into or modify Minikube. The supplied Compose file remains unchanged.

Build evidence and resolved Java library names are recorded in [evidence/baseline-builds.json](evidence/baseline-builds.json). Statistics packages Commons Text 1.9. Its resolved Log4j-related artifacts are the 2.20.0 API and SLF4J bridge; no Log4j 1.2.17 JAR was found in the packaged libraries. These observations are not a vulnerability scan.

## Initial security and reliability review

See [findings.md](findings.md) for preliminary findings, ownership, platform mitigations, and release disposition. These are source/configuration observations, not completed dynamic exploit tests or dependency-scan results. A full SCA/image/secret scan remains part of CI implementation.

## Next implementation boundaries

1. Keep the successful supplied builds as baseline evidence; record Go toolchain modernization as a separately agreed packaging proposal, not a prerequisite proven by this run. Application source and dependencies remain unchanged.
2. Install or provide local Helm and Flux, then bootstrap the isolated assessment environment with policy enforcement.
3. Implement CI scans and release dispositions, external configuration overrides, secrets, and GitOps deployment. Generate new deployment credentials; do not reuse supplied values.
4. Exercise login, owner isolation, create/redirect/statistics behaviour, and prohibited-path checks against the deployed stack. These tests are not currently passed or claimed.
5. Add external/gateway monitoring, failure/rollback exercises, and tested backup/restore.

Before uploading material to the public repository, inventory generated files and credentials. Do not publish `.env` files, local authentication state, build caches, or raw logs containing sensitive values. Embedded supplied credentials remain explicit source findings, not real deployment credentials; define their handling in the delivery gates without concealing the findings.

## Runtime test adjustments

The isolated diagnostic Compose configuration deliberately changes deployment settings, not application code:

- Bind browser/API ports to `127.0.0.1`; do not publish PostgreSQL, Redis, Kafka, or the debugger.
- Override the shortener command to omit JDWP; remove statistics privilege and Docker socket access.
- Generate disposable PostgreSQL, OIDC-client, and Keycloak-admin credentials outside the repository and override the supplied defaults consistently.
- Use temporary source copies and isolated project volumes; keep the original realm/login bootstrap and application behaviour for the baseline.
- Bound each container's CPU and memory. Preserve supplied dependency tags for this baseline and record resolved image references after pulling.

These adjustments mean the runtime check is a diagnostic deployment with limited platform mitigations, not an unchanged execution of unsafe Compose settings or the final Kubernetes implementation. The predictable `demo`/`demo2` logins from the supplied bootstrap are confined to this temporary localhost-only test.

## Runtime results and cleanup

The successful smoke run passed 18 assertions. Both `demo` users completed the real Keycloak authorization-code login/callback flow. Each could list only its own links; attempts by the other owner to update/delete a link returned 403. Create/update/delete returned 201/204/204, the public redirect returned 303 with the expected destination, and statistics eventually returned a stored hit counter via Kafka consumption. No external redirect destination was followed.

Two application/diagnostic behaviours were reproduced:

- After updating the URL in PostgreSQL, the redirect still served the old cached destination. After deleting the link, the internal lookup returned 404 but the redirect still returned 303 to the cached destination. These observations confirm the invalidation gap; cache expiry duration was not measured.
- Unauthenticated requests to both Java services' `/actuator/env` and redirect's `/debug/pprof/` returned 200. Only status codes were retained, not management response values. These endpoints require deployment restrictions and application follow-up before production use.

Wait for `keycloak-init` to exit successfully before testing login; a running application container alone does not establish identity-provider readiness. Spring Security may append a saved-request query string when returning to `/admin`; the smoke check validates the final path and authenticated API responses.

Evidence: [runtime checks](evidence/baseline-runtime.json), [builds and resolved libraries](evidence/baseline-builds.json), and [image references](evidence/baseline-images.txt). Application image references identify local baseline images, not images published to a registry.

A single idle snapshot after smoke testing showed approximately 1.23 GiB of aggregate container memory (excluding Minikube, host overhead, image/build cache, monitoring, and Flux). This is not a load test or a minimum cluster-sizing claim. Statistics and shortener were inspected with `privileged=false` and no mounts; the shortener entrypoint was `java -jar /app.jar`.

The temporary Compose containers, network, and project volume have been removed. Generated deployment credential/configuration files were removed after cleanup. Image caches and non-secret temporary build evidence remain locally for reuse; no global Docker prune was run. Minikube still has only its original system pods, and the only running Docker container is the existing Minikube node. All 49 supplied application/build/configuration files still match their pre-baseline SHA-256 hashes.

The baseline step is complete. Kubernetes deployment, policy enforcement tests, CI security scans, backup/restore, load targets, and rollback demonstrations remain future work; none is implied by these smoke results.
