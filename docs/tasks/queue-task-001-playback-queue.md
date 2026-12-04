# Queue task 001: `PlaybackQueue` and its file in Core

- Decision: [ADR 0034](../adr/0034-the-playback-queue.md). ADR 0035 §Previous and Next of a track for the history.
  ADR 0005 for Swift 6 and the gate.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 1.
- Depends on: nothing. Browser task 001 can run at the same time. The two tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets the queue of ADR 0034 as a value type, with its file store:

- the context, its position, **Up Next** and the history of a maximum of 50 items
- the origin of the current item: the context or **Up Next**
- start a context, **Play Next**, **Add to Queue**, move and remove an item of **Up Next**, **Clear**
- advance at the end of an item, and the end of the queue
- the item and the position to continue after a station or a live item
- the file store in the Application Support folder

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| File store pattern | reuse | Rainbrook/Core/BoostHistory.swift | Copy the shape of `BoostHistoryFileStore` (an actor, a JSON file, an atomic write, an empty value for a bad file). Do not change `BoostHistory.swift`. |
| Bounded list | reuse | Rainbrook/Core/BoostHistory.swift | The history keeps 200 entries, newest first. Use the same trim rule with 50. |
| Station selection | reuse | Rainbrook/Core/StationStore.swift | Read only. The queue does not hold a station (ADR 0034 §A station and a live item). |
| Playback queue | new | Rainbrook/Core/PlaybackQueue.swift | Searched rainbrook and ~/build/musicindex-lib on 2026-12-03. The app plays one URL with no list (`RadioPlayer.swift`). musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0034-the-playback-queue.md` (all), and `docs/adr/0035-transport-seek-and-the-hls-window.md`
  §Previous and Next of a track
- `Rainbrook/Core/BoostHistory.swift` (`BoostHistory.add`, `BoostHistoryFileStore`)
- `Tests/RainbrookCoreTests/BoostHistoryTests.swift` (the test style)

## Files to change

- `Rainbrook/Core/PlaybackQueue.swift` (new)
- `Tests/RainbrookCoreTests/PlaybackQueueTests.swift` (new)

## Do not touch

- Each file outside the files above. `TransportModel.swift` is the subject of transport task 001.
- `Rainbrook.xcodeproj/project.pbxproj` and all documents.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0034 §The parts of the queue: an on-demand item.
public struct QueueItem: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID                  // one entry in the queue. The same track two times has two ids.
    public let feedGuid: String
    public let trackGuid: String
    public let title: String
    public let artist: String?
    public let imageURL: URL?
    public let audioURL: URL
    public let durationSeconds: Double?
}

public enum QueueOrigin: String, Codable, Equatable, Sendable { case context, upNext }

public struct PlaybackQueue: Codable, Equatable, Sendable {
    public static let historyLimit = 50
    public private(set) var context: [QueueItem]
    public private(set) var contextPosition: Int?       // index of the context item, or nil
    public private(set) var upNext: [QueueItem]
    public private(set) var history: [QueueItem]        // newest first
    public private(set) var current: QueueItem?
    public private(set) var currentOrigin: QueueOrigin?
    /// The position in seconds where the current item stopped. ADR 0034 §A station and a live item item 3.
    public var resumeSeconds: Double

    public init()
    /// §Start, add and remove item 1. The current item goes into the history. Up Next stays.
    public mutating func startContext(_ items: [QueueItem], at index: Int)
    public mutating func playNext(_ item: QueueItem)
    public mutating func addToQueue(_ item: QueueItem)
    public mutating func moveUpNext(from source: IndexSet, to destination: Int)
    public mutating func removeUpNext(at offsets: IndexSet)
    public mutating func clearUpNext()
    /// The current item ended, or the listener tapped Next. The current item goes into the history.
    /// Gives the new current item, or nil at the end of the queue (§The end of the queue).
    public mutating func advance() -> QueueItem?
    /// ADR 0035 §Previous and Next of a track items 1 and 2, for a position of 3 s or less: plays the newest
    /// history item again and removes it from the history. Gives nil with an empty history.
    public mutating func previousFromHistory() -> QueueItem?
}

public actor PlaybackQueueFileStore {
    public init(fileURL: URL)
    public func load() async -> PlaybackQueue        // a missing file or a bad file gives an empty queue
    public func save(_ queue: PlaybackQueue) async   // one atomic write. A write error does not throw.
}
```

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- A station and a live item are not a `QueueItem`. The queue has no method that takes a station.
- The 3 s rule of **Previous** is in transport task 001, not in this task. `previousFromHistory` does not read a
  position.
- When `previousFromHistory` gives an item that came from the context, the context position moves to it. When it
  came from **Up Next**, its origin is **Up Next**, and the context position does not change. So the history keeps
  the origin and the context index of each item. Keep these values in a private stored type, not in `QueueItem`.
- **Then play the station** is not in the queue. The caller reads the setting when `advance()` gives nil.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0034 or ADR 0035 and the section.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

`PlaybackQueueTests` has one test for each item:

1. **Up Next** plays before the next item of the context.
2. A new context keeps **Up Next**.
3. An item from **Up Next** does not change the context position.
4. `advance()` at the last context item with an empty **Up Next** gives nil, and the queue keeps the last item as
   current.
5. The history keeps a maximum of 50 items, newest first.
6. `playNext` puts the item at the start of **Up Next**. `addToQueue` puts it at the end.
7. `moveUpNext`, `removeUpNext` and `clearUpNext` change only **Up Next**. The context and its position stay.
8. `previousFromHistory` gives the newest history item and removes it. A context item moves the context position.
   An **Up Next** item keeps the context position and has the origin **Up Next**.
9. The file store saves a queue with a context, a position, **Up Next**, a history and `resumeSeconds`. A new store
   with the same URL loads the same queue. A missing file and a bad file give an empty queue.
10. `swift test --build-system native` passes.
11. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes. If `xtool` is not on the PATH, report this criterion as open.

The ADR 0034 invariant "A station or a live item does not enter the queue" has no test in this task. The type has
no method for it. App task 005 tests that a station start leaves the queue as it was.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- A rule of ADR 0034 conflicts with a rule of ADR 0035 §Previous and Next of a track.
- An item of the API cannot keep the origin of a history item without a public field.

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
