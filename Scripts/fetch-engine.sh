#!/bin/bash
# Downloads the official wrangled binary that Config/Engine.xcconfig names, checks it, and puts it in Vendor/bin.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
config="$root/Config/Engine.xcconfig"

setting() {
    sed -nE "s/^$1[[:space:]]*=[[:space:]]*([^[:space:]]*).*$/\1/p" "$config"
}

version="$(setting WRANGLED_VERSION)"
asset="$(setting WRANGLED_ASSET)"
checksum="$(setting WRANGLED_SHA256)"

if [[ -z "$asset" || -z "$checksum" ]]; then
    echo "error: set WRANGLED_ASSET and WRANGLED_SHA256 in Config/Engine.xcconfig first." >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

url="https://github.com/joennespreuwers/wrangle/releases/download/v$version/$asset"
echo "Downloading $url"
curl --fail --location --silent --show-error --output "$work/archive" "$url"

if ! echo "$checksum  $work/archive" | shasum --algorithm 256 --check --status; then
    echo "error: the checksum of $asset is not the one in Config/Engine.xcconfig." >&2
    exit 1
fi

mkdir "$work/files"
tar -xf "$work/archive" -C "$work/files"
binary="$(find "$work/files" -type f -name wrangled -print -quit)"
if [[ -z "$binary" ]]; then
    echo "error: there is no wrangled in $asset." >&2
    exit 1
fi

mkdir -p "$root/Vendor/bin"
install -m 755 "$binary" "$root/Vendor/bin/wrangled"
echo "Installed wrangled $version ($(lipo -archs "$root/Vendor/bin/wrangled")) in Vendor/bin"
