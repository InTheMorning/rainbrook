#!/usr/bin/env bash
# Builds the Swift binding of musicindex-ffi for SwiftPM (musicindex ADR 0117 R-CORE-7).
# Usage: scripts/build-musicindex-ffi.sh
#
# The script reads the revision below from the musicindex-lib checkout with `git archive`. A change in the checkout
# does not change the build. The script writes Vendor/musicindex-ffi/, which .gitignore excludes:
# - On Linux, musicindex_ffiFFI.artifactbundle: the static libraries for Linux and iOS, the header and a module map.
# - On macOS, musicindex_ffiFFI.xcframework: the static libraries for iOS, the same header and module map (ADR 0059).
# - MusicIndexFFI/MusicIndexFFI.swift: the Swift file that UniFFI generates.
# - MusicIndexFFI/ThirdPartyNotices.swift: the notices of the Licenses screen (musicindex ADR 0145 R-ABOUT-3 and
#   R-ABOUT-4). It holds the Rust notices file of the pinned revision, the license texts of the app and of the lib,
#   and the crates that `cargo tree` gives for the iOS targets.
#
# It needs a musicindex-lib checkout at ../../musicindex-lib (or in MUSICINDEX_LIB), the Rust toolchain 1.99.1 with
# the targets aarch64-apple-ios and aarch64-apple-ios-sim. On Linux it needs the iPhone SDKs of xtool. On macOS it
# needs Xcode, and the llvm-tools component of the Rust toolchain on PATH. macOS has bash 3.2, so use no newer syntax.
set -euo pipefail

# The musicindex-lib revision of the binding. Change it only in this line.
lib_revision=49498160b9db7d02d58f4ca604554e7b8f1a233f

root="$(cd "$(dirname "$0")/.." && pwd)"
lib="${MUSICINDEX_LIB:-$root/../../musicindex-lib}"
out="$root/Vendor/musicindex-ffi"
work="$root/.build/musicindex-ffi"
toolchain=1.99.1
system="$(uname -s)"
sdk="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
ios_sdk="$sdk/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
sim_sdk="$sdk/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk"
runtime="$sdk/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/clang/lib/darwin"

fail() {
    echo "error: $*" >&2
    exit 1
}

[ -d "$lib/.git" ] || fail "musicindex ADR 0117 R-CORE-7: $lib is not a git checkout. Clone musicindex-lib next to the \
xcode folder, or set MUSICINDEX_LIB to its folder, then run this script again."
commit="$(git -C "$lib" rev-parse --verify "$lib_revision^{commit}" 2>/dev/null)" || fail "musicindex ADR 0117 \
R-CORE-7: musicindex-lib has no commit $lib_revision. Run git fetch in $lib, then run this script again."
if [ "$system" = Darwin ]; then
    ios_sdk="$(xcrun --sdk iphoneos --show-sdk-path)" || fail "ADR 0059: Xcode has no iPhone SDK. Select an Xcode \
with xcode-select or DEVELOPER_DIR, then run this script again."
    sim_sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)" || fail "ADR 0059: Xcode has no iPhone simulator SDK."
    runtime="$(xcrun clang --print-resource-dir)/lib/darwin"
fi
[ -d "$ios_sdk" ] || fail "musicindex ADR 0117 R-CORE-7: $ios_sdk is missing. Install the Darwin SDK of xtool, then \
run this script again."
[ -d "$sim_sdk" ] || fail "musicindex ADR 0117 R-CORE-7: $sim_sdk is missing. Install the Darwin SDK of xtool."
for target in aarch64-apple-ios aarch64-apple-ios-sim; do
    rustup run "$toolchain" rustc --print target-libdir --target "$target" >/dev/null 2>&1 \
        && [ -d "$(rustup run "$toolchain" rustc --print target-libdir --target "$target")" ] \
        || fail "musicindex ADR 0117 R-CORE-7: the Rust toolchain $toolchain has no $target. Run \
'rustup target add --toolchain $toolchain $target', then run this script again."
done
for library in libclang_rt.ios.a libclang_rt.iossim.a; do
    [ -f "$runtime/$library" ] || fail "The clang runtime $runtime/$library is missing."
done
for tool in python3 llvm-nm llvm-ar; do
    command -v "$tool" >/dev/null || fail "$tool is not on PATH. Install it, then run this script again."
done

# musicindex ADR 0145 R-ABOUT-4: the Licenses screen shows the Rust standard library notice of the notices file. That
# notice must be for the rustc that builds the binary.
rustc_version="$(rustup run "$toolchain" rustc --version | cut -d ' ' -f 2)"
notices_version="$(git -C "$lib" show "$commit:ffi/notices/THIRD-PARTY-NOTICES.txt" \
    | sed -n 's/^The binary contains the Rust standard library of rustc \([0-9][0-9.]*\) .*/\1/p' | head -n 1)"
