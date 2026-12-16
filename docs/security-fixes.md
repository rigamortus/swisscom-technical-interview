# Dependency and security fixes

Java/Go application logic and supplied tests are unchanged. Fixes cover dependencies, credentials, configuration, images and bootstrap scripts.

## Changes

- Java services use Spring Boot 3.5.16 plus compatible library overrides; statistics also upgrades Commons Text/Lang.
- Redirect uses Go 1.27.5 with updated Kafka/compression dependencies; unused Gorilla is removed.
- Images use pinned base digests, OS updates, non-root UID/GID 10001 and a Java JRE. Debugger and baked credentials are removed. Live package updates mean release digests/SBOMs define the shipped contents.
- Database/OIDC credentials are required runtime variables with no fallback values. Actuator exposes health/info only; shutdown, sensitive values and detailed errors are disabled.
- Compose uses localhost application ports, hides backing-service ports, drops capabilities and removes privileged mode/Docker socket access.
- Keycloak uses a dedicated realm, generated passwords, exact callback and no password grants.
- Docker contexts exclude local environment files. Gitleaks supplements standard rules with credential-literal/fallback detection.

## Local Compose

From the repository root:

```bash
bash scripts/create-local-secrets.sh
docker compose config --quiet
(cd shortener-service-main && bash ./mvnw -B -ntp verify)
(cd statistics-service-main && bash ./mvnw -B -ntp verify)
docker compose up --build -d
```

Java 17 is required for these local build commands. The script creates an ignored `.env` with mode `0600` and refuses to overwrite it. Use its generated demo passwords. For Kubernetes, use [application bootstrap](application.md).

Replacing `.env` or a Secret does not rotate passwords in an existing database or identity store. Update those credentials and consumers together. Do not delete data volumes to rotate credentials.

## Results and remaining risk

| Application image | Baseline HIGH/CRITICAL | After fixes | Secret matches |
|---|---:|---:|---:|
| shortener | 59 | 2 | 0 |
| statistics | 63 | 2 | 0 |
| redirect | 52 | 0 | 0 |

Both Java images retain two Spring MVC 6.2.19 CVEs, with Spring 7 listed as the fix. The compatible upgrade is interim; a supported major framework migration remains application work. See [scoped exceptions](security-exceptions.md).

All builds and nine Java tests passed. All 23 Java/Go implementation/test files matched baseline hashes. Runtime checks passed 25 assertions covering login, ownership, CRUD, redirects, statistics and management restrictions. Current tracked files passed Gitleaks. Old sample credentials remain in Git history under exact fingerprint exceptions.

[Verification evidence](evidence/security-fixes.json). CSRF, profiling code, validation, timeouts, cache invalidation, sensitive logging and transport authentication remain in [findings](findings.md).
