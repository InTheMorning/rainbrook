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

echo "==> Fixed service hosts (Rainbrook ADR 0056)"
python3 - <<'PYTHON'
from pathlib import Path
import re
import sys

hosts = re.compile(rb'api\.musicindex\.org|musicindex\.org/(art|v1|podcast)|"https://musicindex\.org"')
found = False
for path in sorted(Path("Rainbrook").rglob("*")):
    if not path.is_file():
        continue
    source = path.read_bytes()
    if not hosts.search(source):
        continue
    for number, line in enumerate(source.splitlines(), start=1):
        if hosts.search(line):
            found = True
            print(
                f"Rainbrook ADR 0056 §The guard (musicindex ADR 0157 Check 3): "
                f"{path}:{number} holds a fixed service host. Read the base from the node settings, "
                "or use default_node() of musicindex-lib.",
                file=sys.stderr,
            )
sys.exit(1 if found else 0)
PYTHON

echo "==> Plain glyphs (musicindex ADR 0154 R-GLYPH-1)"
circle_variants="$(python3 - <<'PY'
from pathlib import Path
import re

symbol_literal = re.compile(r'"([A-Za-z0-9_.]+)"')
allowed = {
    Path("Rainbrook/Core/DownloadQueue.swift"): {"circle.dashed"},
    Path("Rainbrook/SelectionBar.swift"): {"circle", "checkmark.circle.fill"},
}

for path in sorted(Path("Rainbrook").rglob("*.swift")):
    for number, line in enumerate(path.read_text().splitlines(), start=1):
        for symbol in symbol_literal.findall(line):
            if "circle" in symbol.split(".") and symbol not in allowed.get(path, ()):
                print(f'{path}:{number} names the circle variant "{symbol}".')
PY
)" || fail "musicindex ADR 0154 R-GLYPH-1: the script cannot examine the Swift source."
[ -z "$circle_variants" ] || fail "musicindex ADR 0154 R-GLYPH-1
$circle_variants
Use the plain glyph."

echo "==> App text (musicindex ADR 0162 R-LANG-8)"
# xtool does not compile a String Catalog, so Configuration/Localization has the compiled folders. The catalogs in
# Rainbrook/ are the only source. A person does not edit the compiled folders.
python3 scripts/check-strings.py || fail "musicindex ADR 0162: correct the texts that the lines above name."
scripts/build-strings.sh --check || fail "musicindex ADR 0162 R-LANG-8: run scripts/build-strings.sh, then commit \
Configuration/Localization."

echo "==> musicindex-ffi binding (musicindex ADR 0117 R-CORE-7)"
# The value case file runs in musicindex-lib through the binding (musicindex ADR 0117 R-CORE-8).
scripts/build-musicindex-ffi.sh || fail "musicindex ADR 0117 R-CORE-7: the binding of musicindex-lib did not build. \
Correct the error above, then run this script again."

echo "==> Design tokens (musicindex ADR 0032 R-DOT-2)"
tokens_file="${MUSICINDEX_ASSETS:-$root/../../musicindex-assets}/tokens/tokens.json"
tokens_copy="$root/Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json"
[ -f "$tokens_file" ] || fail "musicindex ADR 0032 R-DOT-2: $tokens_file is missing. Clone musicindex-assets next to the xcode folder, or set MUSICINDEX_ASSETS, then run this script again."
cmp -s "$tokens_file" "$tokens_copy" || fail "musicindex ADR 0032 R-DOT-2: the tokens.json copy differs from musicindex-assets. Copy tokens/tokens.json of musicindex-assets to Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json again, then update Rainbrook/Core/LiveDotStyle.swift."

