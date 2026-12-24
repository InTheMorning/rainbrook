#!/usr/bin/env bash
# Signs an archive for the App Store, and exports or uploads it (ADR 0059). It runs on macOS in the TestFlight workflow.
# Usage: export-testflight.sh export|upload <archive> <output folder>
#
# It reads APPLE_TEAM_ID, ASC_KEY_ID and ASC_ISSUER_ID from the environment, and the key from $RUNNER_TEMP/asc-key.p8.
# The workflow log is public, and the output of xcodebuild can have the name of the account owner. So the script writes
# that output to a file, and after a failure it shows only the error lines with the names of certificates removed.
set -euo pipefail

if [ "$#" -ne 3 ] || { [ "$1" != export ] && [ "$1" != upload ]; }; then
    echo "usage: export-testflight.sh export|upload <archive> <output folder>" >&2
    exit 2
fi
options="$RUNNER_TEMP/export-options-$1.plist"
log="$RUNNER_TEMP/export-$1.log"

cat > "$options" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>destination</key>
    <string>$1</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>teamID</key>
    <string>$APPLE_TEAM_ID</string>
    <key>manageAppVersionAndBuildNumber</key>
    <false/>
    <key>uploadSymbols</key>
    <true/>
</dict>
</plist>
PLIST

if ! xcodebuild -exportArchive -archivePath "$2" -exportPath "$3" -exportOptionsPlist "$options" \
    -allowProvisioningUpdates -authenticationKeyPath "$RUNNER_TEMP/asc-key.p8" \
    -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" > "$log" 2>&1; then
    grep -iE 'error|ITMS-|EXPORT FAILED' "$log" \
        | sed -E 's/(Apple|iPhone|iOS) (Distribution|Development|Developer): [^"(]*/\1 \2: [name] /g' >&2 || true
    echo "error: ADR 0059: the $1 step of the TestFlight build failed. Read the section \"When A Run Fails\" of \
docs/runbooks/app-store/release-signing.md." >&2
    exit 1
fi
grep -oE 'ITMS-[0-9]+.*|(EXPORT|UPLOAD) SUCCEEDED|Upload succeeded.*' "$log" || true
echo "The $1 step is complete."
