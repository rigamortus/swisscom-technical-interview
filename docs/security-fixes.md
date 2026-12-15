# Dependency and security fixes

These changes address scanner findings while preserving every Java and Go application file and all supplied test code. Configuration, dependency manifests/lockfiles, Dockerfiles, and identity bootstrap are within the agreed security scope. The original build/runtime results remain in [baseline evidence](baseline.md).

## Changes

- Both Java services use Spring Boot 3.5.16. Its dependency BOM updates Spring, Security, Kafka, PostgreSQL, logging, YAML, and other libraries together. Explicit compatible overrides cover newer Jackson, Tomcat, PostgreSQL, Log4j, and compression-library findings. Statistics also upgrades Commons Text and Commons Lang.
- Redirect builds with Go 1.27.5. Its module/checksums update Kafka and compression dependencies; `go mod tidy` removes the unused Gorilla dependency. No Go application files change.
- Runtime images use pinned base digests, install available OS security updates, and run as UID/GID 10001. Java uses a JRE. The debugger and image-baked credentials are removed. Package upgrades use the live distribution repositories, so the resulting release digest and SBOM identify the exact shipped packages; a base digest alone does not freeze those updates.
- Both Java configurations require the database password; shortener also requires the OIDC client secret. There are no fallback credentials. Only health/info Actuator endpoints are exposed; sensitive values, shutdown, and detailed error responses are disabled. The test profile generates an ephemeral OIDC value with Spring's built-in `random.uuid` property.
- Compose requires generated credentials, removes database/cache/broker host ports, and binds browser/operator ports to localhost. Applications drop Linux capabilities and disable privilege escalation. Statistics loses privileged mode and its Docker socket mount.
- Keycloak bootstrap creates a dedicated `shortener` realm, uses generated user passwords, permits the exact OAuth callback, and disables password grants. Shortener's provider configuration uses that realm. Keycloak's existing local development mode remains a demo limitation.
- Docker build contexts exclude local environment files. Gitleaks still detects credential defaults; its rule now distinguishes Compose's required-variable `:?` syntax from a literal fallback.

## Local credentials

From the repository root:

```bash
bash scripts/create-local-secrets.sh
docker compose config --quiet
```

The script uses OpenSSL to generate independent random values in the root `.env`, with mode `0600`. Git ignores this file; never upload it. The script refuses to overwrite an existing file. Compose reads it automatically and rejects missing or empty required values. The previous `shortener-service-main/.env` is no longer used.

Build the Java JARs before `docker compose up --build` (Java 17 is required):

```bash
(cd shortener-service-main && bash ./mvnw -B -ntp verify)
(cd statistics-service-main && bash ./mvnw -B -ntp verify)
docker compose up --build -d
```

Use the generated `DEMO_PASSWORD` / `DEMO2_PASSWORD` values for `demo` / `demo2`. Keep credentials out of screenshots and command output. These local runtime values are not GitHub build secrets. The planned Kubernetes deployment will create Secrets outside Git and reference their keys from workloads; that application deployment is not implemented yet.

Changing `.env` does not rotate passwords inside an existing PostgreSQL volume or an existing Keycloak client/user. Rotate those explicitly before replacing the file. The bootstrap creates missing identities; it does not overwrite existing credentials. No existing database volume is deleted as part of these fixes.

## Release limits

Spring Boot 3.5 is the final 3.x line and has ended community support. This compatible upgrade is interim remediation, not a fully supported production baseline. Trivy identifies Spring MVC vulnerabilities whose listed fix is in Spring 7; a coordinated major upgrade may require application/test changes and is outside this scope. [Spring support policy](https://github.com/spring-projects/spring-boot/wiki/Supported-Versions), [Boot 3.5.16 release](https://github.com/spring-projects/spring-boot/releases/tag/v3.5.16), [Go releases](https://go.dev/dl/).

Current-file cleanup also leaves old sample credentials in Git history. Fresh local credentials replace them, but the history scanner continues to flag those commits. Generated Flux RBAC still triggers configuration findings. Git history has not been rewritten. A later owner-approved exception covers only seven original sample-credential fingerprints; the two Flux RBAC checks now have a separate, generated-manifest-only demo exception with the same expiry. The later [CVE exception decision](security-exceptions.md) excludes only the two remaining Spring MVC CVEs for the exact package/version, until 14 January 2027. Other release gates remain strict.

CSRF handling, redirect profiling, URL validation, cache invalidation, timeouts, sensitive application logging, and backing-service authentication remain in the [findings register](findings.md). These changes do not claim to resolve them.

## Verification

All three builds passed; all nine supplied Java tests passed. SHA-256 checks confirm that all 23 Java/Go implementation and test-code files match the original baseline. The local runtime check passed 25 assertions covering browser login, owner isolation, CRUD, redirects, Kafka/statistics, and sensitive management endpoints. Password-grant rejection and effective non-root UIDs were also verified.

| Image | Baseline HIGH/CRITICAL | After fixes | Secret matches |
|---|---:|---:|---:|
| shortener | 59 | 2 | 0 |
| statistics | 63 | 2 | 0 |
| redirect | 52 | 0 | 0 |

Both Java images retain `CVE-2026-47884` and `CVE-2026-47890` in Spring MVC 6.2.19; Trivy lists 7.0.9 as the fix. Current tracked files pass Gitleaks with zero findings. Seven historical secret findings and nine critical generated Flux RBAC findings remain in the baseline evidence; later approved, scoped exceptions are listed separately. No HIGH/CRITICAL Dockerfile findings remain. [Hosted CI](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49648348312) subsequently passed validation and builds, with the expected secret-history, configuration, and Java vulnerability gates blocking publication. The later CVE exception is documented separately.

The shortener returns 302 for anonymous requests to removed Actuator endpoints and 403 after login through error handling. Statistics returns 404. The checks require inaccessible endpoints, rather than assuming every framework returns the same status.

Local verification results are recorded in [security-fix evidence](evidence/security-fixes.json). They cover builds, supplied tests, scanner results, secret handling, container settings, and runtime checks. They do not establish Kubernetes deployment or a green hosted release.
