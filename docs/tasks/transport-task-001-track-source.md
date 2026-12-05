# Transport task 001: The track source in `TransportModel`, with Previous and Next

- Decision: [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The sources, §Previous and Next of a track
  (revised 2026-12-03), §The lock screen and §Invariants. [ADR 0034](../adr/0034-the-playback-queue.md) §The end of
  the queue item 1.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 2.
- Depends on: [queue task 001](queue-task-001-playback-queue.md), committed.
- Browser task 003 can run at the same time. The two tasks change different files.
- This task adds no new file in `Rainbrook/`.

## Goal

`TransportModel` gets the source "a track of an album or a playlist". For each source, the model exposes four
values: the main control, the Previous and Next action, the seek range and the lock screen commands. Two functions
apply **Previous** and **Next** of a track to a `PlaybackQueue`.

The episode sources are not in this phase (plan §Non-goals). No app file changes. App task 002 connects the track
source to `RadioPlayer`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Transport model | extend | Rainbrook/Core/TransportModel.swift | Add the case `track`, and the two values for each source. |
| Queue moves | reuse | Rainbrook/Core/PlaybackQueue.swift | `advance` and `previousFromHistory` hold the moves of the queue. Do not change this file. |
| Transport tests | extend | Tests/RainbrookCoreTests/TransportModelTests.swift | Keep the two station tests with no change. |

## Files to read

- `docs/adr/0035-transport-seek-and-the-hls-window.md` §The sources, §Previous and Next of a track, §The seek of an
  on-demand item, §The lock screen and §Invariants
- `docs/adr/0034-the-playback-queue.md` §The parts of the queue and §The end of the queue
- `Rainbrook/Core/TransportModel.swift`, `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/PlaybackState.swift`,
  `Rainbrook/Core/PlayerScreenModel.swift` (it calls `mainControl` and `hasWindow`)
- `Tests/RainbrookCoreTests/TransportModelTests.swift`, `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`

## Files to change

- `Rainbrook/Core/TransportModel.swift`
- `Tests/RainbrookCoreTests/TransportModelTests.swift`

## Do not touch

- All documents, `project.pbxproj`, `PlaybackQueue.swift`, `RadioPlayer.swift`, `PlayerScreenModel.swift` and each
  other test file.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
extension TransportModel {
    // Source gets the case `track`: a track of an album or a playlist.

    /// ADR 0035 §The sources: the column "Previous and Next".
    public enum PreviousNext: Equatable, Sendable {
        /// The tracks of the queue.
        case queueTracks
        /// Back 15 s only.
        case backOnly
        case none
    }
    /// ADR 0035 §The sources: the column "Seek".
    public enum SeekRange: Equatable, Sendable {
        /// The full item.
        case item
        /// The server window of ADR 0035 §The HLS window.
        case serverWindow
        case none
    }
    public var previousNext: PreviousNext { get }
    public var seekRange: SeekRange { get }

    /// The result of Previous of a track.
    public enum PreviousResult: Equatable, Sendable {
        /// Go to the start of the current track. The queue does not change.
        case restart
        /// Play this item from the history.
        case play(QueueItem)
    }
    /// The result of Next of a track.
    public enum NextResult: Equatable, Sendable {
        case play(QueueItem)
        /// ADR 0034 §The end of the queue item 1: the last item stays, stopped at its end.
        case endOfQueue
    }

    /// ADR 0035 §Previous and Next of a track item 1. The threshold of the restart.
    public static let restartThresholdSeconds: Double = 3
    /// ADR 0035 §Previous and Next of a track items 1, 2 and 4.
    public static func previous(in queue: inout PlaybackQueue, positionSeconds: Double) -> PreviousResult
    /// ADR 0035 §Previous and Next of a track items 3 and 4.
    public static func next(in queue: inout PlaybackQueue) -> NextResult
}
```

## Constraints

- The values of each source (ADR 0035 §The sources and §The lock screen):

  | Source | Main control | `previousNext` | `seekRange` | Lock screen commands |
  | --- | --- | --- | --- | --- |
  | `icecastStation` | as now | `none` | `none` | as now |
  | `hlsStation` | as now | `backOnly` | `serverWindow` | as now |
  | `track` | the HLS rule: `pause` while connecting or playing, else `play` | `queueTracks` | `item` | play, pause, toggle play pause, next track, previous track, change playback position |

- `hasWindow` stays true only for `hlsStation`.
- `previous`: when `positionSeconds` is more than 3, the result is `restart` and the queue does not change. At 3 or
  less, it calls `previousFromHistory`. An empty history gives `restart`.
- `next`: it calls `advance`. Nil gives `endOfQueue`.
- Do not change the behavior of the two station sources. The existing station tests stay with no change.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0035 or ADR 0034 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `TransportModelTests`: a test for each of the three sources reads the four values: `mainControl` for each
   `PlaybackState`, `previousNext`, `seekRange` and `lockCommands`.
2. `TransportModelTests`: the 3 s rule. At 3.1 s, `previous` gives `restart` and the history does not change. At 3 s
   and at 0 s, it plays the newest history item and removes it from the history.
3. `TransportModelTests`: with an empty history, `previous` at 1 s gives `restart`.
4. `TransportModelTests`: an item from **Up Next** keeps the context position. Start a context of three items at 0.
   Add one item to **Up Next**. Call `next` two times. Then call `previous` at 1 s. The current item is the **Up Next**
   item, and the next `next` plays the context item at index 1.
5. `TransportModelTests`: `next` at the last context item with an empty **Up Next** gives `endOfQueue`, and the last
   item stays current.
6. The two existing station tests pass with no change.
7. Each new test names ADR 0035 and the item in a comment.
8. `swift test --build-system native` passes.
9. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task. The lock screen commands of `RadioPlayer` stay a manual check of app task 002.

## Escalation

Stop and report, with no further change, in these conditions:

- The new case breaks a `switch` outside `TransportModel.swift`.
- Criterion 4 fails with the existing `PlaybackQueue`. Do not change `PlaybackQueue.swift`.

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
