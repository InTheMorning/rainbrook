#!/usr/bin/env bash
# Regenerates Configuration/AppIntents/Metadata.appintents with xcodebuild.
# xtool cannot produce this metadata (https://github.com/xtool-org/xtool/issues/145),
# so xtool.yml lists the committed result in `resources` and xtool copies it into the app.
# Run this after a change to RadioIntents.swift, then commit the result. It runs with the xcodebuild of Xcode on a
# Mac, or with the xcodebuild of x86sim on Linux. XCODEBUILD can give a different command, for example a wrapper.
# The phrase training step writes root.ssu.yaml. That step stops with a divide by zero in the x86sim xcodebuild.
# For x86sim, set APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO. The step then does not run, and root.ssu.yaml is absent.
set -euo pipefail

xcodebuild="${XCODEBUILD:-xcodebuild}"
flexible_matching="${APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING:-YES}"
if ! command -v "$xcodebuild" >/dev/null; then
    echo "error: $xcodebuild is not on PATH. Use Xcode on a Mac, or put the xcodebuild of x86sim on PATH." >&2
    exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/Configuration/AppIntents/Metadata.appintents"
derived="$(mktemp -d)"
trap 'rm -rf "$derived"' EXIT

echo "Building Rainbrook with $xcodebuild to extract App Intents metadata..."
"$xcodebuild" \
    -project "$root/Rainbrook.xcodeproj" \
    -scheme Rainbrook \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$derived" \
    -clonedSourcePackagesDirPath "$derived/SourcePackages" \
    CODE_SIGNING_ALLOWED=NO \
    APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING="$flexible_matching" \
    build >"$derived/build.log" 2>&1 || {
        tail -40 "$derived/build.log"
        echo "error: the xcodebuild build failed. Full log: $derived/build.log" >&2
        trap - EXIT
        exit 1
    }

src="$derived/Build/Products/Release-iphoneos/Rainbrook.app/Metadata.appintents"
if [[ ! -f "$src/extract.actionsdata" ]]; then
    echo "error: xcodebuild did not produce $src/extract.actionsdata" >&2
    exit 1
fi

rm -rf "$dest"
mkdir -p "$dest"
cp "$src"/* "$dest"/
echo "Wrote $dest:"
ls -1 "$dest"
