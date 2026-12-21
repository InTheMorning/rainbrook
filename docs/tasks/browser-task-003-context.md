# Browser task 003: The context model of an album and a playlist in Core

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The sources of a context items 1 to 3, and §The pages
  item 2. [ADR 0034](../adr/0034-the-playback-queue.md) §The parts of the queue gives the item of the queue.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 2.
- Depends on: [browser task 001](browser-task-001-api-client.md) and [browser task 002](browser-task-002-follows.md).
  Task 002 makes `FakeMusicIndexHTTP` available to other test files.
- Transport task 001 can run at the same time. The two tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets the model of an album page and a playlist page:

- one row for each track of the album, or each entry of the playlist, in feed order
- for each row, the queue item when the track is resolved and has an `enclosure_url`, or a row that cannot play
- the context: the queue items that can play, in feed order
- the index in the context of a row that the listener taps
- **Play** only when one or more rows can play

No screen changes in this task. App task 003 adds the pages.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API client and routes | reuse | Rainbrook/Core/MusicIndexAPI.swift | Use `MusicIndexClient.object` with `.feed` and `.track`. Do not change this file. |
| Queue item | reuse | Rainbrook/Core/PlaybackQueue.swift | Each row that can play gives a `QueueItem`. `PlaybackQueue.startContext` takes the context and the index. Do not change this file. |
| Test fake of the HTTP read | reuse | Tests/RainbrookCoreTests/MusicIndexAPITests.swift | Use `FakeMusicIndexHTTP`. Do not change this file. |
| Context page model | new | Rainbrook/Core/BrowserContext.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. `PlaybackQueue` holds a context but does not make one from a feed. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` §The data source, §The pages and §The sources of a context
- `docs/adr/0034-the-playback-queue.md` §The parts of the queue and §Start, add and remove
- `~/build/stophammer/docs/API.md`: `GET /v1/feeds/{guid}` (line 916) and `GET /v1/feeds/{guid}/tracks/{track_guid}`
  (line 2169)
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/PlaybackQueue.swift`
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`, `Tests/RainbrookCoreTests/Vectors/musicindex/feed.json` and
  `track.json`

## Files to change

- `Rainbrook/Core/BrowserContext.swift` (new)
- `Tests/RainbrookCoreTests/BrowserContextTests.swift` (new)

## Do not touch

- All documents, `project.pbxproj`, each app file in `Rainbrook/` outside `Rainbrook/Core/`, `MusicIndexAPI.swift`,
  `PlaybackQueue.swift`, `TransportModel.swift`, `Follows.swift` and each existing test file.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The sources of a context.
public struct BrowserContext: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case album, playlist }

    /// One track of the album, or one entry of the playlist, in feed order.
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: Int
        public let title: String
        public let durationSeconds: Double?
        /// The item of the queue. Nil when the track is not resolved or has no `enclosure_url` (item 3).
        public let item: QueueItem?
        /// The index of `item` in `items`, or nil.
        public let contextIndex: Int?
    }

    public let kind: Kind
    public let rows: [Row]
    /// The context of ADR 0034: the item of each row that can play, in feed order.
    public var items: [QueueItem]
    /// ADR 0037 §The sources of a context item 3, and §The pages item 2.
    public var canPlay: Bool

    /// Makes the rows from a feed answer and the track answers, with no read. `tracks` has a key
    /// "FEED_GUID/TRACK_GUID" for each track that a read gave.
    public init(kind: Kind, feed: FeedResponse, tracks: [String: TrackResponse])

    /// Reads the feed, then each track in sequence, then makes the rows.
    public static func load(
        kind: Kind, feedGuid: String, client: MusicIndexClient, now: Double
    ) async throws -> BrowserContext
}
```

## Constraints

- An album (item 1): one row for each entry of `feed.tracks`, with the `feed_guid` of the feed and the `track_guid`
  of the row.
- A playlist (item 2): one row for each entry of `feed.remoteItems`, with its `remote_feed_guid` and
  `remote_track_guid`. An entry with no `remote_track_guid` or no `remote_feed_guid` is not resolved, and the load
  makes no read for it.
- A track read that fails makes that row a row that cannot play. Other rows continue. A failure of the feed read
  throws.
- A row can play only when the track answer has an `enclosure_url` that gives a `URL` with the scheme `http` or
  `https`.
- The `QueueItem` of a row gets these values from the track answer:
  - `feedGuid`, `trackGuid` and `title` from the same fields
  - `artist` from `releaseArtist`
  - `imageURL` from the first non-nil value of `trackImageURL`, `imageURL` and `feedImageURL`
  - `audioURL` from `enclosureURL`, and `durationSeconds` from `durationSecs`
- The title of a row: the title of the track answer when it exists, else the title of the feed entry, else an empty
  text. The screen shows the start time or a gray row for an empty title. That is app task 003.
- The duration of a row: the `durationSecs` of the track answer, else of the feed entry.
- The `id` of a row is its index in feed order.
- The load reads in sequence, not in parallel. The 429 stop of `MusicIndexClient` applies to each read
  (ADR 0037 §The data source item 4).
- The model has no clock of its own. The caller gives `now`.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BrowserContextTests`: an album of three tracks, where the second track answer has a null `enclosure_url`, gives
   three rows in feed order. The second row has no item. `items` has two items, and the third row has the
   `contextIndex` 1.
2. `BrowserContextTests`: a playlist with an entry with no `remote_track_guid` gives a row with no item. The load
   sends no read for that entry. Use `FakeMusicIndexHTTP` and count its requests.
3. `BrowserContextTests`: a playlist where no track can play gives `canPlay` false and an empty `items`.
4. `BrowserContextTests`: a track read with the status 500 gives a row with no item, and the next rows still load.
5. `BrowserContextTests`: the `QueueItem` of a row from `track.json` has the fields of the constraint above.
6. `BrowserContextTests`: `PlaybackQueue.startContext(context.items, at: row.contextIndex!)` makes the tapped track
   the current item.
7. Each test names ADR 0037 §The sources of a context and the item in a comment.
8. `swift test --build-system native` passes.
9. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- `FakeMusicIndexHTTP` is still `private`. Browser task 002 is then not in the working tree.
- A test needs a change of `MusicIndexAPI.swift` or `PlaybackQueue.swift`.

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
