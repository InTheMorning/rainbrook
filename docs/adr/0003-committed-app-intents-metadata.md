# ADR 0003: Committed App Intents metadata

- Status: accepted
- Date: 2026-10-04
- Revised: 2026-12-08. The x86sim xcodebuild on Linux can also make the metadata. A guard in `scripts/check.sh` replaces the manual check of the provider name.
- Class: situational. Supersede this record when xtool makes App Intents metadata, or when the app stops using xtool.

## Context

iOS finds App Intents through a `Metadata.appintents` directory in the app bundle.
Xcode makes this directory with `appintentsmetadataprocessor`, a macOS program.
xtool has no replacement for that program ([xtool issue 145](https://github.com/xtool-org/xtool/issues/145)).
The development computer for this app is Linux.

A first proposal copied the metadata into the app after `xtool dev build --sign` and then ran `xtool install`.
`xtool install` signs the app again.
The xtool signer reads the prefixed bundle ID and adds the prefix again (`DeveloperServicesAddAppOperation.upsertApp`).
The xtool source shows that the result is `XTL-<team>.XTL-<team>.<bundleID>` and one more App ID for each install.

The first device test showed the actions in Shortcuts, but each action reported an internal error.
SwiftPM links the `CitizenRadio` library into the xtool app as a static archive.
The linker takes only the archive members that other code refers to, and no code referred to `RadioIntents.o`.
The binary had no intent types and did not link AppIntents.

## Decision

- The repository contains the metadata that Xcode makes, in `Configuration/AppIntents/Metadata.appintents`.
- `xtool.yml` lists that directory in `resources`. xtool copies it to the bundle root before it signs.
- `xtool dev` builds, signs one time, and installs. No script changes the app after signing.
- The Swift package compiles `CitizenRadio/RadioIntents.swift`.
- `CitizenRadioApp.init()` calls `RadioShortcuts.updateAppShortcutParameters()`. This reference keeps `RadioIntents.o` in the binary.
- After a change to `RadioIntents.swift`, a person runs `scripts/generate-app-intents-metadata.sh` and commits the result.
  The script runs with the xcodebuild of Xcode on a Mac, or with the xcodebuild of x86sim on Linux (`XCODEBUILD`).
  The x86sim run also sets `APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO`.

## Alternatives considered

- Copy the metadata after signing and install with `xtool install`. This signs two times and changes the bundle ID, as the Context section tells.
- Write the metadata by hand on Linux. The format is undocumented, and the result cannot be tested without a device.
- Use URL actions only. They open the app and can require unlocking, so they cannot start playback from a locked phone.

## Consequences

- Shortcuts reads the actions from `extract.actionsdata`, which contains no bundle ID.
- The phrase training step of Xcode writes `root.ssu.yaml`. The x86sim xcodebuild stops in that step, so an x86sim run sets
  `APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO`, and the result has no `root.ssu.yaml`.
  The committed metadata comes from x86sim and has no `root.ssu.yaml`.
  It is not known if Siri then accepts only the exact phrases. A Bluetooth automation does not use a phrase.
- A `root.ssu.yaml` from Xcode contains `org.rainbrook.Rainbrook`, but xtool installs the app as `XTL-<team>.org.rainbrook.Rainbrook`.
  This difference can stop the Siri voice phrases. It is not known if it does.
- A change to the intents without new metadata gives no build error. The actions can then fail on the iPhone.
  The gate finds a changed provider type name, but not a changed phrase or parameter.
- The x86sim metadata processor writes no system protocol for an action.
  The Xcode output had `com.apple.link.systemProtocol.AudioStarting` for each `AudioPlaybackIntent`.
  On 2026-12-08, the two shortcuts with this metadata worked on an iPhone.
  It is not known if iOS needs this protocol to start playback from a locked phone. This point is open until a device test.

## Invariants

- The app entry refers to `RadioShortcuts`.
  `AppIntentsLinkTests.testAppEntryKeepsIntentsInStaticArchive` and the symbol check in `scripts/check.sh` enforce this rule.

- `Configuration/AppIntents/Metadata.appintents` agrees with `Rainbrook/RadioIntents.swift`.
  The guard in `scripts/check.sh` finds the `autoShortcutProviderMangledName` of `extract.actionsdata` in the app binary.
  The rule broke when the module name changed from `CitizenRadio` to `Rainbrook`.
  Manual check for a phrase or parameter change: run `scripts/generate-app-intents-metadata.sh` after the change.
- No step adds files to the app after xtool signs it.
  Manual check: the install procedure is `xtool dev` only. This rule has not broken in a commit, so it has no test.
