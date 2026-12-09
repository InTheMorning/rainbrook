# x86sim Task 001: Simulator Build Of Rainbrook

Status: done, with the open items in §Results.
Source: spike S2 of aiwrap ADR 0040, `/home/citizen/build/x86sim-spike/S2-results.md`, section "Open Items".

## Goal

Rainbrook builds for the iOS simulator of x86sim with `xtool` and with the x86sim `xcodebuild`.
This task corrects two of the four faults of spike S2. The main session corrects the Xcode project and the App
Intents metadata.

- Fault 2: `Vendor/musicindex-ffi/musicindex_ffiFFI.artifactbundle` has no simulator library.
- Fault 3: `BuildValuesPlugin` needs the host tool `BuildValuesTool`. Swift Build on Linux compiles that tool with
  the Darwin resource folder, and the compile fails.

## Operator Choices

- Operator choice 2026-12-08: the plugin runs a shell script through `/bin/sh`. The tool `BuildValuesTool` is
  deleted. The script applies the same rules (musicindex ADR 0083 R-VERSION-8 item 1).
- Operator choice 2026-12-08: the bundle gets a third variant for the simulator. musicindex ADR 0117 R-CORE-7
  permits this, so no new ADR is necessary.
- Operator choice 2026-12-08: the FFI script removes the members of the compiler builtins from the two iPhone
  libraries. The app link uses `libclang_rt` for these functions.
- Operator choice 2026-12-08: `Rainbrook.xcodeproj` reads `Rainbrook/` as a synchronized folder and links the
  package products `RainbrookCore`, `RainbrookBuildValues` and `MusicIndexFFI`.
- Operator choice 2026-12-08: `scripts/generate-app-intents-metadata.sh` reads
  `APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING` (default `YES`). The phrase training step of the x86sim xcodebuild stops
  with a divide by zero, so the x86sim run sets `NO`. The committed metadata comes from that run. It has no
  `AudioStarting` system protocol and no `root.ssu.yaml` (ADR 0003 §Consequences).

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Binding build | extend | scripts/build-musicindex-ffi.sh | The script builds the bundle. It gets the simulator slice. |
| Build values plugin | extend | Plugins/BuildValuesPlugin/plugin.swift | The plugin stays. Only its command changes. |
| Build values writer | new | scripts/write-build-values.sh | Searched scripts, Tools and ~/build/musicindex-lib. Only the Swift tool BuildValuesTool had these rules, and Swift Build cannot compile it on Linux for iOS. |

## Files To Read

- `/home/citizen/build/x86sim-spike/S2-results.md`, sections "Build 4", "Changes In The Copy" and "Build 5 and
  Build 6".
- `Package.swift`. The main session already changed it. Do not change it.
- `scripts/build-musicindex-ffi.sh`, `Plugins/BuildValuesPlugin/plugin.swift`, `Tools/BuildValuesTool/main.swift`.
- `/home/citizen/.agents/skills/asd-ste100/SKILL.md` for each comment and message.

## Files To Change

1. `scripts/build-musicindex-ffi.sh`:
   - Build also `--target aarch64-apple-ios-sim` with
     `SDKROOT=$sdk/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk` and
     `IPHONEOS_DEPLOYMENT_TARGET=17.0`. Use the linker variable `CARGO_TARGET_AARCH64_APPLE_IOS_SIM_LINKER`.
   - Use the SDK folders without a version number (`iPhoneOS.sdk`, `iPhoneSimulator.sdk`).
   - Check that the toolchain has the target `aarch64-apple-ios-sim`, with the same error form as the current check.
   - Copy the library to `aarch64-apple-ios-simulator/libmusicindex_ffi.a` in the bundle. Add a variant in
     `info.json` with `"supportedTriples": ["arm64-apple-ios-simulator"]`.
   - Remove the builtins members from each iPhone library (device and simulator). A member goes when each global
     symbol that it defines is also defined in the clang runtime library of the same platform:
     `$sdk/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/clang/lib/darwin/libclang_rt.ios.a` and
     `libclang_rt.iossim.a`. Find these files first; if the path is different, use the real path. Use `llvm-nm` and
     `llvm-ar` from PATH. Do not use member names, because they contain compiler hash values. Remove only members
     with at least one global defined symbol. Print the number of removed members for each library.
   - The script must stop with an error if the number of removed members is 0. The S2 spike removed 144 members.
   - Change the stamp so that a change of the script builds the bundle again. Example: write
     `"$commit layout-2"` in the stamp and compare with that value.
2. `scripts/write-build-values.sh` (new, executable, `#!/bin/sh`, POSIX `sh`):
   - Usage: `write-build-values.sh <package directory> <output file>`.
   - The same rules and the same output as `Tools/BuildValuesTool/main.swift`, including the escape of `\` and `"`.
3. `Plugins/BuildValuesPlugin/plugin.swift`: the command runs `/bin/sh` with the arguments
   `<package>/scripts/write-build-values.sh <package> <output>`. Add the script to the input files. Remove
   `context.tool(named:)`. Change the comment at the top.
4. Delete `Tools/BuildValuesTool/` with `git rm`.
5. `Tools/RainbrookBuildValues/RainbrookBuildValues.swift`: correct the comment if it names the tool.

## Acceptance Criteria (Mechanical)

1. `bash -n scripts/build-musicindex-ffi.sh` and `sh -n scripts/write-build-values.sh` pass.
2. `scripts/build-musicindex-ffi.sh` passes. The bundle has three variants. `llvm-objdump --macho --private-headers`
   on a member of the simulator library shows `platform 7` or `IOSSIMULATOR`.
3. `RAINBROOK_GIT_REVISION=abc RAINBROOK_BUILT_AT=2026-01-01T00:00:00Z sh scripts/write-build-values.sh . out.swift`
   writes the two values. Without the two variables, it writes the short hash and a UTC time. Delete `out.swift`.
4. `swift build` passes on Linux. `grep -r BuildValuesTool` finds no file except the task files.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Rules

- Do not commit. Leave the changes in the working tree and report them.
- Do not change `Package.swift`, `Rainbrook.xcodeproj`, `Configuration/` or musicindex-lib.
- If a step needs an architecture decision, stop and report.

## Results (2026-12-08)

- Criteria 1 to 5 pass. The gate ran with test wrappers that send the `aarch64-apple-ios-sim` builds to the
  toolchain `stable` (rustc 1.99.1, the same build). In the sandbox, the toolchain 1.99.1 has no
  `aarch64-apple-ios-sim` target, and the rustup folder is read-only.
- After the operator added the target to the toolchain 1.99.1, the gate passed again without the wrappers.
- The x86sim xcodebuild builds `Rainbrook.xcodeproj` for the simulator. The app installs and starts on x86sim.
- Spotlight and the Shortcuts app show "Play Rainbrook" and "Stop Rainbrook".
- Open: a Play or Stop run from the Shortcuts app does not perform the intent on x86sim. Stop shows "There was a
  problem running the shortcut." Play shows no error and does not play. The app log shows
  `Cache miss for <unknown>:StopRadioIntent` and `effectiveBundleIdentifier: (null)`, then no perform step.
  The cause is not known. The two intents stop at the same step.
- The operator ran the two shortcuts on an iPhone on 2026-12-08. They worked. Thus the fault on x86sim is an
  x86sim defect.
- Open: playback from a locked phone, and the Siri phrases without `root.ssu.yaml`.
