# Security exceptions

Owner: `rigamortus`. Approved for the trusted local interview demo on 15 December 2026. Review by **14 January 2027**. These decisions do not approve production use.

## Accepted risks

| Finding | Scope and reason |
|---|---|
| CVE-2026-47884 and CVE-2026-47890 | Only Maven `org.springframework:spring-webmvc@6.2.19`; listed fix requires a major framework upgrade |
| KSV-0041 | Secret-read permissions only in generated `clusters/assessment/flux-system/gotk-components.yaml` |
| KSV-0046 | Wildcard resource permissions only in that generated Flux manifest |
| Historical sample credentials | Seven exact intake-commit fingerprints in `.gitleaksignore`; current defaults removed and fresh credentials generated |
| 55 vendor-image HIGH/CRITICAL findings | Only the four exact PostgreSQL/Redis/Kafka/Keycloak digests and finding IDs in [backing-image review](evidence/backing-image-review.json) |

Trivy exceptions have native expiry dates in [trivyignore.yaml](../security/trivyignore.yaml). Gitleaks fingerprint expiry requires manual removal. Vendor intake is a manual deployment decision; it does not make those images pass application CI.

Flux's generated binding also grants cluster-admin to Helm/Kustomize controllers. This permission is accepted for the single-operator demo. The two check IDs produce nine findings; their exceptions do not narrow actual RBAC permissions.

Use dummy data, generated credentials, internal Services, scoped NetworkPolicies and restricted containers. PostgreSQL's affected `gosu` helper is unused. These controls reduce exposure but do not repair vulnerabilities. Review permissions and patch/migrate dependencies before expiry or further promotion.

## False positives

- KSV-0109: runtime password-variable references in `charts/shortener/templates/postgres.yaml` and `bootstrap.yaml`; no stored values. Only those paths are excluded until 14 January 2027.
- One exact historical Gitleaks fingerprint: public Gateway API Git revision mistaken for an API key.
- Supplemental credential-literal rule: exact captured value `monitoring-grafana`, a public Secret resource name. Standard detectors remain enabled.

## Enforcement

Full-history scanning and new-secret detection remain enabled. Other packages, CVEs and manifests still block according to [CI policy](ci.md). No source directory or all-unfixed-CVE exclusion is used. Retained analysis keeps accepted findings visible.

Native checks verified that different packages/versions, new CVEs, expired entries and the same Flux checks in application manifests still reject. Exceptions need a finding, exact scope, reason, owner, approval and expiry before scanner configuration changes.