echo "==> Asset copies (musicindex ADR 0147 R-ASSETS-4)"
assets="${MUSICINDEX_ASSETS:-$root/../../musicindex-assets}"
assets_check="$assets/scripts/check.py"
[ -f "$assets_check" ] || fail "musicindex ADR 0147 R-ASSETS-4: $assets_check is missing. Clone musicindex-assets next to the xcode folder, or set MUSICINDEX_ASSETS, then run this script again."
# compare matches a renamed copy by the end of its path after a "/", so give absolute folders.
compare_out="$(python3 "$assets_check" compare "$root/Rainbrook" "$root/Tests/RainbrookCoreTests/Vectors/musicindex-assets")" \
    || { echo "$compare_out" >&2; fail "musicindex ADR 0147 R-ASSETS-4: a copy differs from musicindex-assets. Copy each file that the lines above name again from musicindex-assets, then run this script again."; }
echo "$compare_out"
grep -q "^same: .*/AppIcon.appiconset/icon.png = brand/rainbrook-icon-square-1024.png$" <<<"$compare_out" \
    || fail "musicindex ADR 0147 R-ASSETS-4: compare did not examine Rainbrook/Assets.xcassets/AppIcon.appiconset/icon.png. Copy brand/rainbrook-icon-square-1024.png of musicindex-assets to that path, or correct scripts/copies.json of musicindex-assets."

echo "==> On-screen keyboard (ADR 0043)"
python3 - <<'PY'
from pathlib import Path
import sys

missing = []
for path in sorted(Path("Rainbrook").rglob("*.swift")):
    source = path.read_text()
    if any(field in source for field in ("TextField(", "SecureField(", "TextEditor(")):
        if ".keyboardDismissal(" not in source:
            missing.append(path)
for path in missing:
    print(
        f"ADR 0043 item 5: {path} has a text field but does not apply the shared keyboard modifier. "
        "Add .keyboardDismissal() to the root Form of the screen, or .keyboardDismissal(.part) "
        "when a parent screen applies it.",
        file=sys.stderr,
    )
sys.exit(1 if missing else 0)
PY

echo "==> Xcode project sources (ADR 0059)"
# The package product RainbrookCore compiles Rainbrook/Core. Xcode ignores a folder name in membershipExceptions, so it
# compiled these files again in the app target (TestFlight run 51588102508, 2026-12-24).
python3 - <<'PY' || fail "ADR 0059 item 11: the app target of Rainbrook.xcodeproj must not compile Rainbrook/Core. Correct \
the lines above."
from pathlib import Path
import re
import sys

project = Path("Rainbrook.xcodeproj/project.pbxproj").read_text()
problems = []
for settings in re.findall(r"buildSettings = \{(.*?)\n\t\t\t\};", project, re.DOTALL):
    if "PRODUCT_BUNDLE_IDENTIFIER" in settings and 'EXCLUDED_SOURCE_FILE_NAMES = "Rainbrook/Core/*";' not in settings:
        problems.append('A configuration of the app target has no EXCLUDED_SOURCE_FILE_NAMES = "Rainbrook/Core/*".')
for path in sorted(Path("Rainbrook/Core").glob("*/**/*.swift")):
    problems.append(f"{path} is in a subfolder, and the pattern Rainbrook/Core/* does not match it. Move it up.")
print("\n".join(problems), file=sys.stderr)
sys.exit(1 if problems else 0)
PY

echo "==> Core tests (Linux)"
swift test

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
# The committed metadata named a provider of the old module CitizenRadio, and each App Shortcut failed to run.
metadata="Configuration/AppIntents/Metadata.appintents/extract.actionsdata"
provider="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["autoShortcutProviderMangledName"])' \
    "$metadata")" || fail "ADR 0003 §Invariants: $metadata has no autoShortcutProviderMangledName."
grep -q "$provider" <<<"$symbols" || fail "ADR 0003 §Invariants: $metadata names the App Shortcuts provider \
$provider, and $binary has no such type. Run scripts/generate-app-intents-metadata.sh, then commit \
Configuration/AppIntents/Metadata.appintents."

echo "==> All checks passed"
