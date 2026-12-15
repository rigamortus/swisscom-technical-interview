#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
k() { kubectl --context="$ASSESSMENT_PROFILE" --request-timeout=30s "$@"; }
ns=robb-quokka-prod
k -n "$ns" wait --for=condition=Ready helmrelease/url-shortener --timeout=45s
k -n flux-system wait --for=condition=Ready kustomization/application --timeout=45s
for deployment in shortener statistics redirect redis keycloak; do
  k -n "$ns" rollout status "deployment/$deployment" --timeout=45s
done
for statefulset in postgres kafka; do
  k -n "$ns" rollout status "statefulset/$statefulset" --timeout=45s
done
volumes=$(k -n "$ns" get pvc postgres-data kafka-data -o jsonpath='{range .items[*]}{.status.phase}{" "}{end}')
[[ "$volumes" == 'Bound Bound ' ]] || { echo 'Expected both persistent volumes Bound.' >&2; exit 1; }
k -n "$ns" get pods,pvc,services
echo 'PASS Flux application, Helm release, all seven workloads, and both persistent volumes.'
