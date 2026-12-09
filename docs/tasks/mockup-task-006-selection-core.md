# Mockup task 006: The selection, the action messages and the list actions of the queue in Core

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 17 to 24 and 45
  to 49, and its change of [ADR 0034](../adr/0034-the-playback-queue.md) §Start, add and remove items 1 and 2.
  [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 59 to 64.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 5, first of two task packets. Mockup task
  007 gives the views. The main session commits the two tasks together.
- Depends on: [mockup task 005](mockup-task-005-library-views.md), committed as `3a8517f`.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- **Undo** of a Library change writes back the Library contents from before the change. Thus one record type serves
  each Library action, and a removed release with its single tracks comes back as it was.
- **Undo** of **Play Next** and **Add to Queue** removes the added items from **Up Next** by their queue IDs. An item
  that already left **Up Next** stays gone.
- A track of a playlist names its release by its feed GUID. `TrackResponse` has no release kind and no release date,
  so the app reads the feed of each release once before it adds the tracks (ADR 0044 item 45, step 3). A failed read
  adds nothing.

## Goal

Core gives these parts:

- The selection of a list.
- The text of each action message of ADR 0044 item 47, and the record that **Undo** uses.
- The rows of a list while a message shows.
- The list form of **Play Next** and **Add to Queue**.
- The Library track of a playlist track.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue | extend | Rainbrook/Core/PlaybackQueue.swift | Add the list form of Play Next and Add to Queue, and the remove by queue ID. |
| Library store | extend | Rainbrook/Core/LibraryStore.swift | Add the Library track of a queue item and a release. |
| Release context | extend | Rainbrook/Core/BrowserContext.swift | Make `Release` public to make from a `FeedResponse`, so the playlist tracks use the same fields. |
| List selection | new | Rainbrook/Core/ListSelection.swift | Searched Rainbrook/Core and ~/build/musicindex-lib on 2026-12-05. `LiveBlockSelection` and `LiveSourceSelection` select a value block and a live source, not rows. |
| Action message | new | Rainbrook/Core/ActionMessage.swift | Searched Rainbrook/Core on 2026-12-05. `StationDeletion` holds a station only. This type is the general form for ADR 0044 item 47. Do not change `StationList.swift` in this task. |
| Playlist track source | new | Rainbrook/Core/LibraryTrackSource.swift | Searched Rainbrook/Core on 2026-12-05. `BrowserContext.load` reads the feed of a page only. |

## Files to read

- ADR 0044 §Selection, §The More sheet and §The messages. ADR 0040 §The message of an action. ADR 0034 §Start, add
  and remove.
- `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/BrowserContext.swift`,
  `Rainbrook/Core/StationList.swift` (the pattern of a message row), `Rainbrook/Core/MusicIndexAPI.swift`
  (`MusicIndexClient.object`, `FeedResponse`, `TrackResponse`), `Rainbrook/Core/BrowserSearch.swift`
  (`ReleaseTypeWord`).
- `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`, `Tests/RainbrookCoreTests/BrowserContextTests.swift` and the
  fake client that they use.

## Files to change

- New: `Rainbrook/Core/ListSelection.swift`, `Rainbrook/Core/ActionMessage.swift`,
  `Rainbrook/Core/LibraryTrackSource.swift`, `Tests/RainbrookCoreTests/ListSelectionTests.swift`,
  `Tests/RainbrookCoreTests/ActionMessageTests.swift`, `Tests/RainbrookCoreTests/LibraryTrackSourceTests.swift`
- Changed: `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/LibraryStore.swift`,
  `Rainbrook/Core/BrowserContext.swift`, `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`,
  `Tests/RainbrookCoreTests/LibraryStoreTests.swift`

## Do not touch

- All documents, `project.pbxproj` and each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- The stored format of `queue.json` and of `library.json`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
extension PlaybackQueue {
    /// ADR 0044 changes ADR 0034 item 2: the items go to the start of Up Next in their list sequence.
    public mutating func playNext(_ items: [QueueItem])
    public mutating func addToQueue(_ items: [QueueItem])
    /// Undo of Play Next and Add to Queue. An ID that is not in Up Next changes nothing.
    public mutating func removeUpNext(ids: Set<UUID>)
}

extension BrowserContext.Release {
    public init(feed: FeedResponse)
}

extension LibraryTrack {
    /// A track of a release that the app can play.
    public init(item: QueueItem, release: BrowserContext.Release)
}

/// ADR 0044 items 17, 18 and 24.
public struct ListSelection: Equatable, Sendable {
    public private(set) var isActive: Bool
    public private(set) var selected: Set<String>
    public init()
    public mutating func start()
    /// Ends the selection and clears it. Item 24: each action calls it.
    public mutating func end()
    /// Item 17: an ID that is not in `selectable` changes nothing. A gray track is not selectable.
    public mutating func toggle(_ id: String, selectable: Set<String>)
    /// Item 18: the button gives "Select all", or "Clear" when each selectable row is selected.
    public func toggleAllTitle(selectable: Set<String>) -> String
    public mutating func toggleAll(selectable: Set<String>)
}

/// ADR 0044 item 48: the unit of a count.
public enum ActionUnit: Sendable { case track, release }

/// ADR 0044 items 47 and 48.
public enum ActionMessageText {
    /// One item gives the title in quotation marks. More items give "2 tracks" or "3 releases".
    public static func name(titles: [String], unit: ActionUnit) -> String
    /// Item 19: "1 track", "2 tracks", "1 release", "2 releases".
    public static func count(_ count: Int, unit: ActionUnit) -> String
    public static func addedToLibrary(_ name: String) -> String
    public static func removedFromLibrary(_ name: String) -> String
    public static func playNext(_ name: String, count: Int) -> String
    public static func addedToQueue(_ name: String, count: Int) -> String
}

/// ADR 0040 items 59 to 64: the message of one action and the data that Undo uses.
public struct ActionMessage: Equatable, Sendable {
    public enum Undo: Equatable, Sendable {
        case library(before: LibraryContents)
        case queue(ids: Set<UUID>)
    }
    /// The row that shows the message, or nil for the line below the page actions (item 63).
    public let anchorID: String?
    public let text: String
    public let undo: Undo
}

/// ADR 0040 items 60 and 61: a row of a list, or the row that shows the message.
public enum ActionRow<Row: Identifiable & Sendable>: Identifiable, Sendable where Row.ID == String {
    case row(Row)
    case message(ActionMessage, Row)
    public var id: String { get }
}

public enum ActionRows {
    /// `before` is the shown sequence before the change, `after` the sequence after it. A row of `after` stays. The
    /// anchor row of the message keeps its place and shows the message. Each other row of `before` that is not in
    /// `after` leaves. A row of `after` that is not in `before` comes at its place in `after`.
    public static func rows<Row: Identifiable & Sendable>(
        before: [Row], after: [Row], message: ActionMessage?
    ) -> [ActionRow<Row>] where Row.ID == String
}

/// ADR 0044 item 45, step 3: the Library tracks of playlist tracks.
public enum LibraryTrackSource {
    /// Reads the feed of each release once, in the sequence of the items. A failed read throws, and the result has
    /// no partial list.
    public static func tracks(for items: [QueueItem], client: MusicIndexClient, now: Double) async throws -> [LibraryTrack]
}
```

## Constraints

- `ActionMessageText` gives the texts of ADR 0044 item 47 word for word:
  - `Added NAME to the Library.`
  - `Removed NAME from the Library.`
  - `NAME plays next.` For more than one track: `N tracks play next.`
  - `Added NAME to Up Next.` For more than one track: `Added N tracks to Up Next.`
- `name(titles:unit:)` with one title gives the title in straight quotation marks, for example `"Night Drive"`.
- `LibraryTrack(item:release:)` takes the title, the artist, the audio URL, the artwork and the duration of the item.
  The artist is the item artist, else the release artist. The artwork is the item artwork, else the release artwork.
  It takes the release title, the type word and the release date from the release.
- `BrowserContext` makes its `release` with `Release(feed:)`, so the two paths give the same fields.
- `LibraryTrackSource.tracks` reads each distinct feed GUID of the items with `MusicIndexClient.object(.feed(guid:))`
  once, and gives the tracks in the sequence of the items.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlaybackQueueTests`: `playNext` of items A and B with Up Next C gives A, B, C. `addToQueue` of A and B gives C,
   A, B. `removeUpNext(ids:)` removes only the given IDs.
2. `ListSelectionTests`: `toggle` of an ID that is not selectable changes nothing. `toggleAllTitle` gives "Select
   all", and after `toggleAll` it gives "Clear". `end` clears the selection.
3. `ActionMessageTests`: each text of ADR 0044 item 47 that §Constraints lists, for one item and for three items.
   `count(1, unit: .track)` gives "1 track", and `count(2, unit: .release)` gives "2 releases".
4. `ActionMessageTests`: `ActionRows.rows` of rows A, B, C, D before and A, D after, with the message anchored at B,
   gives A, the message at B, then D. Without a message, it gives A and D.
5. `LibraryStoreTests`: `LibraryTrack(item:release:)` takes the release fields, and the release artist when the item
   has no artist.
6. `LibraryTrackSourceTests`: two items of one feed and one item of a second feed read two feeds. A failed read
   throws.
7. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

This task has no visual criterion. Task 007 has the visual criteria of phase 5.

## Escalation

Stop and report, with no further change, in these conditions:

- The test target has no fake `MusicIndexClient` answer, and a test of `LibraryTrackSource` needs the network.
- `BrowserContext.Release` cannot become public without a change to a public API that a view uses.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
