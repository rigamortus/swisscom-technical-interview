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
  mkdir -p "$root/.artifacts/maven/$service"
  docker run --rm --cap-drop=ALL --security-opt=no-new-privileges --memory=2g --cpus=2 \
    --user "$(id -u):$(id -g)" -e MAVEN_CONFIG=/tmp/maven \
    -v "$root/$context:/workspace" -v "$root/.artifacts/maven/$service:/maven-cache" -w /workspace \
    maven:3.9.9-eclipse-temurin-17@sha256:f58d59b6273e785ac0a4477f6e9b5ba1d7731c75b906c0f7b34076f1851318cc \
    mvn -B -ntp -Duser.home=/tmp -Dmaven.repo.local=/maven-cache verify
fi
docker build --label "org.opencontainers.image.source=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-rigamortus/swisscom-technical-interview}" \
  --label "org.opencontainers.image.revision=${GITHUB_SHA:-local}" --tag "$image" "$context"
