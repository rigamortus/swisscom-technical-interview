#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
export PATH="$root/.tools/bin:$PATH"
mkdir -p .artifacts/raw ci-artifacts/source
# Findings are evaluated by security-gate.py. Scanner operational errors still fail here.
gitleaks git --log-opts=--all --config security/gitleaks.toml --ignore-gitleaks-allow --redact=100 --no-banner \
  --exit-code=0 --report-format=json --report-path=.artifacts/raw/gitleaks.json
python3 scripts/scan-report.py gitleaks .artifacts/raw/gitleaks.json ci-artifacts/source/secrets.json
trivy config --quiet --cache-dir .artifacts/trivy-cache --exit-code 0 \
  --skip-dirs .git --skip-dirs .tools --skip-dirs .artifacts --skip-dirs ci-artifacts \
  --format json --output .artifacts/raw/source.json .
python3 scripts/scan-report.py trivy .artifacts/raw/source.json ci-artifacts/source/configuration.json
