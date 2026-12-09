# Auto-boost scope task 001: The scope switches and the daily song record in Core

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Where auto-boost applies and §The limits.
  [ADR 0038](../adr/0038-socket-io-timing-and-auto-boost.md) rules 8, 10 and 11. ADR 0005 for Swift 6 and the gate.
- Plan: [auto-boost scope plan](../plans/auto-boost-scope-plan.md).
- Depends on: nothing.
- Task 002 does the wiring in the app target after this task. Do not change the app target files.

## Goal

`Rainbrook/Core/` gets the parts of ADR 0036 §Where auto-boost applies that apply to a station, and the daily song
record of ADR 0036 §The limits:

- three new settings with their defaults: **Stations and live items**, **Once per song each day** and
  **Episodes without songs**
- the trigger keeps the value of **Stations and live items** at the start of each candidate (ADR 0038 rule 11)
- two new skip reasons in `BoostPlan`: the candidate is out of scope, and the song was paid today
- the daily song record, with a file store

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Settings store | extend | Rainbrook/Core/BoostSettings.swift | Add three boolean keys with defaults, as for `liveBlocks`. |
| Settings draft | extend | Rainbrook/Core/StreamSettingsDraft.swift | Add three booleans, as for `boostEnabled`. |
| Boost trigger | extend | Rainbrook/Core/BoostTrigger.swift | The candidate keeps the scope value of its start. |
| Boost decision | extend | Rainbrook/Core/BoostPlan.swift | Add two skip reasons and their checks. |
| Skip texts | extend | Rainbrook/Core/BoostStatusText.swift | Give the text of each new skip reason. |
| File store pattern | reuse | Rainbrook/Core/BoostHistory.swift | Copy the shape of `BoostHistoryFileStore` (an actor, a JSON file, an atomic write) for the new store. Do not change `BoostHistory.swift`. |
| Day key | reuse | Rainbrook/Core/SpendingLimit.swift | Use `SpendingLimit.dayKey(for:)` for the local day. |
| Song identity | reuse | Rainbrook/Core/LiveValue.swift | `LiveValuePayload.feedGuid` and `itemGuid` give the song identity. |
| Daily song record | new | Rainbrook/Core/DailySongRecord.swift | Searched rainbrook and ~/build/musicindex-lib on 2026-12-03. `paidBlocks` in `BoostModel` keys by block for one session only. `SpendingLimit` keeps sats for each day, with no song. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §Where auto-boost applies, §The limits and §The minimum play time
- `docs/adr/0038-socket-io-timing-and-auto-boost.md` rules 8 to 11
- `Rainbrook/Core/BoostSettings.swift`, `Tests/RainbrookCoreTests/BoostSettingsTests.swift`
- `Rainbrook/Core/StreamSettingsDraft.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift`
- `Rainbrook/Core/BoostTrigger.swift`, `Tests/RainbrookCoreTests/BoostTriggerTests.swift`
- `Rainbrook/Core/BoostPlan.swift`, `Tests/RainbrookCoreTests/BoostPlanTests.swift`
- `Rainbrook/Core/BoostStatusText.swift`, `Tests/RainbrookCoreTests/BoostStatusTextTests.swift`
- `Rainbrook/Core/BoostHistory.swift` (`BoostHistoryFileStore`), `Rainbrook/Core/SpendingLimit.swift`,
  `Rainbrook/Core/LiveValue.swift`
- `Rainbrook/BoostModel.swift` (read only: the callers of `BoostTrigger` and `BoostPlan.decide`)
- `Rainbrook.xcodeproj/project.pbxproj`: the entries of `Core/SocketIOSongKeys.swift`

## Files to change

- `Rainbrook/Core/BoostSettings.swift`, `Tests/RainbrookCoreTests/BoostSettingsTests.swift`
- `Rainbrook/Core/StreamSettingsDraft.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift`
- `Rainbrook/Core/BoostTrigger.swift`, `Tests/RainbrookCoreTests/BoostTriggerTests.swift`
- `Rainbrook/Core/BoostPlan.swift`, `Tests/RainbrookCoreTests/BoostPlanTests.swift`
- `Rainbrook/Core/BoostStatusText.swift`, `Tests/RainbrookCoreTests/BoostStatusTextTests.swift`
- `Rainbrook/Core/DailySongRecord.swift` (new), `Tests/RainbrookCoreTests/DailySongRecordTests.swift` (new)
- `Rainbrook.xcodeproj/project.pbxproj`: one file reference and one build file for `Core/DailySongRecord.swift`.
  Copy the shape of the `Core/SocketIOSongKeys.swift` entries. Use new unique IDs.

## Do not touch

- Each file in `Rainbrook/` outside `Rainbrook/Core/`, and all documents.
- `Rainbrook/Core/BoostHistory.swift`, `Rainbrook/Core/SocketIOSongKeys.swift` and `Rainbrook/Core/RemoteValueDisplay.swift`.
- Each existing call site in the app target. Give each new parameter a default value that keeps the current
  behavior. Then the app target compiles with no change. Report each call site that task 002 must change.

## The API

Use these names. Task 002 writes the wiring against them.

