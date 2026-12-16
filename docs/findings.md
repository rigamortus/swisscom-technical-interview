# Findings

Initial review: 15 December 2026. Priorities reflect the local deployment; no exploit is claimed from a dependency version alone. See [security fixes](security-fixes.md) for remediation and [exceptions](security-exceptions.md) for accepted risks.

## Addressed or contained

| Finding | Current treatment |
|---|---|
| Embedded credentials | Defaults removed; generated runtime values; exact historical findings recorded |
| Privileged statistics container / Docker socket | Removed; non-root restricted containers |
| Java debugger | Removed from image startup and published ports |
| Management disclosure / statistics shutdown | Configuration restricted; inaccessible sensitive endpoints verified |
| Identity defaults | Dedicated realm, generated passwords, exact callback, password grants disabled |
| Old dependencies/toolchains | Updated and scanned; two Spring MVC CVEs remain excepted |
| Shared database role | Separate databases/non-superuser roles; cross-database access rejection verified |
| Public diagnostics | Gateway exposes only required paths; profiling/Actuator negative checks passed |

## Open

| Priority | Finding | Follow-up |
|---|---|---|
| High | CSRF disabled with session authentication | Restore protection and test mutations |
| High | Go profiling remains registered in application code | Remove or isolate handler; gateway currently blocks it |
| Medium | Inconsistent URL validation and unchecked redirect IDs | Validate schemes/IDs on create and update |
| Medium | Redis client lacks authentication; Kafka uses PLAINTEXT | Add application support and transport authentication/TLS |
| Medium | Automatic schema updates and runtime DDL privileges | Versioned migrations, schema validation and split runtime roles |
| Medium | Sensitive URL logging | Redact application logs and restrict access |
| Reliability | HTTP/Kafka calls lack bounded deadlines | Define timeouts and redirect/event-loss behavior |
| Consistency | Cached redirect survives update/delete; replay may duplicate counts | Define invalidation and duplicate-handling semantics |
| Observability | No application Prometheus instrumentation or redirect health endpoint | Add application signals; use current gateway/exporter probes meanwhile |

Application-owner work covers these logic changes and framework migration. Platform work covers deployment isolation, gates, access, monitoring and recovery. Network restrictions do not fix CSRF, encrypt traffic or guarantee exactly-once counts.

Baseline runtime reproduced stale redirects and unauthenticated management/profiling exposure. [Baseline evidence](baseline.md). Commons Text was used for escaping; no vulnerable interpolation path was demonstrated. The packaged Log4j artifacts were 2.x, not the commented 1.2.17.
