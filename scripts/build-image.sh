#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
export PATH="$root/.tools/bin:$PATH"
service=${1:?Specify shortener, statistics, or redirect}
case "$service" in shortener|statistics|redirect) ;; *) exit 2 ;; esac
context="$service-service-main"
image="assessment-ci/$service:check"

if [[ "$service" == redirect ]]; then
  docker build --target builder --tag assessment-ci/redirect-builder:check "$context"
  docker run --rm --network none --cap-drop=ALL --security-opt=no-new-privileges \
    --memory=1g --cpus=2 assessment-ci/redirect-builder:check go test ./...
else
  (cd "$context" && bash ./mvnw -B -ntp verify)
fi
docker build --label "org.opencontainers.image.source=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-rigamortus/swisscom-technical-interview}" \
  --label "org.opencontainers.image.revision=${GITHUB_SHA:-local}" --tag "$image" "$context"
