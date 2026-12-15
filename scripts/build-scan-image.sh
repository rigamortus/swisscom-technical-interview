#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
export PATH="$root/.tools/bin:$PATH"
service=${1:?Specify shortener, statistics, or redirect}
case "$service" in shortener|statistics|redirect) ;; *) exit 2 ;; esac
context="$service-service-main"
image="assessment-ci/$service:check"
mkdir -p ".artifacts/raw" "ci-artifacts/$service"
if [[ "$service" == redirect ]]; then
  docker build --target builder --tag assessment-ci/redirect-builder:check "$context"
  docker run --rm --network none --cap-drop=ALL --security-opt=no-new-privileges \
    --memory=1g --cpus=2 assessment-ci/redirect-builder:check go test ./...
else
  (cd "$context" && bash ./mvnw -B -ntp verify)
fi
docker build --label "org.opencontainers.image.source=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-rigamortus/swisscom-technical-interview}" \
  --label "org.opencontainers.image.revision=${GITHUB_SHA:-local}" --tag "$image" "$context"
trivy image --no-progress --timeout 15m --cache-dir .artifacts/trivy-cache --scanners vuln,secret --exit-code 0 \
  --format json --output ".artifacts/raw/$service-image.json" "$image"
python3 scripts/scan-report.py trivy ".artifacts/raw/$service-image.json" "ci-artifacts/$service/image.json"
# Generate the SBOM from the exact image that was tested/scanned; no rebuild on publish.
trivy image --no-progress --timeout 15m --cache-dir .artifacts/trivy-cache --format cyclonedx \
  --output ".artifacts/raw/$service-sbom.json" "$image"
python3 scripts/scan-report.py cyclonedx ".artifacts/raw/$service-sbom.json" "ci-artifacts/$service/sbom.cdx.json"
docker image inspect --format '{{.Id}}' "$image" > "ci-artifacts/$service/local-image-id.txt"
