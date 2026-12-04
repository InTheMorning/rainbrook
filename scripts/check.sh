#!/usr/bin/env bash
# Runs the checks that must pass before a commit. ADR 0005 owns this procedure.
# Usage: scripts/check.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

fail() {
    echo "error: $*" >&2
    exit 1
}

echo "==> ADR links (project-baseline skill)"
adr_check="$HOME/.agents/skills/project-baseline/scripts/check_adr_links.py"
[ -f "$adr_check" ] || fail "$adr_check is missing. Install the project-baseline skill, then run this script again."
python3 "$adr_check" --bar-from 0024 "$root" || fail "project-baseline §A Binding Rule Lives In A Decision Record: \
correct the ADR links, the Bar line or the AGENTS.md text that the lines above name."

echo "==> Amount case file (musicindex ADR 0114)"
amount_cases="${MUSICINDEX_LIB:-$root/../../musicindex-lib}/value/cases/amounts.json"
amount_copy="$root/Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json"
[ -f "$amount_cases" ] || fail "musicindex ADR 0114 R-VALUE-4 item 9: $amount_cases is missing. Clone musicindex-lib next to \
the xcode folder, or set MUSICINDEX_LIB to its folder, then run this script again."
cmp -s "$amount_cases" "$amount_copy" || fail "musicindex ADR 0114 R-VALUE-4 item 9: the case file copy differs from musicindex-lib. Copy value/cases/amounts.json of musicindex-lib to Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json again."

echo "==> Core tests (Linux)"
# Without --build-system native, swift test cannot find the GCC 16 C++ headers for BoringSSL in swift-crypto. See ADR 0007.
swift test --build-system native

echo "==> iOS build in Swift 6 language mode (xtool)"
command -v xtool >/dev/null || fail "xtool is not on PATH. Install xtool, then run this script again."
xtool dev build || fail "ADR 0005 §Decision: the iOS build must pass in Swift 6 language mode. Correct the compiler errors above."

echo "==> App Intents in the binary"
command -v llvm-nm >/dev/null || fail "llvm-nm is not on PATH. Install LLVM, then run this script again."
binary="xtool/Rainbrook.app/Rainbrook"
symbols="$(llvm-nm "$binary")"
for intent in 9Rainbrook15PlayRadioIntentV 9Rainbrook15StopRadioIntentV; do
    grep -q "$intent" <<<"$symbols" || fail "ADR 0003 §Invariants: $binary has no $intent symbols. \
The linker removed RadioIntents.o. Make sure that RainbrookApp.init() calls RadioShortcuts.updateAppShortcutParameters()."
done

echo "==> All checks passed"
