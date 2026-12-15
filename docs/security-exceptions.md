# Temporary security exceptions

Approved on 15 December 2026 by the repository owner (`rigamortus`), who requested exclusion of the outstanding CVEs after reviewing the dependency fixes. This decision covers the local interview demonstration. It is not production release approval.

| Finding | Exact scope | Expires |
|---|---|---|
| CVE-2026-47884 | Maven `org.springframework:spring-webmvc` version `6.2.19` | 14 January 2027 |
| CVE-2026-47890 | Maven `org.springframework:spring-webmvc` version `6.2.19` | 14 January 2027 |

Both Java services contain this library. Trivy lists Spring MVC 7.0.9 as the fix. Upgrading to a compatible major Spring stack may require application and test-code changes, outside the current scope. These are accepted risks, not false positives or resolved vulnerabilities.

The owner for follow-up is `rigamortus`. Use only dummy data and generated credentials in the trusted local demo. Compose binds application ports to localhost. The application Kubernetes deployment and its gateway restrictions are still pending; no public production exposure is authorized by this decision. Plan the major framework upgrade or review the exception before expiry.

[The native Trivy ignore file](../security/trivyignore.yaml) matches the two IDs and the exact package/version, with native expiry dates. Only the image vulnerability gate receives this file. The full vulnerability reports and SBOMs remain unfiltered. Other packages, new CVEs, OS end-of-life checks, and all secret/configuration checks keep their existing behavior. There is no custom exception engine.

No Gitleaks history or Flux RBAC exception is approved. Those findings continue to block publication. Removing credentials from current files does not remove their earlier Git commits; the full-history Gitleaks scan still reports seven original sample-credential locations. The runtime now uses newly generated values that are excluded from Git.

The two Flux check IDs are `KSV-0041` (a ClusterRole can access Secrets) and `KSV-0046` (a ClusterRole uses wildcard resource permissions). Together they produce nine findings in the generated Flux installation manifest. All eight wildcard findings here concern Flux API groups, not every Kubernetes API group. Separately, the generated `cluster-reconciler-flux-system` binding grants `cluster-admin` to the Helm and Kustomize controllers. These permissions need a separate review, not an application CVE exception.

Local native-CLI verification passed: all three current image gates accept the scoped exceptions; a new CVE, a different package, a different version, expired exceptions, and the same reports without exceptions still reject. The configuration gate still rejects Flux RBAC findings. Full scanner reports remain unchanged.
