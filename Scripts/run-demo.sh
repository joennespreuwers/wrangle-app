#!/bin/bash
# Builds the app and runs it with a mock engine: made-up cards and drives, and nothing is copied.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
data="${TMPDIR:-/tmp}/wrangle-demo"

swift build --package-path "$root/Packages/Features" --product mock-wrangled
xcodebuild -project "$root/Wrangle.xcodeproj" -scheme Wrangle -configuration Debug \
    -derivedDataPath "$root/build" -quiet build

"$(swift build --package-path "$root/Packages/Features" --show-bin-path)/mock-wrangled" --data-dir "$data" &
engine=$!
trap 'kill "$engine" 2>/dev/null || true' EXIT

WRANGLE_HOME="$data" "$root/build/Build/Products/Debug/Wrangle.app/Contents/MacOS/Wrangle"
