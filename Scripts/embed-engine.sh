#!/bin/bash
# Build phase: puts Vendor/bin/wrangled inside the app, signed like the app.
set -euo pipefail

source="$SRCROOT/Vendor/bin/wrangled"
target="$TARGET_BUILD_DIR/$EXECUTABLE_FOLDER_PATH/wrangled"

if [[ ! -x "$source" ]]; then
    if [[ "$CONFIGURATION" == "Release" ]]; then
        echo "error: Vendor/bin/wrangled is missing. Run Scripts/fetch-engine.sh first."
        exit 1
    fi
    echo "warning: Vendor/bin/wrangled is missing, so this build looks for an installed wrangled instead."
    rm -f "$target"
    exit 0
fi

install -m 755 "$source" "$target"
if [[ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp=none --sign "$EXPANDED_CODE_SIGN_IDENTITY" "$target"
fi
