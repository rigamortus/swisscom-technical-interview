#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
export PATH="$root/.tools/bin:$PATH"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
k() { kubectl --context="$ASSESSMENT_PROFILE" --request-timeout=30s "$@"; }
flux --context="$ASSESSMENT_PROFILE" get sources git
flux --context="$ASSESSMENT_PROFILE" get kustomizations
k -n flux-system wait --for=condition=Ready gitrepository/flux-system --timeout=120s
k -n flux-system wait --for=condition=Ready kustomization/flux-system kustomization/platform-core --timeout=120s
actual=$(k -n robb-quokka-prod get configmap reconciliation-proof -o jsonpath='{.data.managed-by}')
[[ "$actual" == Flux ]] || { echo 'Expected initial Git-managed value Flux.' >&2; exit 1; }
k -n robb-quokka-prod patch configmap reconciliation-proof --type=merge -p '{"data":{"managed-by":"manual-drift"}}'
actual=$(k -n robb-quokka-prod get configmap reconciliation-proof -o jsonpath='{.data.managed-by}')
[[ "$actual" == manual-drift ]] || { echo 'Manual test mutation was not observed.' >&2; exit 1; }
# Request a normal reconciliation; only the harmless ConfigMap is changed by this test.
flux --context="$ASSESSMENT_PROFILE" reconcile kustomization platform-core --with-source
actual=$(k -n robb-quokka-prod get configmap reconciliation-proof -o jsonpath='{.data.managed-by}')
[[ "$actual" == Flux ]] || { echo "Drift correction failed: got $actual." >&2; exit 1; }
printf 'PASS GitOps source and both Kustomizations Ready; manual drift corrected to Flux.\n'
flux --context="$ASSESSMENT_PROFILE" version
flux --context="$ASSESSMENT_PROFILE" check
