# CI and release controls

The [CI workflow](../.github/workflows/ci.yml) runs in GitHub Actions on pushes to `main`, pull requests to `main`, and manual dispatch. The supplied application source, dependency manifests, tests, and Dockerfiles are preserved. `.env`, tools, caches, and generated artifacts are excluded from Git.

## What runs

1. **Validate the platform and workflow.** Actionlint checks the workflow; Bash syntax checks and the release-control tests run; Kustomize renders both platform paths. CI does not connect to Minikube.
2. **Check source history and deployment settings.** Gitleaks scans complete Git history with its standard detectors plus two narrowly defined credential-default detectors. Trivy checks configuration. Source findings are evaluated by the release policy and sanitized reports are retained even when the gate blocks.
3. **Build and inspect each application.** Java 17 runs the supplied Maven wrapper with `bash ./mvnw verify`, avoiding its missing executable bit. Redirect builds its original Go builder stage and runs `go test ./...` using that stage's toolchain. Each supplied Dockerfile then builds the runtime image. Trivy checks OS and actual shipped language dependencies, plus embedded secrets, in that exact image; a CycloneDX SBOM records its component inventory. Statistics currently has no tests, and Go currently has no project test files; successful build commands do not invent test coverage.
4. **Apply the image release gates.** HIGH/CRITICAL vulnerabilities and configuration findings block. Every detected secret blocks regardless of severity. Lower-severity findings remain visible as warnings. End-of-life OS detection also blocks. An exact reviewed exception can permit only its matching finding; no exceptions are currently approved.
5. **Publish only approved artifacts.** Only after validation and all source/image gates pass can a trusted main-branch run publish to GHCR. PR runs cannot publish. The publishing job loads the already scanned image archive; it does not rebuild. Images receive a unique run/attempt tag, and a release JSON records the registry `@sha256` digest and source revision.
6. **Promote later through Git.** Review a change to the eventual application Helm image digests, then let Flux deploy. CI has no kubeconfig or local-cluster access. Promotion and rollout checks will be implemented with the application chart; uploading an image is not deployment.

The three image-analysis jobs may run after an expected source finding blocks its gate, so the assessment still gets image reports. They do not run after an operational source-scan failure. No image archive is uploaded for publishing unless the source gate and that image's gate pass, and the registry job requires all three images to pass. Sanitized reports/SBOMs are evidence, not release approval.

## Why dependency scanning happens after build

An initial filesystem dependency scan attempted remote Maven POM resolution and received Maven Central HTTP 429 with a long retry period. Rather than silently switch to an incomplete offline dependency tree, the source job now concentrates on secrets/configuration and the image job scans the resolved JAR libraries and compiled Go binary that actually ship. Maven still resolves build dependencies normally during the Java build. A scanner/database/network failure is an operational failure, not a clean security result.

## Security boundaries

- Third-party Actions use immutable commit SHAs recorded in [actions-lock.json](../security/actions-lock.json). Scanner versions are pinned in [tools.env](../security/tools.env); release checksums are verified on download.
- Build/test/scan jobs have read-only repository permission and no package-publishing token. Checkout does not persist credentials. The separate publish job alone receives `packages: write` through the short-lived `GITHUB_TOKEN` and logs out afterward.
- Secret matches, code snippets, image environment variables, and image history are omitted from retained scan reports. SBOMs retain standard component identifiers, hashes, PURLs, and dependency references, while custom properties are removed to avoid propagating image configuration. Scan decisions still use the full image analysis. Raw scanner JSON stays in ignored local/runner artifacts, not uploaded evidence.
- No new application credentials or long-lived registry PATs are required for CI. GHCR package visibility/pull authorization must be checked before Minikube image intake; a public repository does not automatically make newly published packages public.
- Supplied source includes documented example credential defaults. The pre-publication scan identified their locations; they are retained verbatim to respect the application-change boundary and remain blocking findings. Do not reuse them for deployment. `.env` and host authentication state are not published.
- Existing source whitespace is preserved, including formatting warnings. Whitespace checks apply to our new platform/CI work, not as a reason to reformat the supplied application.

## Findings and exceptions

[security-gate.py](../scripts/security-gate.py) evaluates normalized reports; [exceptions.json](../security/exceptions.json) is empty. HIGH and CRITICAL findings block even when no fix is listed; there is no blanket `ignore-unfixed`, severity downgrade, or baseline source-tree exclusion.

