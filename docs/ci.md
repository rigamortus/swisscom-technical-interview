# CI: standard scanner gates

[The workflow](../.github/workflows/ci.yml) runs on pushes and pull requests to `main`, plus manual dispatch. Java/Go implementation and supplied test code are preserved; dependency, credential, configuration, and container security fixes are documented separately.

## The flow

1. **Validate.** Actionlint checks the workflow, Bash checks shell syntax, and Kustomize renders the platform manifests.
2. **Check source.** Gitleaks scans Git history and fails on a detected secret. Trivy checks deployment configuration and fails on HIGH/CRITICAL findings.
3. **Build each service.** The [build script](../scripts/build-image.sh) runs the supplied tests and Dockerfiles. Java verification uses a digest-pinned Maven 3.9.9/JDK 17 container, running as the caller with a writable per-service dependency cache. This avoids repeated rate-limited downloads of the wrapper's Maven distribution. Redirect uses the updated Go builder stage. Java and Go application logic, supplied tests, and Maven wrapper files are preserved.
4. **Check each image.** Trivy scans vulnerabilities and separately scans secrets. HIGH/CRITICAL vulnerabilities and an end-of-life OS block publication. The secret scan includes every severity.
5. **Keep evidence.** Each image gets a readable vulnerability report, secret report, and native CycloneDX SBOM. Reports remain available even when a check fails.
6. **Publish only after all checks pass.** A main-branch publishing job loads the already-scanned image and pushes it to GHCR. It saves Docker's native digest JSON and the source revision. It does not rebuild or deploy the image. Flux deployment follows a reviewed change to application image digests once that chart exists.

Image analysis still runs after a failed source check so we can inspect all three images. Failed source or image jobs prevent image transfer to the publisher. No `continue-on-error` or custom script changes a failed scanner result into a passing release.

## The actual rules

| Check | Native tool setting |
|---|---|
| Source secrets | `gitleaks git --exit-code=1 --redact=100` |
| HIGH/CRITICAL configuration findings | `trivy convert --severity HIGH,CRITICAL --exit-code 1` |
| HIGH/CRITICAL image vulnerabilities | `trivy convert --severity HIGH,CRITICAL --exit-code 1 --exit-on-eol 1` |
| Image secrets at any severity | `trivy image --scanners secret --exit-code 1` |

Trivy first saves its full vulnerability/configuration analysis privately. Its built-in `convert` command then checks that same result and creates the readable report or SBOM. This avoids repeating the scan to apply the severity threshold. Native exit codes determine job success; the custom Python gate, exception engine, report processor, and their tests have been removed.

## Reports and credentials

Gitleaks' built-in redaction masks secret values in its JSON report. The short [Trivy report template](../security/report.tpl) prints only locations, finding IDs, severities, package versions, and fixed versions. It does not print secret matches, code snippets, image environment variables, or history. The template only formats output; it makes no release decisions.

Raw Trivy JSON stays in ignored `.artifacts/` files. Uploaded `ci-artifacts/` contains the redacted source report, readable Trivy reports, native SBOMs, and image IDs. Native SBOMs preserve package inventory and image metadata; builds receive repository/revision labels, not deployment credentials. The supplied credential defaults were absent from the native SBOM checked during verification. `.env`, downloaded tools, build caches, and host authentication files stay outside Git.

Third-party Actions remain pinned to commit SHAs in [actions-lock.json](../security/actions-lock.json); scanner versions are pinned in [tools.env](../security/tools.env). Build/scan jobs have read-only repository access. Only the publisher receives the short-lived `GITHUB_TOKEN` with package-write permission. CI has no kubeconfig or connection into Minikube. GHCR package visibility/pull authorization must be checked before deployment.

## Exceptions

Two temporary, package/version-scoped Spring MVC CVE exceptions are approved for the interview demo until 14 January 2027. See the [decision record](security-exceptions.md) and [native ignore file](../security/trivyignore.yaml). Only the image vulnerability and configuration gates use that file; full reports retain the CVEs. Two Flux RBAC checks are also temporarily excluded only in the generated Flux installation manifest, with the same expiry. Seven exact original sample-credential fingerprints are excluded through native `.gitleaksignore`, with manual review by the same date; the full-history scan and detection of new secrets remain enabled. Review any further exception explicitly before changing scanner configuration. Record the finding, scope, owner, reason, compensating controls, approver, review reference, and expiry in the decision record. Do not ignore a whole source directory or all unfixed vulnerabilities.

