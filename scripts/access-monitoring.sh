#!/usr/bin/env bash
set -euo pipefail
exec kubectl --context=swisscom-assessment -n monitoring port-forward service/monitoring-grafana 3000:80 --address=127.0.0.1