[ -n "$notices_version" ] || fail "musicindex ADR 0145 R-ABOUT-4: THIRD-PARTY-NOTICES.txt of musicindex-lib $commit \
has no line 'The binary contains the Rust standard library of rustc VERSION'. Pin a musicindex-lib revision whose \
notices file has the Rust standard library section."
[ "$notices_version" = "$rustc_version" ] || fail "musicindex ADR 0145 R-ABOUT-4: this script builds with rustc \
$rustc_version, but THIRD-PARTY-NOTICES.txt of musicindex-lib $commit gives the Rust standard library of rustc \
$notices_version. Ask the lib session to make the notices file with rustc $rustc_version and pin that revision, or \
change toolchain= in this script to $notices_version."

stamp="$out/revision"
layout="$commit layout-4 $system $(cat "$0" "$root/LICENSE" "$root/LICENSE-EXCEPTION" | git hash-object --stdin)"
if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$layout" ]; then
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

# The host static library. Only --crate-type staticlib, so no cdylib link occurs.
(cd "$src" && cargo "+$toolchain" rustc --locked --release -p musicindex-ffi --lib --crate-type staticlib)
# iOS: ld64.lld cannot link the cdylib, so build only the static library.
build_ios() {
    (cd "$src" && IPHONEOS_DEPLOYMENT_TARGET=17.0 cargo "+$toolchain" rustc --locked --release -p musicindex-ffi --lib \
        --crate-type staticlib --target "$1")
}
if [ "$system" = Darwin ]; then
    # SDKROOT of iOS would also apply to the build scripts, which run on macOS. The compiler finds each SDK with xcrun.
    build_ios aarch64-apple-ios
    build_ios aarch64-apple-ios-sim
else
    SDKROOT="$ios_sdk" CARGO_TARGET_AARCH64_APPLE_IOS_LINKER="$sdk/toolset/bin/ld64.lld" build_ios aarch64-apple-ios
    SDKROOT="$sim_sdk" CARGO_TARGET_AARCH64_APPLE_IOS_SIM_LINKER="$sdk/toolset/bin/ld64.lld" \
        build_ios aarch64-apple-ios-sim
fi
(cd "$src" && cargo "+$toolchain" build --locked --release -p musicindex-ffi --features bindgen --bin uniffi-bindgen)

host_lib="$CARGO_TARGET_DIR/release/libmusicindex_ffi.a"
ios_lib="$CARGO_TARGET_DIR/aarch64-apple-ios/release/libmusicindex_ffi.a"
sim_lib="$CARGO_TARGET_DIR/aarch64-apple-ios-sim/release/libmusicindex_ffi.a"
gen="$work/gen"
rm -rf "$gen"
# uniffi-bindgen reads cargo metadata, so it runs in the source folder.
(cd "$src" && "$CARGO_TARGET_DIR/release/uniffi-bindgen" generate --library "$host_lib" --language swift --out-dir "$gen")

rm -rf "$out"
bundle="$out/musicindex_ffiFFI.artifactbundle"
if [ "$system" = Darwin ]; then
    # xcodebuild copies the files of this folder into the XCFramework.
    bundle="$work/xcframework-input"
    rm -rf "$bundle"
fi
mkdir -p "$bundle/include" "$bundle/aarch64-apple-ios" "$bundle/aarch64-apple-ios-simulator" "$out/MusicIndexFFI"
cp "$gen/musicindex_ffiFFI.h" "$bundle/include/"
# musicindex ADR 0117 R-CORE-7 item 2: the generated module map uses "Darwin", and Linux has no such module.
cat > "$bundle/include/module.modulemap" <<'MAP'
module musicindex_ffiFFI {
    header "musicindex_ffiFFI.h"
    export *
}
MAP
cp "$ios_lib" "$bundle/aarch64-apple-ios/"
cp "$sim_lib" "$bundle/aarch64-apple-ios-simulator/"
# Remove only members whose global definitions all occur in the platform's clang runtime.
# Keep the Cargo libraries unchanged, so a failed run can repeat the removal.
python3 - "$bundle" "$runtime" <<'PY'
import re
import subprocess
import sys
from pathlib import Path

bundle, runtime = map(Path, sys.argv[1:])


def definitions(path):
    output = subprocess.check_output([
        "llvm-nm", "--arch=arm64", "--defined-only", "--extern-only",
        "--format=posix", "--print-file-name", str(path),
    ], text=True, stderr=subprocess.DEVNULL)
    members = {}
    for line in output.splitlines():
        match = re.fullmatch(r".*\[(.+)\]: (\S+)\s+.*", line)
        if not match:
            if line.strip():
                raise SystemExit(f"error: Cannot read the llvm-nm output: {line}")
            continue
        member, symbol = match.groups()
        members.setdefault(member, set()).add(symbol)
    return members