```swift
// BoostSettings: three new properties.
public var stationsAndLiveItems: Bool   // key "rainbrook.autoBoost.stationsAndLiveItems", default true
public var oncePerSongEachDay: Bool     // key "rainbrook.autoBoost.oncePerSongEachDay", default true
public var episodesWithoutSongs: Bool   // key "rainbrook.autoBoost.episodesWithoutSongs", default false

// StreamSettingsDraft: the same three names, each with its saved value.
// A change of one of them alone makes the draft able to save.

// BoostTrigger
public struct BoostTrigger {
    /// ADR 0036 §Where auto-boost applies, ADR 0038 rules 8 and 11: the value of **Stations and live items**.
    /// The caller sets it before each input. A candidate keeps the value that this property had at its start.
    public var stationsAndLiveItems: Bool   // default true
    public struct Completed {
        // existing fields, and:
        /// The value of `stationsAndLiveItems` when the candidate started.
        public let inScope: Bool
    }
}

// BoostSkipReason: two new cases.
case outOfScope        // ADR 0036 §Where auto-boost applies: the switch did not permit the candidate.
case songPaidToday     // ADR 0036 §The limits: the daily song record has the song identity.

// BoostPlan.decide: two new parameters, with defaults.
//   inScope: Bool = true
//   paidSongs: DailySongRecord? = nil   // nil when **Once per song each day** is off
// The new sequence: disabled, outOfScope, noTrack, noPayload, alreadyPaid, songPaidToday, tooShort,
// overDailyLimit, nothingToPay.

/// ADR 0036 §The limits: the daily song record.
public struct DailySongRecord: Codable, Equatable, Sendable {
    /// The song identity: "feedGuid itemGuid" (one space). Nil when the payload has no `itemGuid` or no `feedGuid`.
    public static func songIdentity(of payload: LiveValuePayload) -> String?
    public init()
    /// The local day of the record, from `SpendingLimit.dayKey(for:)`, or nil when the record is empty.
    public private(set) var day: String?
    /// True when the record of `day` has the identity. A record of a different day gives false.
    public func contains(_ identity: String, on day: String) -> Bool
    /// Adds the identity for `day`. A different day removes the identities of the earlier day first.
    public mutating func insert(_ identity: String, on day: String)
}

/// Stores the daily song record in a file, as `BoostHistoryFileStore` stores the history.
public actor DailySongRecordFileStore {
    public init(fileURL: URL)
    /// A missing file or a bad file gives an empty record.
    public func load() async -> DailySongRecord
    /// Writes the record as one atomic write. A write error does not throw.
    public func save(_ record: DailySongRecord) async
}
```

The names are a proposal. If an existing type already has one of these names, stop and report. Do not choose a
different design.

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- A payload with no song identity skips only the daily song check. The block check of `alreadyPaid` still applies
  (ADR 0036 §Where auto-boost applies group 1).
- `BoostPlan.decide` does not add to a record. The caller adds the key in one step before the first part
  (ADR 0036 §The limits). Task 002 does that in `BoostModel`.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and its section or rule number.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.
- Do not add a package dependency.

## Acceptance criteria

### Mechanical

1. `BoostSettingsTests`: the three new defaults are true, true and false. Stored values are read back.
2. `StreamSettingsDraftTests`: a change of each new switch alone makes the draft able to save.
3. `BoostTriggerTests`: with `stationsAndLiveItems` true at the start of a candidate and false at its end, the
   completed candidate has `inScope` true. The opposite sequence gives `inScope` false.
4. `BoostTriggerTests`: an ADR 0024 chapter candidate that starts while the switch is false completes with
   `inScope` false.
5. `BoostPlanTests`: `inScope` false gives `.skip(.outOfScope)`. `enabled` false still gives `.skip(.disabled)`
   first.
6. `BoostPlanTests`: a record with the song identity of the payload for today gives `.skip(.songPaidToday)`. The
   same record with an earlier day does not stop the boost. A nil record does not stop the boost. A payload with no
   `itemGuid` is not stopped by the record.
7. `DailySongRecordTests`: `insert` on a new day removes the identities of the earlier day. `songIdentity` gives nil
   for a payload with no `itemGuid`.
8. `DailySongRecordTests`: the file store saves a record, and a new store with the same URL loads the same record.
   A missing file and a bad file give an empty record. Use a folder in `FileManager.default.temporaryDirectory`.
9. `BoostStatusTextTests`: each new skip reason has a defined result. Give `.songPaidToday` the text
   "No boost. This song got an auto-boost today." Give `.outOfScope` no text (nil).
10. `swift test --build-system native` passes.
11. `xtool dev build` passes. In this sandbox, run it with `APPIMAGE_EXTRACT_AND_RUN=1`. If `xtool` is not on the
    PATH, report this criterion as open. Do not report it as met.

### Visual

None in this task. Task 002 owns the visual criteria.

## Escalation

Stop and report, with no further change, in these conditions:

- A new name of the API is already in use.
- A test of the present behavior must change for this task to pass.
- The app target does not compile without a change outside `Rainbrook/Core/`.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints"

Do not touch:
- the items of "Do not touch"

Acceptance criteria:
- the items of "Acceptance criteria", section "Mechanical"

Test commands:
- `swift test --build-system native`
- `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
