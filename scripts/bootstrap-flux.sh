#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
export PATH="$root/.tools/bin:$PATH"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
flux --context="$ASSESSMENT_PROFILE" check --pre
# Apply the checked-in versioned controller manifest; no GitHub write token enters the cluster.
kubectl --context="$ASSESSMENT_PROFILE" apply --server-side -f "$root/clusters/assessment/flux-system/gotk-components.yaml"
for deployment in source-controller kustomize-controller helm-controller; do
  kubectl --context="$ASSESSMENT_PROFILE" -n flux-system rollout status "deployment/$deployment" --timeout=300s
done
kubectl --context="$ASSESSMENT_PROFILE" apply --server-side -f "$root/clusters/assessment/flux-system/gotk-sync.yaml"
flux --context="$ASSESSMENT_PROFILE" reconcile source git flux-system
flux --context="$ASSESSMENT_PROFILE" reconcile kustomization flux-system
flux --context="$ASSESSMENT_PROFILE" reconcile kustomization platform-core --with-source
flux --context="$ASSESSMENT_PROFILE" check
