#!/usr/bin/env bash
# Probe: build rainbrook-probe, generate the Swift bindings and make the SwiftPM binary target.
# Usage: probes/rust-core/build.sh [TRIPLE ...]
# The default triple is x86_64-unknown-linux-gnu. Add aarch64-apple-ios for the iPhone build.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
cd "$here"
triples=("$@")
[ ${#triples[@]} -gt 0 ] || triples=(x86_64-unknown-linux-gnu)

sdk="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
ios_sdk="$sdk/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS27.0.sdk"

for triple in "${triples[@]}"; do
    case "$triple" in
        aarch64-apple-ios)
            # The xtool tool set has ld64.lld. A staticlib needs no link step, but rustc checks the linker.
            SDKROOT="$ios_sdk" IPHONEOS_DEPLOYMENT_TARGET=17.0 \
                CARGO_TARGET_AARCH64_APPLE_IOS_LINKER="$sdk/toolset/bin/ld64.lld" \
                cargo build --release --target "$triple"
            ;;
        *)
            cargo build --release --target "$triple"
            ;;
    esac
done

cargo build --release --features bindgen --bin uniffi-bindgen
host_lib="target/x86_64-unknown-linux-gnu/release/librainbrook_probe.a"
[ -f "$host_lib" ] || cargo build --release --target x86_64-unknown-linux-gnu
gen="target/bindings"
rm -rf "$gen"
./target/release/uniffi-bindgen generate --library "$host_lib" --language swift --out-dir "$gen"

swift_dir="$here/swift"
mkdir -p "$swift_dir/RainbrookProbe"
cp "$gen/rainbrook_probe.swift" "$swift_dir/RainbrookProbe/RainbrookProbe.swift"

# The generated module map uses "Darwin", and Linux has no such module. This map has no "use" line.
bundle="$swift_dir/RainbrookProbeFFI.artifactbundle"
rm -rf "$bundle"
mkdir -p "$bundle/include"
cp "$gen/rainbrook_probeFFI.h" "$bundle/include/"
cat > "$bundle/include/module.modulemap" <<'MAP'
module rainbrook_probeFFI {
    header "rainbrook_probeFFI.h"
    export *
}
MAP
variants=""
for triple in "${triples[@]}"; do
    case "$triple" in
        x86_64-unknown-linux-gnu) swift_triple=x86_64-unknown-linux-gnu ;;
        aarch64-apple-ios) swift_triple=arm64-apple-ios ;;
        *) continue ;;
    esac
    mkdir -p "$bundle/$triple"
    cp "target/$triple/release/librainbrook_probe.a" "$bundle/$triple/"
    [ -z "$variants" ] || variants="$variants,"
    variants="$variants{\"path\":\"$triple/librainbrook_probe.a\",\"supportedTriples\":[\"$swift_triple\"],\"staticLibraryMetadata\":{\"headerPaths\":[\"include\"],\"moduleMapPath\":\"include/module.modulemap\"}}"
done
cat > "$bundle/info.json" <<JSON
{"schemaVersion":"1.0","artifacts":{"rainbrook_probeFFI":{"type":"staticLibrary","version":"0.1.0","variants":[$variants]}}}
JSON
echo "==> $bundle"
