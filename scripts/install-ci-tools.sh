#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/security/tools.env"
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || {
  echo 'CI installer supports Linux amd64.' >&2; exit 1;
}
mkdir -p "$root/.tools/bin" "$root/.tools/downloads"
work=$(mktemp -d "$root/.tools/downloads/ci.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
fetch() { curl --fail --silent --show-error --location --retry 3 --connect-timeout 15 --max-time 300 "$1" --output "$2"; }
install_tool() {
  local name=$1 version=$2 repo=$3 asset=$4 checksums=$5 expected
  fetch "https://github.com/$repo/releases/download/$version/$asset" "$work/$asset"
  fetch "https://github.com/$repo/releases/download/$version/$checksums" "$work/$name.checksums"
  expected=$(awk -v name="$asset" '$2 == name {print $1}' "$work/$name.checksums")
  [[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo "Missing $name checksum." >&2; exit 1; }
  (cd "$work" && printf '%s  %s\n' "$expected" "$asset" | sha256sum --check -)
  tar -xzf "$work/$asset" -C "$work" "$name"
  install -m 0755 "$work/$name" "$root/.tools/bin/$name"
}
if [[ $# == 0 ]]; then set -- gitleaks trivy actionlint; fi
for name in "$@"; do
  case "$name" in
    gitleaks) install_tool gitleaks "$GITLEAKS_VERSION" gitleaks/gitleaks "gitleaks_${GITLEAKS_VERSION#v}_linux_x64.tar.gz" "gitleaks_${GITLEAKS_VERSION#v}_checksums.txt" ;;
    trivy) install_tool trivy "$TRIVY_VERSION" aquasecurity/trivy "trivy_${TRIVY_VERSION#v}_Linux-64bit.tar.gz" "trivy_${TRIVY_VERSION#v}_checksums.txt" ;;
    actionlint) install_tool actionlint "$ACTIONLINT_VERSION" rhysd/actionlint "actionlint_${ACTIONLINT_VERSION#v}_linux_amd64.tar.gz" "actionlint_${ACTIONLINT_VERSION#v}_checksums.txt" ;;
    *) echo "Unknown tool: $name" >&2; exit 1 ;;
  esac
done
