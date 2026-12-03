# Socket.IO boost task 001: The song key, the reconnect rule and the block settings in Core

- Decision: [ADR 0038](../adr/0038-socket-io-timing-and-auto-boost.md). ADR 0005 for Swift 6 and the gate.
- Depends on: nothing.
- The main session does the wiring in `Rainbrook/TrackInfoModel.swift`, `Rainbrook/BoostModel.swift`,
  `Rainbrook/SettingsView.swift` and `Rainbrook/WalletSettingsView.swift` after this task. Do not change those files.

## Goal

`Rainbrook/Core/` gets the parts of ADR 0038 that run on Linux:

- the block type of a `remoteValue` payload
- the song key of a Socket.IO state (ADR 0038 rule 4)
- the reconnect rule for the song key (ADR 0038 rule 7)
- the four block type switches in the settings store and in the settings draft (ADR 0038 rule 9)

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Payload to display state mapper | extend | Rainbrook/Core/RemoteValueDisplay.swift | Add the block type and the song key to the existing mapper. |
| Display state type | reuse | Rainbrook/Core/TrackDisplay.swift | The song key reads `TrackDisplay.value` (`ValueIdentity`). |
| Update type | reuse | Rainbrook/Core/EventStreamClient.swift | The reconnect rule reads `EventStreamUpdate.status` values. |
| Boost trigger | reuse | Rainbrook/Core/BoostTrigger.swift | The trigger takes the key as an ICY text. Do not change it. |
| Settings store | extend | Rainbrook/Core/BoostSettings.swift | Add four boolean keys with defaults. |
| Settings draft | extend | Rainbrook/Core/StreamSettingsDraft.swift | Add four booleans, as for `boostEnabled`. |
| Reconnect rule for the song key | new | Rainbrook/Core/SocketIOSongKeys.swift | Searched rainbrook and ~/build/musicindex-lib on 2026-12-02. No code maps a block type or a song key, and no code tracks a reconnect of the Socket.IO client. |

## Files to read

- `docs/adr/0038-socket-io-timing-and-auto-boost.md` (all rules), and `docs/adr/0036-boosts.md` §The trigger and
  §The switch back
- `Rainbrook/Core/RemoteValueDisplay.swift`, `Tests/RainbrookCoreTests/RemoteValueDisplayTests.swift` (the inline
  payloads of the 2026-11-26 capture)
- `Rainbrook/Core/TrackDisplay.swift` (`ValueIdentity`)
- `Rainbrook/Core/BoostTrigger.swift`, `Tests/RainbrookCoreTests/BoostTriggerTests.swift`
- `Rainbrook/Core/EventStreamClient.swift` (`EventStreamUpdate`, `EventStreamStatus`)
- `Rainbrook/Core/SocketIOEventClient.swift` (the status sequence: `.connecting`, `.live`, `.waiting(seconds:)`)
- `Rainbrook/Core/BoostSettings.swift`, `Tests/RainbrookCoreTests/BoostSettingsTests.swift`
- `Rainbrook/Core/StreamSettingsDraft.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift`
- `Rainbrook.xcodeproj/project.pbxproj`: the entries of `Core/RemoteValueDisplay.swift`

## Files to change

- `Rainbrook/Core/RemoteValueDisplay.swift`, `Tests/RainbrookCoreTests/RemoteValueDisplayTests.swift`
- `Rainbrook/Core/SocketIOSongKeys.swift` (new), `Tests/RainbrookCoreTests/SocketIOSongKeysTests.swift` (new)
- `Rainbrook/Core/BoostSettings.swift`, `Tests/RainbrookCoreTests/BoostSettingsTests.swift`
- `Rainbrook/Core/StreamSettingsDraft.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift`
- `Rainbrook.xcodeproj/project.pbxproj`: one file reference and one build file for `Core/SocketIOSongKeys.swift`.
  Copy the shape of the `Core/RemoteValueDisplay.swift` entries. Use new unique IDs.

## Do not touch

- `Rainbrook/TrackInfoModel.swift`, `Rainbrook/BoostModel.swift`, each SwiftUI view, `BoostTrigger.swift` and all
  documents.
- Each existing call site of `StreamSettingsDraft` in the app target. If the new initializer parameters break a call
  site, give them default values. Report each call site that the main session must change.

## The API

Use these names. The main session writes the wiring against them.

