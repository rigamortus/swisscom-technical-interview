#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../platform/versions.env
source "$root/platform/versions.env"
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || {
  echo 'This installer is scoped to the assessment host: Linux amd64.' >&2; exit 1;
}
for tool in curl sha256sum tar install awk; do command -v "$tool" >/dev/null; done
mkdir -p "$root/.tools/bin" "$root/.tools/downloads"
work=$(mktemp -d "$root/.tools/downloads/install.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
fetch() { curl --fail --location --retry 3 --connect-timeout 15 --max-time 300 "$1" --output "$2"; }
helm_asset="helm-${HELM_VERSION}-linux-amd64.tar.gz"
fetch "https://get.helm.sh/$helm_asset" "$work/$helm_asset"
fetch "https://get.helm.sh/$helm_asset.sha256sum" "$work/helm.sha256"
expected=$(awk 'NR == 1 {print $1}' "$work/helm.sha256")
(cd "$work" && printf '%s  %s\n' "$expected" "$helm_asset" | sha256sum --check -)
tar -xzf "$work/$helm_asset" -C "$work" linux-amd64/helm
install -m 0755 "$work/linux-amd64/helm" "$root/.tools/bin/helm"
flux_asset="flux_${FLUX_VERSION#v}_linux_amd64.tar.gz"
fetch "https://github.com/fluxcd/flux2/releases/download/$FLUX_VERSION/$flux_asset" "$work/$flux_asset"
fetch "https://github.com/fluxcd/flux2/releases/download/$FLUX_VERSION/flux_${FLUX_VERSION#v}_checksums.txt" "$work/flux.checksums"
expected=$(awk -v name="$flux_asset" '$2 == name {print $1}' "$work/flux.checksums")
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo 'Missing Flux release checksum.' >&2; exit 1; }
(cd "$work" && printf '%s  %s\n' "$expected" "$flux_asset" | sha256sum --check -)
tar -xzf "$work/$flux_asset" -C "$work" flux
install -m 0755 "$work/flux" "$root/.tools/bin/flux"
"$root/.tools/bin/helm" version --short
"$root/.tools/bin/flux" version --client
printf 'Tools installed in %s/.tools/bin; no global installation performed.\n' "$root"