for platform, name in [("aarch64-apple-ios", "ios"), ("aarch64-apple-ios-simulator", "iossim")]:
    library = bundle / platform / "libmusicindex_ffi.a"
    runtime_members = definitions(runtime / f"libclang_rt.{name}.a")
    runtime_symbols = set().union(*runtime_members.values())
    removed = [member for member, symbols in definitions(library).items() if symbols <= runtime_symbols]
    if not removed:
        raise SystemExit(f"error: No compiler builtins members were removed from {library}.")
    subprocess.run(["llvm-ar", "d", str(library), *removed], check=True)
    print(f"Removed {len(removed)} compiler builtins members from {library}.")
PY
if [ "$system" = Darwin ]; then
    xcodebuild -create-xcframework \
        -library "$bundle/aarch64-apple-ios/libmusicindex_ffi.a" -headers "$bundle/include" \
        -library "$bundle/aarch64-apple-ios-simulator/libmusicindex_ffi.a" -headers "$bundle/include" \
        -output "$out/musicindex_ffiFFI.xcframework"
else
    mkdir -p "$bundle/x86_64-unknown-linux-gnu"
    cp "$host_lib" "$bundle/x86_64-unknown-linux-gnu/"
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
        },
        {
          "path": "aarch64-apple-ios-simulator/libmusicindex_ffi.a",
          "supportedTriples": ["arm64-apple-ios-simulator"],
          "staticLibraryMetadata": {"headerPaths": ["include"], "moduleMapPath": "include/module.modulemap"}
        }
      ]
    }
  }
}
JSON
fi
cp "$gen/musicindex_ffi.swift" "$out/MusicIndexFFI/MusicIndexFFI.swift"

# musicindex ADR 0145 R-ABOUT-4 item 3: copy the Rust notices file of the pinned revision. The crate list of the
# Licenses screen is the dependency tree of the iOS targets (R-ABOUT-3 item 4). Each crate must have its notices.
crates="$work/ios-crates.txt"
for target in aarch64-apple-ios aarch64-apple-ios-sim; do
    (cd "$src" && cargo "+$toolchain" tree -p musicindex-ffi -e normal,no-proc-macro --target "$target" --locked \
        --prefix none -f '{p}')
done > "$crates"
python3 - "$src" "$root" "$crates" "$commit" "$out/MusicIndexFFI/ThirdPartyNotices.swift" <<'PY'
import re
import sys
from pathlib import Path

src, root, crates_file, commit, swift = sys.argv[1:]
src, root = Path(src), Path(root)
notices = (src / "ffi/notices/THIRD-PARTY-NOTICES.txt").read_text()
crates = set()
for line in Path(crates_file).read_text().splitlines():
    words = line.split()
    # A path crate is a crate of musicindex-lib. "(*)" marks a crate that cargo tree printed before.
    if len(words) < 2 or (len(words) > 2 and words[2].startswith("(/")):
        continue
    crates.add(f"{words[0]} {words[1].removeprefix('v')}")
listed = set(re.findall(r"^([A-Za-z0-9_.-]+ [0-9][^ ]*)\n  License: ", notices, re.MULTILINE))
missing = sorted(crates - listed)
if missing:
    raise SystemExit(
        "error: musicindex ADR 0145 R-ABOUT-4: THIRD-PARTY-NOTICES.txt of musicindex-lib " + commit + " has no entry "
        "for " + ", ".join(missing) + ". Ask the lib session to make the notices file again, then pin that revision."
    )


def literal(text):
    hashes = "#"
    while f'"{hashes}' in text or f"\\{hashes}" in text:
        hashes += "#"
    return f'{hashes}"""\n{text}\n"""{hashes}'


names = ",\n".join(f'        "{crate}"' for crate in sorted(crates))
Path(swift).write_text(f"""// Written by scripts/build-musicindex-ffi.sh. Do not edit this file.
// musicindex ADR 0145 R-ABOUT-3 and R-ABOUT-4: the notices of the Licenses screen.

public enum ThirdPartyNotices {{
    /// The musicindex-lib revision of the binding.
    public static let libRevision = "{commit}"
    /// The crates in the iOS binary, as "name version", from cargo tree of the iOS targets.
    public static let iosCrates: [String] = [
{names}
    ]
    /// ffi/notices/THIRD-PARTY-NOTICES.txt of musicindex-lib.
    public static let rustNotices = {literal(notices.rstrip())}
    /// LICENSE of the app.
    public static let appLicense = {literal((root / "LICENSE").read_text().rstrip())}
    /// LICENSE-EXCEPTION of the app.
    public static let appLicenseException = {literal((root / "LICENSE-EXCEPTION").read_text().rstrip())}
    /// LICENSE of musicindex-lib.
    public static let libLicense = {literal((src / "LICENSE").read_text().rstrip())}
    /// LICENSE-EXCEPTION of musicindex-lib.
    public static let libLicenseException = {literal((src / "LICENSE-EXCEPTION").read_text().rstrip())}
}}
""")
print(f"Wrote the notices of {len(crates)} crates.")
PY
echo "$layout" > "$stamp"
echo "==> $out (musicindex-lib $commit)"