```swift
/// ADR 0038 rule 9: the block type of a Socket.IO payload.
public enum LiveBlockType: Equatable, Sendable {
    case music, chapter, podcast, other
}

/// ADR 0038 rule 9: the block types that get an auto-boost.
public struct LiveBlockSelection: Equatable, Sendable {
    public var music: Bool     // default true
    public var chapter: Bool   // default false
    public var podcast: Bool   // default false
    public var other: Bool     // default false
    public static let defaults: LiveBlockSelection
    public init(music: Bool, chapter: Bool, podcast: Bool, other: Bool)
    public func includes(_ type: LiveBlockType) -> Bool
}

extension RemoteValueDisplay {
    /// The `type` field of the payload. A missing or unknown type gives `.other`.
    /// A payload that is not a JSON object gives nil.
    public static func blockType(fromPayload data: Data) -> LiveBlockType?

    /// ADR 0038 rule 4. A state with a value identity and a selected type gives
    /// "eventGuid blockGuid" (one space). Each other state gives "".
    public static func songKey(track: TrackDisplay, type: LiveBlockType, selection: LiveBlockSelection) -> String
}

/// ADR 0038 rule 7: tells the app what to give the trigger for each Socket.IO state.
public struct SocketIOSongKeys: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case none                 // the same key as the last key
        case give(String)         // give the key to the trigger
        case restart(String)      // end the trigger session, then give the key
    }
    public init()
    /// Each status update of the Socket.IO client. A status other than `.live` after a `.live` marks a gap.
    public mutating func status(_ status: EventStreamStatus)
    /// Each new key. The first key after a gap gives `.restart` when it differs from the last key,
    /// and `.none` when it is the same. A key with no gap before it gives `.give`, or `.none` when it is the same.
    public mutating func key(_ key: String) -> Action
    /// Stop or a change of event: forget the last key and the gap.
    public mutating func reset()
}
```

The type names in the API are a proposal. If an existing type already has one of these names, or if the status
type has a different name, stop and report. Do not choose a different design.

## The settings

- `BoostSettings` gets the property `liveBlocks: LiveBlockSelection`. It uses four `UserDefaults` keys:
  `rainbrook.autoBoost.liveBlocks.music`, `.chapter`, `.podcast` and `.other`. A missing key gives the default of
  `LiveBlockSelection.defaults`. Read each key with `defaults.object(forKey:) as? Bool`, as `isEnabled` does.
- `StreamSettingsDraft` gets `liveBlocks: LiveBlockSelection` and its saved value. A change of one switch alone
  makes the draft able to save, as `boostEnabled` does.

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR 0038 rule number.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.
- Do not add a package dependency.

## Acceptance criteria

### Mechanical

1. `RemoteValueDisplayTests`: `blockType(fromPayload:)` gives `.music`, `.chapter` and `.podcast` for the three
   capture payloads. It gives `.other` for the type `"ad"` and for a payload with no type. It gives nil for `[]`.
2. `RemoteValueDisplayTests`: `songKey` follows ADR 0038 rule 4 for a `music`, a `chapter` and a `podcast` state, and
   for a state with no value identity. The tests set each switch of `LiveBlockSelection` on and off.
3. `SocketIOSongKeysTests`:
   - The keys A, A, B give `.give("A")`, `.none`, `.give("B")`.
   - The status sequence `.live`, `.waiting`, `.connecting`, `.live`, then the key B after the key A, gives
     `.restart("B")`.
   - The same sequence with the key A again gives `.none`.
   - A gap before the first key gives `.give` for that key.
   - `reset()` makes the next key a `.give`.
4. `SocketIOSongKeysTests` with `BoostTrigger`: give the keys A, B and "" at the times 0, 10 and 80. They complete
   one candidate for B with 70 played seconds. A `.restart("C")` after B, done as `endSession()` and then `receiveIcyText("C")`, gives
   no completed candidate.
5. `BoostSettingsTests`: the defaults are on, off, off and off. Stored values are read back.
6. `StreamSettingsDraftTests`: a change of one `liveBlocks` switch alone makes the draft able to save.
7. `swift test --build-system native` passes.
8. `xtool dev build` passes. In this sandbox, run it with `APPIMAGE_EXTRACT_AND_RUN=1`. If `xtool` is not on the
   PATH, report this criterion as open. Do not report it as met.

### Visual

None in this task. The main session owns the visual criteria of ADR 0038.

## Report

List each changed file, the test result lines and each criterion as met or open. List each call site of
`StreamSettingsDraft` and `BoostSettings` that the main session must change.
