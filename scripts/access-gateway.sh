#!/usr/bin/env bash
set -euo pipefail
# One local entry point for both browser hostnames. No privileged port required.
exec kubectl --context=swisscom-assessment -n traefik port-forward service/traefik 8080:80 --address=127.0.0.1
