#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
k() { kubectl --context=swisscom-assessment --request-timeout=30s "$@"; }
k apply -f "$root/platform/monitoring/namespace.yaml"
if k -n monitoring get secret monitoring-grafana >/dev/null 2>&1; then
  echo 'Existing Grafana credentials retained.'
  exit 0
fi
umask 077
work=$(mktemp)
trap 'rm -f -- "$work"' EXIT
credential=$(openssl rand -hex 24)
printf 'admin-user=admin\nadmin-password=%s\n' "$credential" > "$work"
k -n monitoring create secret generic monitoring-grafana --from-env-file="$work"
