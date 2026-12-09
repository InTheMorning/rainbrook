# Boost task 001: `PlayedAudio` for a track in Core

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Auto-boost of an on-demand item items 1, 3 and 5 to 9.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 2.
- Depends on: nothing. Browser task 002 can run at the same time. The two tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets `PlayedAudio`. It counts the audio that played in one play of one on-demand item. At the
boost moment, it tells if the play reaches the threshold of an auto-boost. A play gets a maximum of one auto-boost.

This task covers a track. The songs of an episode and their payable range (item 2 and item 4) are not in this phase
(plan §Non-goals). No app file changes. App task 007 connects `PlayedAudio` to the player.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Time from the caller | reuse | Rainbrook/Core/BoostTrigger.swift | Take each position as a parameter, as `BoostTrigger` takes the time. No clock in the type. |
| Minimum play time | reuse | Rainbrook/Core/BoostSettings.swift | The caller gives `minimumPlaySeconds` as an `Int`, as `BoostPlan.decide` takes it. |
| Played audio count | new | Rainbrook/Core/PlayedAudio.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. `BoostTrigger` measures the time between two ICY texts of a station. It has no position, no seek and no pause. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §The minimum play time, §Auto-boost of an on-demand item and §Invariants
- `docs/adr/0034-the-playback-queue.md` §A station and a live item
- `docs/adr/0035-transport-seek-and-the-hls-window.md` §Previous and Next of a track
- `Rainbrook/Core/BoostTrigger.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/BoostSettings.swift`
- `Tests/RainbrookCoreTests/BoostTriggerTests.swift` (the test style)

## Files to change

- `Rainbrook/Core/PlayedAudio.swift` (new)
- `Tests/RainbrookCoreTests/PlayedAudioTests.swift` (new)

## Do not touch

- All documents, `project.pbxproj`, each other file in `Rainbrook/` and each other test file.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0036 §Auto-boost of an on-demand item: the audio that played in one play of one item.
public struct PlayedAudio: Equatable, Sendable {
    /// The largest step between two positions that counts as play. A larger forward step is a seek that the caller
    /// did not report, and it adds no time.
    public static let maximumStepSeconds: Double = 5

    public let itemID: UUID
    public let durationSeconds: Double?
    /// The seconds of audio that played in this play.
    public private(set) var playedSeconds: Double
    /// True after `takeBoostMoment` gave true one time.
    public private(set) var boosted: Bool

    /// Starts a play with a count of zero (item 7).
    public init(itemID: UUID, durationSeconds: Double?)

    /// The player plays from `position`. Call this at the start, after a pause and after a station (item 8).
    public mutating func resume(at position: Double)
    /// The player plays and is now at `position`. Adds the step from the last position (item 1).
    public mutating func played(to position: Double)
    /// A pause or a station start. Adds no time. The count stays (item 8).
    public mutating func pause()
    /// A seek, or a restart of the same item with Previous (item 3). Adds no time. The count stays.
    public mutating func seek(to position: Double)
    /// The item played to its end. Adds the step to `durationSeconds` (item 6).
    public mutating func ended()

    /// The smaller of `minimumPlaySeconds` and the duration (item 6).
    public func thresholdSeconds(minimumPlaySeconds: Int) -> Double
    /// At the boost moment: true when the count reaches the threshold and this play has no auto-boost. Sets
    /// `boosted` when it gives true (items 6 and 7).
    public mutating func takeBoostMoment(minimumPlaySeconds: Int) -> Bool
}
```

## Constraints

- `played(to:)` adds `position - last` only when the player plays, and when the step is more than 0 and not more than
  `maximumStepSeconds`. Each call then sets `last` to `position`. A negative step adds no time.
- After `pause()`, `played(to:)` adds nothing until `resume(at:)`.
- `ended()` adds `durationSeconds - last` with the same step limit, when the player plays. With no duration it adds
  nothing. Then the player does not play.
- A `minimumPlaySeconds` of 0 or less gives a threshold of 0, as `BoostPlan.decide` treats it.
- The type keeps no file. A stop of the app drops the count (item 9).
- `PlayedAudio` has no clock of its own. It reads only the positions that the caller gives.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0036 §Auto-boost of an on-demand item and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlayedAudioTests`: ticks each 0.5 s from 0 to 30 give 30 s.
2. `PlayedAudioTests`: a seek adds no time. Play 0 to 10, seek to 100, play 100 to 110 gives 20 s. A forward step of
   6 s with no seek adds no time.
3. `PlayedAudioTests`: a seek back and a second play of the same audio add time. Play 0 to 20, seek to 0, play 0 to
   20 gives 40 s.
4. `PlayedAudioTests`: a restart with Previous keeps the count. Play 0 to 50, `seek(to: 0)`, play 0 to 20 gives 70 s,
   and `takeBoostMoment(minimumPlaySeconds: 60)` gives true.
5. `PlayedAudioTests`: a pause adds no time. A station start keeps the count of the play that waits: play 0 to 30,
   `pause()`, ticks at 31 to 40 add nothing, `resume(at: 30)`, play 30 to 60 gives 60 s.
6. `PlayedAudioTests`: a track of 45 s that plays to its end reaches the threshold with the default of 60 s. Use ticks
   each 1 s that stop at 44.6, then `ended()`.
7. `PlayedAudioTests`: a play gets a maximum of one auto-boost. A second `takeBoostMoment` gives false.
8. `PlayedAudioTests`: a new play of the same item starts from zero. A new `PlayedAudio` with the same `itemID` has
   0 s and `boosted` false.
9. `PlayedAudioTests`: a count below the threshold gives false. A `minimumPlaySeconds` of 0 gives true after any play.
10. Each test names ADR 0036 §Auto-boost of an on-demand item and the item in a comment.
11. `swift test --build-system native` passes.
12. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- A rule of ADR 0036 §Auto-boost of an on-demand item cannot be met with the positions that the API takes.
- A test needs a change of `BoostTrigger` or `BoostPlan`.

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
