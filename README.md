# URL Shortener — DevSecOps assessment

This repository contains the supplied URL-shortener application and the design for an interview-scale DevSecOps implementation. See [assignment.md](assignment.md) for the full brief and the [original README](docs/original-readme.md) for the supplied architecture and Compose instructions.

**Status:** baseline builds, supplied tests, and an isolated runtime smoke check are complete (see [baseline evidence](docs/baseline.md)); the isolated Minikube/Calico profile, local Helm/Flux tools, and eight network-policy assertions are also complete. Flux Git synchronization, foundation reconciliation, and ConfigMap drift correction have passed; GitHub Actions has executed all three builds/scans and generated SBOMs; security gates correctly block image publication on the supplied baseline; application deployment, routing, monitoring, and recovery demonstrations remain pending. Targeted [dependency and security fixes](docs/security-fixes.md) now pass local build/runtime checks; the four Spring MVC image findings have a [temporary, exact-package CVE exception](docs/security-exceptions.md), the two Flux RBAC checks have a generated-manifest-only exception, and only the seven original historical sample-credential fingerprints are excluded. New findings remain blocking. See [CI controls](docs/ci.md). See [platform setup](docs/platform.md). This document describes the intended solution, not controls already verified to work.

## Scope

Implement the DevOps delivery and operating model around the supplied applications: Minikube, Helm/Flux, routing, CI security gates, deployment configuration, runtime hardening, observability, and backup/recovery. The public source and GitOps repository is [rigamortus/swisscom-technical-interview](https://github.com/rigamortus/swisscom-technical-interview). Local Git is initialized. The platform bootstrap artifacts, supplied source, and CI controls are published, excluding `.env` and generated files. Targeted dependency and security remediation is described in [security fixes](docs/security-fixes.md).

Preserve Java and Go application logic and the supplied test code. Implement the agreed dependency upgrades, credential removal, configuration hardening, and container security fixes. Record remaining application vulnerabilities and reliability gaps with severity, mitigation, and release disposition. Changes to application logic require separate agreement.

Use required runtime variables for credentials and Kubernetes Secrets for the planned cluster deployment. Container images run as a non-root user, omit the debugger and embedded credentials, and use updated build/runtime dependencies. Builds and scans verify these changes before release. See [the changes and local secret setup](docs/security-fixes.md).

## Agreed design decisions

| Decision | Rationale and boundary |
|---|---|
| Use the existing local Minikube installation | Demonstrate Kubernetes delivery and operations without buying cloud infrastructure. Inspect the existing driver, resources, storage, and networking before configuring the environment. |
| Adopt GitOps (option 3) | Keep desired deployment state in Git, promote releases through reviewed changes, and use a controller to reconcile the cluster. I use Flux with `HelmRelease` to reconcile the Helm deployment. |
| Use Helm and scripts | Helm describes workloads and environment configuration; scripts make bootstrap, verification, backup, and teardown repeatable. Terraform is unnecessary unless we introduce infrastructure that needs provisioning. |
| Route traffic with Traefik OSS and Kubernetes Gateway API | Install Traefik through Helm and manage routing through GitOps. Use standard Gateway API resources, explicit local hostnames, and HTTP for the isolated demo; keep internal APIs and management endpoints off the public routes. |
| Keep the demonstration small | One local cluster with single-instance backing services. Extra application replicas may demonstrate rolling updates; they do not establish host-level availability. |
| Run dependencies locally | PostgreSQL, Redis, Kafka, and Keycloak remain real services. No paid managed services are required. |
| Use rolling application deployments | Readiness checks and smoke tests validate a release. Rollback restores a previously validated image and configuration through Git. Database changes need a separate compatibility and recovery plan. |
| Start with Prometheus, Grafana, and container logs | Demonstrate useful indicators, dashboards, alerts, and diagnosis. Add tracing only if it answers a concrete diagnostic need. |
| Keep credentials out of version control | Generate local credentials and provision them outside Git. Manifests reference secrets without containing their values; an out-of-band bootstrap script creates the Kubernetes Secrets. |
| Document the production gap | Explain resilient stateful services, external secrets, off-host backups, TLS, identity, capacity, and recovery requirements without building an expensive production estate. |

The objective is a reproducible demonstration of engineering judgement across the full lifecycle. The local deployment must not be presented as a highly available production environment.

## Target architecture

```mermaid
flowchart LR
    User[Browser / demo client] --> Edge[Local application entry point]
    Edge --> KC[Keycloak: OIDC login]
    Edge --> Shortener[Shortener: authenticated administration]
    Edge --> Redirect[Redirect: public link endpoint]
    Redirect --> Redis[Redis: URL cache]
    Redirect -->|Internal URL lookup| Shortener
    Redirect -->|Hit event| Kafka[Kafka]
    Shortener --> PG[PostgreSQL]
    KC -->|Separate database and role| PG
    Kafka --> Statistics[Statistics]
    Statistics --> PG
    Operator[Operator / demo verification] --> Statistics
```

All components run locally in Minikube. Application and dependency resources use namespace `robb-quokka-prod`, following the supplied repository convention; the name does not imply a real production environment. Controller and monitoring namespaces will be defined during implementation.

Only required browser-facing routes should be exposed. URL lookup, databases, Redis, Kafka, management endpoints, and statistics verification should remain internal or accessible through deliberate operator access. Traefik OSS with Kubernetes Gateway API is the selected routing implementation. Use HTTP only for the isolated local demo; production requires TLS. HTTP is a documented local security exception.

### Selected routing design

Install a pinned Traefik Helm chart with its Gateway API provider enabled. Manage the compatible Gateway API CRDs before the controller and routes, with explicit GitOps dependency ordering. Use one `GatewayClass`, one HTTP `Gateway`, and `HTTPRoute` resources. Flux reconciles the controller release and routing resources. See [Traefik's Kubernetes setup](https://doc.traefik.io/traefik/setup/kubernetes/).

| Host and path | Destination and boundary |
|---|---|
| `shortener.test/admin` and `/admin/…` | Shortener; authentication remains in the supplied application. Disabled CSRF is an open application finding, not a control claimed by the gateway. |
| `shortener.test/oauth2/…` and `/login/…` | Shortener; login initiation and OIDC callback |
| `shortener.test/r/…` | Redirect service; preserve the original request path |
| `auth.shortener.test/auth/realms/shortener` and `/auth/resources` (segment-based `PathPrefix` matches) | Keycloak application-realm login endpoints and static assets; preserve the `/auth` context path |
| Statistics, metrics, Grafana, and Traefik dashboard | No browser-facing route; use deliberate operator port-forward access where needed |

Use explicit path matches rather than a catch-all application route. Unmatched paths return 404. Keep `/retrieve` and Actuator off the gateway. Expose only the Keycloak prefixes listed above: do not create a route for `/auth`, `/auth/admin`, or the `master` realm. Requests to those unmatched paths return 404 without a deny middleware or placeholder backend. Perform administrative bootstrap through internal access. Verify these exclusions alongside the normal login flow; the application realm is named `shortener`. Restrict which namespaces and routes can attach to the Gateway.

Resolve the two hostnames on the laptop to the gateway address. Use a driver-appropriate access method, with `minikube tunnel` for a LoadBalancer service where required. Keep ordinary Kubernetes service DNS for backchannel traffic; no CoreDNS edits or pod host aliases are planned. Set `KEYCLOAK_PUBLIC_URL=auth.shortener.test` for browser authorization and `KEYCLOAK_URL=keycloak:8080` for token, user-info, and JWK requests, using the existing split configuration. These variables currently accept host/port values because the application prepends `http://`. Override all four Spring OAuth provider endpoint properties through deployment configuration to use the application realm `shortener`, leaving the supplied property file unchanged. Changing only `KEYCLOAK_URL` cannot change the hardcoded realm. Verify external configuration precedence during the login smoke test. Configure Keycloak with a fixed public frontend URL and version-appropriate backchannel/proxy settings so internal requests retain the expected public issuer. For hostname v2, use `KC_HOSTNAME=http://auth.shortener.test/auth`; enable `KC_HOSTNAME_BACKCHANNEL_DYNAMIC=true` only where needed for the selected version and flow. The supplied `KC_HOSTNAME_URL` belongs to older hostname configuration and must not be copied blindly into an upgraded deployment. See [Keycloak hostname configuration](https://www.keycloak.org/server/hostname). Verify login, callback, token exchange, redirect routing, and denied internal paths before treating routing as complete.

This selects the controller, API, hostnames, and route boundaries. Exact chart/CRD versions and laptop access configuration remain preflight checks. Gateway API adds a small number of resources but keeps routing declarative and separates gateway operation from application routes.

| Component | Supplied implementation | Responsibility |
|---|---|---|
| Shortener | Java 17 / Spring Boot | Owner-scoped link administration and internal URL lookup |
| Redirect | Go | Public redirects, Redis caching, and Kafka event publication |
| Statistics | Java 17 / Spring Boot | Consume hit events, persist counters, and expose counts |
| PostgreSQL | Shared backing service | Application records and counters |
| Redis | Backing service | Rebuildable URL cache |
| Kafka | Backing service | Hit-event transport and bounded replay |
| Keycloak | Identity service | OIDC login; planned separate database and role in the local PostgreSQL instance |

API references: [shortener](shortener-service-main/src/main/resources/static/shortner-openapi.yaml), [redirect](redirect-service-main/redirect-openapi.yaml), and [statistics](statistics-service-main/src/main/resources/static/statistics-openapi.yaml).

## Delivery and release design

```text
Source change / pull request
  -> tests and secret, dependency, image, and configuration checks
  -> build images, generate SBOMs, publish immutable image references
  -> reviewed Git change promotes those image references
  -> GitOps controller reconciles Minikube
  -> readiness, rollout checks, and end-to-end smoke verification
  -> retain release evidence, or revert the release change in Git
```

Build once and promote the same artifacts; do not rebuild during deployment. Keep release image digests and deployment configuration traceable to their source revision. One local target is sufficient: demonstrate promotion as a reviewed release change without claiming separate staging and production environments.

CI validates and publishes artifacts. The GitOps controller applies desired state, avoiding routine CI access to the cluster. Local scripts bootstrap the controller and prerequisites before GitOps can take over. I use GitHub Actions and GHCR; repository visibility, authentication, and account allowances must be verified before use. The cluster needs outbound access to Git and the registry, with no inbound CI connection to the laptop. Give the controller read-only repository access; provision private image-pull credentials separately when required.

Security gates must distinguish blocking findings, warnings, and explicit exceptions. Exceptions need a reason, owner, expiry, and follow-up. Block new confirmed secrets, dangerous deployment privileges, and findings above the documented severity threshold without an approved exception. Supplied baseline defects must remain visible: a narrowly scoped local-demo exception does not make an application production-ready. Never suppress the entire supplied source tree or all baseline vulnerabilities just to obtain a passing pipeline. Native Gitleaks and Trivy exit codes enforce the current thresholds: detected secrets and HIGH/CRITICAL findings block publication. Exception review uses the tools' native ignore features and a documented review process; there is no custom security-gate engine.

For rollback, revert the release change in Git and verify reconciliation and service behaviour. A manual cluster rollback can be overwritten by the controller; emergency intervention must account for reconciliation and restore Git as the source of truth. Application rollback does not reverse database migrations or lost data.

## Security controls and application findings

Initial inspection found the following issues. This is a preliminary review, not a completed vulnerability assessment. Deployment mitigations reduce exposure; application defects remain open until the application owner remediates and validates them.

| Finding | DevOps control or mitigation | Application-owner follow-up / remaining risk |
|---|---|---|
| Embedded database and OIDC credentials | Supply new deployment credentials from Secrets; scan source and images and record the embedded values as findings | Remove defaults and image-baked credentials. Runtime overrides do not erase them from source or image layers. |
| Remote Java debugger exposed | Override the container launch command to omit JDWP, omit the port from Services, and restrict pod traffic; verify the listener is absent | Remove debugger startup options from the supplied image definition as a separately agreed packaging change |
| Privileged statistics container with Docker socket access | Deploy without privilege or socket mounts; apply restrictive security contexts | Verify application compatibility with restricted execution |
| Broad management exposure and configuration-value disclosure | Override Spring management settings to expose only existing required health endpoints; restrict network access and provide no gateway route | Confirm effective exposure with negative tests; do not assume unavailable metrics exist |
| CSRF disabled alongside session authentication | Restrict the demo to trusted local access and record the risk and release disposition | Application owner restores CSRF protection and tests authenticated operations; network isolation does not fix CSRF |
| Mutable image tags and old dependency/toolchain declarations | Scan resolved dependencies/images, pin promoted image digests, and record build compatibility blockers | Application owner updates dependencies; Dockerfile/toolchain changes need separate agreement |
| Development identity defaults and weak credentials | Configure a dedicated realm, generated credentials, exact callback URLs, and no unused direct grants through platform-managed bootstrap configuration | Verify compatibility using deployment overrides rather than source edits |
| Statistics shutdown enabled, no application authentication | Disable shutdown through external Spring configuration; keep statistics and management endpoints internal | Authentication remains an application enhancement if the API is later exposed |
| Detailed statistics errors | Disable stack-trace, message, and exception responses through deployment configuration and verify responses | Application owner addresses any remaining disclosure or sensitive logging |
| Commons Text 1.9 | Scan the resolved dependency tree, assess reachability, and block promotion or record a narrow exception | Application owner updates or removes the dependency |
| Incomplete URL and redirect-ID validation | Record severity, regression scenarios, and release disposition | Application owner validates create/update URLs and redirect IDs; routing is not a substitute |
| Redis lacks authentication support in the supplied client configuration | Keep Redis internal and permit only required clients using verified network policy | Application owner adds credential support before Redis authentication can be enabled end to end |
| Shared database role and automatic schema updates | Override connection credentials per service and restrict each role to its own database; retain permissions required by current startup behaviour | Application owner introduces versioned migrations and runtime schema validation, then removes runtime DDL privileges |

Commons Text 1.9 falls within the affected range for CVE-2022-42889, but the inspected application uses `StringEscapeUtils`, not the vulnerable `StringSubstitutor` interpolation API. Do not claim a demonstrated remote-code-execution path from the dependency version alone. The Log4j 1.2.17 comment is not supported by the supplied POM; verify the resolved dependency tree before concluding whether a library is present. See [Apache's advisory explanation](https://blogsarchive.apache.org/security/entry/cve-2022-42889).

Assess source, dependency manifests, built images, and rendered deployment configuration. Harden containers with non-root execution, reduced capabilities, resource requests/limits, and read-only filesystems where compatible. Use scoped database roles compatible with existing application startup and restrict service-to-service traffic. No application dependency upgrades, logging changes, or source fixes are implied by these controls.

NetworkPolicy is only a demonstrated control if the selected Minikube networking actually enforces it. Verify enforcement with allowed and denied connection tests.

## Operations, maintenance, and recovery

| Area | Planned implementation and evidence |
|---|---|
| Health | Verify and use existing Spring Actuator health/probe endpoints through external configuration. Use a TCP startup/readiness check for redirect and external HTTP checks for useful behaviour; omit dependency-sensitive liveness checks. Demonstrate a failed rollout, and document the weaker signal provided by TCP checks. |
| Observability | Use Traefik request metrics and external synthetic checks for redirect latency/errors/availability; collect Kubernetes resource and deployment metrics. Use a Kafka exporter for committed-offset lag. Build a small dashboard and actionable alerts; application-level metrics and traces remain gaps. |
| Diagnosis | Container logs and a documented path from alert to failing service/dependency. Restrict log access and use dummy URLs in the demo; record sensitive application logging as a finding rather than claiming source-level redaction. |
| Routine maintenance | Schedule scans and platform image/configuration refreshes; raise application dependency update work for the application owner. Validate and promote reviewed artifacts with release evidence. |
| Hotfix | Expedite reviewed platform changes or intake an application-owner hotfix artifact, retaining essential tests/scans, approval before promotion, smoke checks, rollback, and follow-up. |
| PostgreSQL | Persistent storage, repeatable backup and tested restoration; record measured recovery time and the recoverable backup point |
| Redis | Treat as rebuildable cache; demonstrate behaviour when unavailable and assess stale entries after link changes |
| Kafka and statistics | Define retention, failure handling, replay and duplicate-counting limits; do not claim exactly-once processing |
| Keycloak | Persist and recover required identity state; a realm export alone must not be assumed to replace a full recovery procedure |
| Ownership | Identify the operator responsible for alerts, triage, escalation, recovery, and tracking corrective work |

Backups used for the demo must survive deletion of the cluster. Local copies demonstrate restoration, but do not protect against loss of the host. Stateful services will have explicit retention and deletion behaviour; teardown must distinguish removing workloads from destroying data.

Use a separate Keycloak database and non-superuser role in the same local PostgreSQL instance. Back up each application database and the Keycloak database with `pg_dump`; recreate required roles/grants declaratively or preserve globals separately. A single `pg_dump` does not cover multiple databases or cluster roles. Coordinate writes during the demo backup, and verify login, ownership, links, and counters after restoration. This shares one database failure domain intentionally. See [PostgreSQL backup documentation](https://www.postgresql.org/docs/15/app-pg-dumpall.html).

Application reliability also needs review: redirect event publication currently happens synchronously without a request deadline, cache invalidation needs investigation, and statistics replay needs a defined duplicate-handling policy. Infrastructure alone cannot resolve these behaviours.

## Implementation sequence

1. **Establish the baseline:** inspect Minikube, run the supplied application, verify login/create/redirect/statistics behaviour, and record security and reliability findings.
2. **Harden and automate:** implement platform mitigations, document application findings and exceptions, validate the supplied build path, and implement Helm configuration, bootstrap scripts, CI gates, and GitOps reconciliation. Resolve packaging blockers through separately agreed changes.
3. **Prove operations:** add infrastructure/edge observability and external probes, then demonstrate a failed release, dependency failure, rollback to a previous application artifact, and database restoration. Record behaviour limited by the unchanged applications.
4. **Prepare the walkthrough:** complete decision records, runbooks, requirement-to-artifact references, and a concise demo script with saved evidence as a fallback.

Each requirement should point to an implemented artifact, recorded demonstration, or explicit design-only limitation. Do not describe a proposed control as verified until it has been exercised.

## Implementation choices

I selected the following stack to keep delivery reproducible and the local environment small. Baseline checks will verify compatible versions, account access, and available resources before deployment.

| Area | Default and constraint |
|---|---|
| GitOps | Flux with `HelmRelease`; fits the Helm approach without requiring a dashboard. [Flux documentation](https://fluxcd.io/flux/components/helm/helmreleases/) |
| CI and registry | GitHub Actions and GHCR; publish immutable image digests, pin third-party actions, and restrict publishing credentials to trusted runs. [GitHub documentation](https://docs.github.com/en/actions/tutorials/publish-packages/publish-docker-images) |
| Network policy | Calico for a dedicated Minikube profile if the existing cluster cannot enforce policies. Use an isolated assessment profile when a different CNI is needed, preserving existing local workloads. [Minikube documentation](https://minikube.sigs.k8s.io/docs/handbook/network_policy/) |
| Scanning | Gitleaks for repository secrets; Trivy for dependency/image vulnerabilities, configuration checks, and SBOMs. Scan resolved Java dependencies and the final images, not just manifest declarations. [Trivy documentation](https://trivy.dev/docs/dev/guide/scanner/misconfiguration/) |
| Local secrets | Idempotent out-of-band bootstrap script creates Kubernetes Secrets. Preserve existing credentials on rerun; rotation must update consumers and backing services together. Kubernetes Secrets are not an external secret store. |
| Local access | Traefik OSS with Gateway API, `shortener.test` and `auth.shortener.test`, isolated HTTP, and operator port-forward access for internal tools. Verify browser and pod DNS/OIDC behaviour. Community ingress-nginx is excluded. See the selected routing design above. |
| Identity storage | Separate Keycloak database/role on the local PostgreSQL instance; dedicated application realm; tested recovery alongside application data |

Start resource planning around 4 CPUs and 8 GiB allocated to Minikube if the host can spare it. This is a planning estimate, not a measured minimum. Set JVM heap caps, pod requests/limits, and bounded Prometheus retention, then measure the complete stack. Keep the existing driver if suitable. No cloud services or paid account upgrades are needed for the planned demonstration.

Keep namespace `robb-quokka-prod` because the supplied raw README states that convention. Cluster-scoped resources cannot have a namespace; system components retain appropriate namespaces.

Still to validate: account access and allowances, exact tool/image/chart/CRD versions, driver-specific gateway access and hostname resolution, resource budget, storage behaviour, supplied build/runtime compatibility, and backup retention. Routing product, API, and hostnames are selected. These remaining items are implementation checks rather than reasons to add more platforms.

## Application findings and recommended remediation

These recommendations belong to the application owner and are outside the current implementation scope:

- Restore CSRF protection and validate URL schemes and IDs consistently, with security regression tests.
- Add bounded HTTP/Kafka calls and server timeouts, then define the redirect-availability versus event-durability policy.
- Add redirect health/readiness endpoints and application metrics; add the Java Prometheus registry if application metrics are required. The DevOps demo uses existing endpoints, external probes, exporters, and gateway metrics instead.
- Replace `ddl-auto=update` with versioned migrations and runtime schema validation; separate migration and runtime privileges when that application change is delivered. Flyway integration is a recommendation, not an assessment implementation dependency.
- Plan a supported major Spring upgrade for vulnerabilities without a compatible 3.x fix. Targeted dependency upgrades and embedded credential removal are covered by the agreed security fixes; sensitive application logging remains follow-up work.
- Address cache invalidation and statistics replay/duplicate semantics. Document the existing limits without claiming exactly-once processing.

The Go Dockerfile uses Go 1.17 while `go.mod` declares Go 1.23. The baseline builder and final image both built successfully without edits; record the mismatch as a toolchain maintenance finding, not a demonstrated build blocker. A compatible builder and hardened Java packaging are proposed packaging changes, to be agreed before editing supplied Dockerfiles. Until then, preserve the supplied build inputs and clearly identify which builds can and cannot complete.

Known application risks may block a production release even when the platform controls work. For a trusted local demonstration, document any explicit exception, its compensating controls, owner, expiry, and required remediation. Lack of a source fix must never be reported as a resolved finding.

## Responsibility boundaries

| Owner | Scope |
|---|---|
| Application owner (follow-up) | API/authentication behaviour, source fixes, dependency upgrades, input validation, timeouts, event semantics, application metrics, and compatible schema migrations |
| Platform / DevSecOps (assessment implementation) | CI gates and artifact intake, Helm/GitOps, deployment configuration, runtime isolation, credentials delivery, routing/networking, external monitoring, backup automation, and release/recovery runbooks. Supplied Dockerfile changes require separate agreement. |
| External / managed services | None required locally; a future production provider operates contracted infrastructure, while the team still owns access configuration, recovery validation, and service objectives |

The assessment implementation covers the platform role; application remediation is recorded as follow-up work for its owner. A production runbook must identify actual responders and escalation contacts rather than assuming a staffed team exists for the demo.

## Demonstration acceptance targets

These are proposed test targets, not measured results or production guarantees:

| Scenario | Acceptance target |
|---|---|
| Healthy redirects | At least 99% of valid-link requests return the expected redirect and location; p95 response latency below 500 ms over five minutes at 5 requests/second on the recorded local configuration |
| Failed release | Detect failed readiness/rollout and restore the previous Git release within five minutes of starting recovery |
| Database recovery | Restore application and identity data and pass smoke checks within 15 minutes of starting the documented recovery procedure |
| Backup freshness | During a powered-on demo session, take backups at least hourly; target RPO at most one hour, with a fresh backup before destructive recovery exercises |

Record observed results and environment details. Single-node downtime, laptop sleep, and untested load ranges remain explicit limitations. These short tests do not establish a monthly availability SLO. Define production SLOs and recovery objectives from business needs separately.

After an incident or failed exercise, record the symptom, impact, cause, and corrective action. Feed confirmed failure modes into deployment smoke checks, platform tests, or CI gates; raise source-level regression work for the application owner. Revise alerts/dashboards and runbooks, assign follow-up ownership, and repeat the affected exercise to verify the improvement.

Repository hygiene work will remove Windows `:Zone.Identifier` metadata files; they are not application inputs. Ignore them in version control. Preserve the supplied source and assessment documents.

## Current local execution

See the [baseline assessment](docs/baseline.md) and [initial findings register](docs/findings.md) for verified environment/build results and open risks. Baseline verification uses temporary copies and a separate local Compose project; application source and supplied configuration are unchanged.

For the isolated Kubernetes profile, tool installation, policy tests, and Flux bootstrap, see [platform.md](docs/platform.md). The [CI workflow and release gates](docs/ci.md) use native scanner exit codes. The simplified workflow has been verified on GitHub: builds, scans, and SBOM generation succeeded, while native security checks blocked publication of the supplied baseline. All build/scan steps passed; source and image findings blocked the publishing job. Temporary, scoped Spring CVE and generated-Flux RBAC exceptions are documented in [security-exceptions.md](docs/security-exceptions.md); only seven original sample-credential fingerprints are excluded, with new findings still blocking. The application chart, Traefik routing, monitoring, and recovery exercises remain pending. For the supplied Compose baseline, see the [original setup and smoke-test instructions](docs/original-readme.md#running-locally). That baseline contains insecure settings identified above and is not the final deployment configuration. Run its commands from the repository root.

The assessment permits AI assistance during take-home preparation. The interview explanation and demonstration must be performed without real-time AI assistance; every submitted decision and artifact should be understood and defensible.
