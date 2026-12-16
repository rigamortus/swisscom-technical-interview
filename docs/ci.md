# CI and image publication

[GitHub Actions](../.github/workflows/ci.yml) runs on pushes and pull requests to `main`, or manual dispatch.

## Pipeline

1. Validate workflow, shell scripts, Kustomize manifests and the application Helm chart.
2. Scan full Git history with Gitleaks and deployment configuration with Trivy.
3. Build and test each service using [build-image.sh](../scripts/build-image.sh).
4. Scan images for vulnerabilities, secrets and end-of-life operating systems; generate CycloneDX SBOMs.
5. Publish the scanned images to GHCR only when all gates pass on `main`.
6. Promote through a reviewed image-digest change in Git; Flux deploys it.

Java verification uses a digest-pinned Maven 3.9.9/JDK 17 container with the caller's UID and a writable cache. This avoids rate-limited wrapper distribution downloads. Redirect tests run in its builder image. Shortener has nine supplied tests; statistics and redirect have no supplied project tests.

Images are transferred to publishers without rebuilding. CI has no kubeconfig or inbound connection to Minikube. Actions and tools are pinned. Build/scan jobs have read-only repository access; only publishers receive package-write access through `GITHUB_TOKEN`.

## Gates

| Check | Blocks publication |
|---|---|
| Source/image secrets | Any detected severity |
| Configuration/image vulnerabilities | HIGH or CRITICAL without a scoped exception |
| End-of-life image OS | Yes |
| Scanner errors or failed tests | Yes |

Native Gitleaks/Trivy exit codes enforce the gates. Image analysis still runs after source failures for diagnosis; publication remains blocked. [Exceptions](security-exceptions.md) have exact scopes and review dates.

## Reports and local checks

Uploaded reports contain redacted Gitleaks findings, readable Trivy summaries, SBOMs and image IDs. Raw Trivy JSON stays in ignored `.artifacts/`. The [report template](../security/report.tpl) omits secret values, snippets and image environment variables.

Retention: reports/SBOMs seven days, image transfers one day, release records 30 days. Runtime credentials are generated locally; builds do not need them in GitHub Secrets.

```bash
bash scripts/install-ci-tools.sh
.tools/bin/actionlint
.tools/bin/gitleaks git --config security/gitleaks.toml --ignore-gitleaks-allow --redact=100 --exit-code=1
```

The workflow contains the full Trivy commands. [Nine native gate checks](evidence/native-gate-checks.json) verified passing/failing severities, secret handling, missing input and report redaction. Baseline image scanning missed supplied credential defaults; source scanning remains necessary.

## First verified publication

[Run 49657838114](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49657838114) passed all eight jobs. Anonymous registry checks matched manifest digests to the scanned image IDs and source revision.

Images use `ghcr.io/rigamortus/swisscom-technical-interview-` followed by `shortener`, `statistics` or `redirect`. [Release evidence](evidence/first-published-release.json) contains immutable references and SBOM counts.

The [monitoring implementation run](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49772708755) also passed all eight jobs. Historical failed runs remain in [native CI evidence](evidence/native-ci-run.json) and [initial CI evidence](evidence/ci-first-run.json).