To propose a local-demo exception, first inspect the specific gate report and its fingerprint. Record that fingerprint, an accountable owner, reason, compensating controls, expiry no more than 30 days away, approver, and approval reference. Exception matching includes finding identity, scope/location, package version for vulnerabilities, and content-sensitive identifiers for secrets/configuration. New findings or changed versions cannot inherit an unrelated exception. Expired, duplicate, or malformed exceptions fail validation.

Approval fields are an auditable record, not an external identity/approval service. A real team must enforce review of policy/gate changes using repository permissions, branch rules, and code ownership. Those repository protections have not been claimed as configured for this single-operator exercise. Application fixes require separate agreement; a demo exception never establishes production readiness.

## Running and reviewing

```bash
bash scripts/install-ci-tools.sh
python3 -m unittest discover -s tests -v
.tools/bin/actionlint
bash scripts/scan-source.sh
python3 scripts/security-gate.py --scope source \
  --output ci-artifacts/source/gate.json \
  ci-artifacts/source/secrets.json ci-artifacts/source/configuration.json
```

Full local image checks additionally require Java 17/Maven-wrapper access and Docker; they use the same [build script](../scripts/build-scan-image.sh). GitHub Actions supplies Java through its pinned setup action. Reports appear as run artifacts, with seven-day retention; approved image transfers use one-day retention and release records 30 days. Run history is under the repository's Actions tab.

## Verified hosted run

[CI run 49584527217](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49584527217) executed commit `c508f7f443144fcb969652c646c438a47413b4d6` on GitHub's hosted runners. [Machine-readable evidence](evidence/ci-first-run.json) records the job results and image identities.

- Platform/workflow validation and all 14 release-control tests passed.
- All three supplied build/test/image-scan/SBOM steps passed. The nine supplied shortener tests passed; statistics and redirect have no project tests, so their successful test commands establish buildability rather than new test coverage.
- The source gate rejected 20 findings: seven credential locations and thirteen HIGH/CRITICAL configuration findings.
- Image gates rejected 59 findings for shortener, 63 for statistics, and 52 for redirect. These are finding instances, not a count of unique CVEs across the whole system.
- Sanitized source and image reports were retained, along with SBOMs containing 242, 235, and 27 components respectively. The four expected evidence artifacts exist; no approved-image or release artifact was created.
- There were no unexpected execution failures. GitHub marks the run as failed because the gates returned failure, which is the intended rejection of this supplied baseline.

The GHCR publishing job was skipped. Its gated code path is implemented but has not been exercised end to end; no image publication, deployment, green release, or exception approval is claimed. To proceed toward a local-demo release, review the actual findings and explicitly agree scoped, time-limited exceptions or separately authorize remediation. The exception file remains empty.

The follow-up commit only records documentation/evidence and uses GitHub's documented skip instruction to avoid rebuilding unchanged images. The verified run remains linked above; its failed security checks have not been hidden or reclassified. Code, policy, scanner, or deployment changes require normal CI execution.

## GitHub authorization prerequisite

The initial workflow push was rejected because the active OAuth login had repository scope but lacked `workflow`, which GitHub requires to add or change an Actions workflow. The existing SSH key authenticated as a different account (`much-davidakalugo`) and could not write to the `rigamortus` repository. The repository origin is therefore HTTPS with the active `rigamortus` GitHub CLI credentials.

Complete this once in a normal terminal before publishing the workflow:

```bash
gh auth status
gh auth refresh -h github.com -s workflow
```

Authorize the `rigamortus` account. This is GitHub permission for the workflow file, separate from the assistant's shell approval setting. It does not create an image-release exception. The owner subsequently granted workflow scope and publication succeeded. Hosted execution results are verified separately below; granting GitHub scope does not approve any security findings.

The first local image scan downloaded the Java index database but exceeded Trivy's default five-minute analysis timeout before completing. Image scans now use an explicit 15-minute timeout inside the 35-minute CI job budget. Failed or incomplete scans produce no release approval; subsequent checks reuse the cached index.

## Local image-scan evidence

All three original baseline images completed Trivy analysis once the Java index was cached. With no exceptions, their gates block publication:

| Image | HIGH | CRITICAL | Blocking findings |
|---|---:|---:|---:|
| shortener | 47 | 12 | 59 |
| statistics | 52 | 11 | 63 |
| redirect | 48 | 4 | 52 |

These are scanner findings in the exact local image IDs, not proof of exploitability or hosted-CI results. The [local scan summary](evidence/local-image-scans.json) records identity and counts; fresh CI images/databases may differ. Trivy reported zero secret matches in these images despite the known credential defaults. Therefore image secret scanning alone is not sufficient: the source-history detectors remain required and detect the supplied defaults. Do not interpret zero image matches as proof that no credentials are embedded.
