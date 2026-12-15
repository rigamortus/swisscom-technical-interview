#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || { echo 'Unexpected profile name.' >&2; exit 1; }
actual=$(minikube version --short)
[[ "$actual" == "$MINIKUBE_VERSION" ]] || { echo "Expected Minikube $MINIKUBE_VERSION, found $actual; review versions.env." >&2; exit 1; }
previous=$(kubectl config current-context 2>/dev/null || true)
minikube start --profile="$ASSESSMENT_PROFILE" --driver=docker --container-runtime="$CONTAINER_RUNTIME" \
  --kubernetes-version="$KUBERNETES_VERSION" --cni=calico \
  --cpus="$ASSESSMENT_CPUS" --memory="$ASSESSMENT_MEMORY_MB" --nodes=1 --keep-context
# The Docker driver did not enforce --cpus on this host; apply the actual cgroup limit.
docker update --cpus="$ASSESSMENT_CPUS" "$ASSESSMENT_PROFILE" >/dev/null
kubectl --context="$ASSESSMENT_PROFILE" wait --for=condition=Ready node --all --timeout=300s
kubectl --context="$ASSESSMENT_PROFILE" -n kube-system rollout status daemonset/calico-node --timeout=300s
bash "$root/scripts/configure-assessment-dns.sh"
current=$(kubectl config current-context 2>/dev/null || true)
[[ "$current" == "$previous" ]] || { echo 'The current context changed unexpectedly; inspect kubeconfig.' >&2; exit 1; }
printf 'Assessment profile ready; current kubectl context remains %s.\n' "$current"
