#!/usr/bin/env bash
# Builds the Swift binding of musicindex-ffi for SwiftPM (musicindex ADR 0117 R-CORE-7).
# Usage: scripts/build-musicindex-ffi.sh
#
# The script reads the revision below from the musicindex-lib checkout with `git archive`. A change in the checkout
# does not change the build. The script writes Vendor/musicindex-ffi/, which .gitignore excludes:
# - musicindex_ffiFFI.artifactbundle: the static libraries for Linux and iOS, the header and a module map.
# - MusicIndexFFI/MusicIndexFFI.swift: the Swift file that UniFFI generates.
#
# It needs a musicindex-lib checkout at ../../musicindex-lib (or in MUSICINDEX_LIB), the Rust toolchain 1.99.1 with
# the target aarch64-apple-ios, and the iPhone SDK of xtool.
set -euo pipefail

# The musicindex-lib revision of the binding. Change it only in this line.
lib_revision=6b269f7

root="$(cd "$(dirname "$0")/.." && pwd)"
lib="${MUSICINDEX_LIB:-$root/../../musicindex-lib}"
out="$root/Vendor/musicindex-ffi"
work="$root/.build/musicindex-ffi"
toolchain=1.99.1
sdk="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
ios_sdk="$sdk/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS27.0.sdk"

fail() {
    echo "error: $*" >&2
    exit 1
}

[ -d "$lib/.git" ] || fail "musicindex ADR 0117 R-CORE-7: $lib is not a git checkout. Clone musicindex-lib next to the \
xcode folder, or set MUSICINDEX_LIB to its folder, then run this script again."
commit="$(git -C "$lib" rev-parse --verify "$lib_revision^{commit}" 2>/dev/null)" || fail "musicindex ADR 0117 \
R-CORE-7: musicindex-lib has no commit $lib_revision. Run git fetch in $lib, then run this script again."
[ -d "$ios_sdk" ] || fail "musicindex ADR 0117 R-CORE-7: $ios_sdk is missing. Install the Darwin SDK of xtool, then \
run this script again."
rustup run "$toolchain" rustc --print target-libdir --target aarch64-apple-ios >/dev/null 2>&1 \
    && [ -d "$(rustup run "$toolchain" rustc --print target-libdir --target aarch64-apple-ios)" ] \
    || fail "musicindex ADR 0117 R-CORE-7: the Rust toolchain $toolchain has no aarch64-apple-ios. Run \
'rustup target add --toolchain $toolchain aarch64-apple-ios', then run this script again."

stamp="$out/revision"
if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$commit" ]; then
    echo "musicindex-ffi at $commit is already built."
    exit 0
fi

# Extract the revision into a clean folder. tar -m gives each file the current time, so cargo builds the new
# revision. The cargo target folder stays, so the dependencies do not build again.
src="$work/src"
rm -rf "$src"
mkdir -p "$src"
git -C "$lib" archive "$commit" | tar -x -m -C "$src"
export CARGO_TARGET_DIR="$work/target"

# Linux: the host static library. Only --crate-type staticlib, so no cdylib link occurs.
(cd "$src" && cargo "+$toolchain" rustc --locked --release -p musicindex-ffi --lib --crate-type staticlib)
# iOS: ld64.lld cannot link the cdylib, so build only the static library.
(cd "$src" && SDKROOT="$ios_sdk" IPHONEOS_DEPLOYMENT_TARGET=17.0 \
    CARGO_TARGET_AARCH64_APPLE_IOS_LINKER="$sdk/toolset/bin/ld64.lld" \
    cargo "+$toolchain" rustc --locked --release -p musicindex-ffi --lib --crate-type staticlib \
    --target aarch64-apple-ios)
(cd "$src" && cargo "+$toolchain" build --locked --release -p musicindex-ffi --features bindgen --bin uniffi-bindgen)

host_lib="$CARGO_TARGET_DIR/release/libmusicindex_ffi.a"
ios_lib="$CARGO_TARGET_DIR/aarch64-apple-ios/release/libmusicindex_ffi.a"
gen="$work/gen"
rm -rf "$gen"
# uniffi-bindgen reads cargo metadata, so it runs in the source folder.
(cd "$src" && "$CARGO_TARGET_DIR/release/uniffi-bindgen" generate --library "$host_lib" --language swift --out-dir "$gen")

rm -rf "$out"
bundle="$out/musicindex_ffiFFI.artifactbundle"
mkdir -p "$bundle/include" "$bundle/x86_64-unknown-linux-gnu" "$bundle/aarch64-apple-ios" "$out/MusicIndexFFI"
cp "$gen/musicindex_ffiFFI.h" "$bundle/include/"
# musicindex ADR 0117 R-CORE-7 item 2: the generated module map uses "Darwin", and Linux has no such module.
cat > "$bundle/include/module.modulemap" <<'MAP'
module musicindex_ffiFFI {
    header "musicindex_ffiFFI.h"
    export *
}
MAP
cp "$host_lib" "$bundle/x86_64-unknown-linux-gnu/"
cp "$ios_lib" "$bundle/aarch64-apple-ios/"
cat > "$bundle/info.json" <<'JSON'
{
  "schemaVersion": "1.0",
  "artifacts": {
    "musicindex_ffiFFI": {
      "type": "staticLibrary",
      "version": "0.1.0",
      "variants": [
        {
          "path": "x86_64-unknown-linux-gnu/libmusicindex_ffi.a",
          "supportedTriples": ["x86_64-unknown-linux-gnu"],
          "staticLibraryMetadata": {"headerPaths": ["include"], "moduleMapPath": "include/module.modulemap"}
        },
        {
          "path": "aarch64-apple-ios/libmusicindex_ffi.a",
          "supportedTriples": ["arm64-apple-ios"],
          "staticLibraryMetadata": {"headerPaths": ["include"], "moduleMapPath": "include/module.modulemap"}
        }
      ]
    }
  }
}
JSON
cp "$gen/musicindex_ffi.swift" "$out/MusicIndexFFI/MusicIndexFFI.swift"
echo "$commit" > "$stamp"
echo "==> $out (musicindex-lib $commit)"
