#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
python3 - "$NODE_DNS_PRIMARY" "$NODE_DNS_SECONDARY" <<'PY'
import ipaddress, sys
for value in sys.argv[1:]:
    assert ipaddress.ip_address(value).version == 4
PY
current=$(minikube ssh -p "$ASSESSMENT_PROFILE" -- 'cat /etc/resolv.conf' | tr -d '\r')
desired=$(printf 'nameserver %s\nnameserver %s\n' "$NODE_DNS_PRIMARY" "$NODE_DNS_SECONDARY")
if [[ "$current" != "$desired" ]]; then
  minikube ssh -p "$ASSESSMENT_PROFILE" -- "sudo sh -c 'test -f /etc/resolv.conf.assessment-original || cp /etc/resolv.conf /etc/resolv.conf.assessment-original; printf \"nameserver $NODE_DNS_PRIMARY\\nnameserver $NODE_DNS_SECONDARY\\n\" > /etc/resolv.conf'"
  kubectl --context="$ASSESSMENT_PROFILE" -n kube-system rollout restart deployment/coredns
fi
kubectl --context="$ASSESSMENT_PROFILE" -n kube-system rollout status deployment/coredns --timeout=180s
printf 'Assessment-node upstream DNS configured; no host or original-profile resolver was changed.\n'
