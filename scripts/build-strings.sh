#!/usr/bin/env bash
# Compiles the String Catalogs of Rainbrook/ into Configuration/Localization, because xtool does not compile them.
# The catalogs are the only source (musicindex ADR 0162 R-LANG-1). A person does not edit the compiled folders.
# Run this after a change to a catalog, then commit the result.
# Usage: scripts/build-strings.sh [--check]
# --check compares the result with the committed folders and changes nothing.
# XCSTRINGSTOOL can give a different command. The default is xcrun on a Mac and the tool of x86sim on Linux.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/Configuration/Localization"
if [ -n "${XCSTRINGSTOOL:-}" ]; then
    tool=("$XCSTRINGSTOOL")
elif command -v xcrun >/dev/null; then
    tool=(xcrun xcstringstool)
else
    tool=(/etc/aiwrap-x86sim tool xcstringstool)
fi

built="$(mktemp -d)"
trap 'rm -rf "$built"' EXIT
for catalog in Localizable InfoPlist AppShortcuts; do
    "${tool[@]}" compile --output-directory "$built" "$root/Rainbrook/$catalog.xcstrings" >"$built.log" 2>&1 || {
        cat "$built.log" >&2
        echo "error: ${tool[*]} did not compile Rainbrook/$catalog.xcstrings." >&2
        exit 1
    }
done
rm -f "$built.log"

if [ "${1:-}" = "--check" ]; then
    diff -r "$built" "$dest" >&2 || {
        echo "error: ADR 0162 R-LANG-8: Configuration/Localization is not the result of the String Catalogs." \
            "Run scripts/build-strings.sh, then commit the folder." >&2
        exit 1
    }
    for folder in "$dest"/*.lproj; do
        grep -qxF "  - Configuration/Localization/${folder##*/}" "$root/xtool.yml" || {
            echo "error: ADR 0162 R-LANG-3: xtool.yml does not list Configuration/Localization/${folder##*/}." \
                "Add it to resources." >&2
            exit 1
        }
    done
else
    rm -rf "$dest"
    mkdir -p "$dest"
    cp -R "$built"/. "$dest"/
    ls -R "$dest"
fi
