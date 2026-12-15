# Temporary security exceptions

Approved on 15 December 2026 by the repository owner (`rigamortus`), who requested exclusion of the outstanding CVEs and subsequently accepted the recommendation to exclude the two checks only in the generated Flux installation manifest. The owner also approved excluding the seven original sample-credential fingerprints after current-file cleanup and fresh runtime credential generation. This decision covers the local interview demonstration. It is not production release approval.

| Finding | Exact scope | Expires |
|---|---|---|
| CVE-2026-47884 | Maven `org.springframework:spring-webmvc` version `6.2.19` | 14 January 2027 |
| CVE-2026-47890 | Maven `org.springframework:spring-webmvc` version `6.2.19` | 14 January 2027 |
| KSV-0041 | Only `clusters/assessment/flux-system/gotk-components.yaml` | 14 January 2027 |
| KSV-0046 | Only `clusters/assessment/flux-system/gotk-components.yaml` | 14 January 2027 |
| Historical sample credentials | Seven exact intake-commit fingerprints in `.gitleaksignore` | Manual review by 14 January 2027 |

Both Java services contain this library. Trivy lists Spring MVC 7.0.9 as the fix. Upgrading to a compatible major Spring stack may require application and test-code changes, outside the current scope. These are accepted risks, not false positives or resolved vulnerabilities.

The owner for follow-up is `rigamortus`. Use only dummy data and generated credentials in the trusted local demo. Compose binds application ports to localhost. The application Kubernetes deployment and its gateway restrictions are still pending; no public production exposure is authorized by this decision. Plan the major framework upgrade or review the exception before expiry.

[The native Trivy ignore file](../security/trivyignore.yaml) matches the two IDs and the exact package/version, with native expiry dates. Only the image vulnerability and configuration gates receive this file. The configuration entries match the two check IDs only in the generated Flux manifest. The full vulnerability reports and SBOMs remain unfiltered. Other packages, new CVEs, OS end-of-life checks, all secret checks, and configuration findings outside the two approved Flux entries keep their existing behavior. There is no custom exception engine.

The native [`.gitleaksignore`](../.gitleaksignore) lists exactly seven original sample-credential findings from intake commit `0c0465369854f0d13512c5415e2c76439132034d`. Each fingerprint includes the commit, file, rule, and line. No directory, detector rule, secret value, or later commit is excluded. The full Git-history scan stays enabled. Current files have no detected credentials; runtime values are newly generated and excluded from Git. These entries acknowledge old sample defaults, not safe active credentials. Review/remove the entries by 14 January 2027; Gitleaks does not enforce date expiry on fingerprints.

The two Flux check IDs are `KSV-0041` (a ClusterRole can access Secrets) and `KSV-0046` (a ClusterRole uses wildcard resource permissions). Together they produce nine findings in the generated Flux installation manifest. All eight wildcard findings here concern Flux API groups, not every Kubernetes API group. Separately, the generated `cluster-reconciler-flux-system` binding grants `cluster-admin` to the Helm and Kustomize controllers. The generated controller permissions are accepted temporarily for this single-user, local Minikube demonstration. This does not resolve the underlying permissions risk; shared production clusters need a separate least-privilege review.

Local native-CLI verification passed: all three current image gates accept the scoped exceptions; a new CVE, a different package, a different version, expired exceptions, and the same reports without exceptions still reject. Configuration verification also confirms that the two checks reject application manifests and expired exceptions, while accepting the generated Flux manifest. Full scanner reports remain unchanged.
