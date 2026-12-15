#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
k() { kubectl --context="$ASSESSMENT_PROFILE" --request-timeout=30s -n robb-quokka-prod "$@"; }
k get namespace robb-quokka-prod >/dev/null
if k get secret assessment-credentials >/dev/null 2>&1; then
  echo 'Existing assessment credentials retained; no passwords changed.'
  exit 0
fi
umask 077
work=$(mktemp)
trap 'rm -f -- "$work"' EXIT
for key in postgres-admin-password shortener-db-password statistics-db-password keycloak-db-password \
  keycloak-admin-password keycloak-client-secret demo-password demo2-password; do
  credential=$(openssl rand -hex 24)
  printf '%s=%s\n' "$key" "$credential" >> "$work"
done
k create secret generic assessment-credentials --from-env-file="$work"
echo 'Generated credentials are stored only in the assessment namespace.'