Trivy applies the scoped YAML entries and native `expired_at` dates through an explicit `--ignorefile` option. Gitleaks supports specific finding fingerprints in `.gitleaksignore`; its expiry review/removal is manual. The deleted Python engine's approval-field validation and 30-day expiry enforcement are not claimed anymore. A demo exception remains a local risk acceptance, not production approval. Repository review rules are also not claimed as configured for this single-operator exercise.

References: [Trivy filtering](https://trivy.dev/docs/latest/guide/configuration/filtering/), [Gitleaks fingerprints](https://github.com/gitleaks/gitleaks#additional-configuration).

## Running checks

```bash
bash scripts/install-ci-tools.sh
.tools/bin/actionlint
.tools/bin/gitleaks git --config security/gitleaks.toml --ignore-gitleaks-allow --redact=100 --exit-code=1
```

The full scanner commands are visible in the workflow. Known findings currently cause nonzero exits. Source/configuration checks avoid remote Maven dependency resolution; dependency scanning examines the resolved libraries and compiled binary in each image. Image scans have a 15-minute timeout within a 35-minute job budget, allowing the first Java database download. Scanner errors also fail the job.

Reports and SBOMs have seven-day retention, approved image transfers one day, and release records 30 days. Statistics and redirect have no supplied project tests; their successful test commands establish buildability rather than new coverage. The shortener has nine supplied tests.

## Verification

[Nine local native-CLI checks](evidence/native-gate-checks.json) verified that clean reports pass, HIGH/CRITICAL findings reject, a LOW vulnerability does not block, a LOW secret still rejects, missing input fails, and retained reports omit secret values. Actionlint and shell syntax checks pass. [The simplified hosted run](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49589587820) verified the native checks: validation, all three image builds, secret scans, report uploads, and native SBOM generation succeeded. Only the expected Gitleaks/configuration/vulnerability checks failed, so publishing was skipped. The shortener's first attempt hit Maven Central HTTP 429 while downloading its unchanged wrapper; a shortener-only retry succeeded without code changes. See [native-run evidence](evidence/native-ci-run.json).

[The earlier hosted run](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49584527217) used the previous custom engine. Its [historical evidence](evidence/ci-first-run.json) remains intact: builds/scans succeeded, source checks blocked 20 findings, and image checks blocked 59/63/52 findings. Its 14 custom-engine tests have been deleted, not retained as current checks. The [local baseline image summary](evidence/local-image-scans.json) records the same blocking counts.

Trivy reported no secret matches in those images despite the supplied credential defaults. This is a demonstrated detection gap, so the source detectors remain required. Those baseline runs did not publish images. The later scoped exceptions and first successful publication are recorded below.

## Targeted remediation

[Security fixes](security-fixes.md) describes the dependency, credential, configuration, and image changes after baseline scanning. The full Git-history secret scan remains enabled: removing a current default does not erase historical findings. Only the seven original sample-credential fingerprints are excluded; new secret findings remain blocking. The two Flux checks are excluded only in the generated installation manifest. The two approved Spring MVC CVEs are excluded only for the exact affected package/version, with native expiry and unfiltered full reports. Application runtime credentials are supplied locally or through Kubernetes Secrets; builds do not need them in GitHub Secrets.

## First verified publication

[Run 49657838114](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49657838114) completed successfully for source revision `57632e04779a258a9bcee934cd867f9c913228ec`. All eight jobs passed: source security, workflow/platform validation, three build/scan jobs, and three image publishers.

1. Gitleaks scanned full Git history with exactly seven original sample-credential fingerprints excluded. A new credential fixture still failed locally.
2. Native Trivy gates passed with the documented, scoped exceptions. Full vulnerability reports and native CycloneDX SBOMs were retained.
3. Each publisher loaded the already-scanned image and pushed it to GHCR without rebuilding. All three images use tag `ci-49657838114-1`.
4. Anonymous registry requests fetched each manifest by its immutable digest. The manifest content hash matched that digest, and its image configuration digest matched the image ID recorded by the build/scan job. Each downloaded release record points to the same source revision.

| Service | Image repository |
|---|---|
| shortener | `ghcr.io/rigamortus/swisscom-technical-interview-shortener` |
| statistics | `ghcr.io/rigamortus/swisscom-technical-interview-statistics` |
| redirect | `ghcr.io/rigamortus/swisscom-technical-interview-redirect` |

[The release record](evidence/first-published-release.json) contains the full immutable references, scanned image IDs, SBOM package counts, and verification results. Use the digest references for the upcoming Helm deployment. Registry manifests are accessible without credentials; image layers have not yet been pulled into Minikube, and no application deployment has been performed.
