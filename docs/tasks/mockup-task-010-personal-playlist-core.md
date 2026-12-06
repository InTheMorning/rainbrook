# Mockup task 010: The personal playlist store, its list and its messages in Core

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 22, 35, 37
  to 44 and 47 to 49, and its change of [ADR 0034](../adr/0034-the-playback-queue.md): a personal playlist is a
  context.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 7, first of two task packets. Mockup task
  011 gives the views. The main session commits the two tasks together.
- Depends on: [mockup task 008](mockup-task-008-download-core.md), committed as `797e205`. Do not change
  `DownloadQueue.swift` or `DownloadStore.swift`. Add to `ActionMessage.swift` and keep the changes of task 008.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- An entry keeps a `LibraryTrack` (item 38 gives the data of item 4, and `LibraryTrack` holds it) and its own ID,
  because a track can be in a playlist more than one time (item 41).
- Each entry has an audio URL, so each entry can play. Item 44 says that an entry that does not resolve is gray.
  The store keeps no entry without an audio URL, so no entry is gray in this phase.
- **Undo** of a playlist change writes back the playlists from before the change, as **Undo** of the Library does.
  **Undo** of **Delete Playlist** also gives the ID of the playlist, and the view opens its page again (item 49).
- No screen of ADR 0044 renames a playlist. The store has no rename until a record gives a screen for it. The
  rename of the ADR 0044 mechanical criterion stays open.
- One generic JSON file store reads and writes the Library and the playlists. `LibraryStore` keeps its API.

## Goal

Core gives these parts:

- The personal playlists, their store and each change of items 39 to 43.
- The rows of **Personal** with the sorts and the views of item 10.
- The route of a personal playlist page.
- The texts and the **Undo** of the playlist messages of item 47.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| JSON file store | extend | Rainbrook/Core/LibraryStore.swift | Move the read and the write of `LibraryStore` into a generic `JSONFileStore`. `LibraryStore` and the playlist store use it. Do not copy the code. |
| Personal playlists | new | Rainbrook/Core/PersonalPlaylists.swift | Searched Rainbrook/Core and ~/build/musicindex-lib on 2026-12-05. `FollowList` holds public follows. `PlaybackQueue` holds the queue. No type holds a list that the listener makes. |
| List rows | extend | Rainbrook/Core/LibraryLists.swift | Add the rows of **Personal**. `ListID.personalPlaylists` already exists in `ListSort.swift`. |
| Route | extend | Rainbrook/Core/BrowserRoute.swift | Add the page of a personal playlist. |
| Action message | extend | Rainbrook/Core/ActionMessage.swift | Add the texts and the Undo of the playlist actions. |

## Files to read

- ADR 0044 §Selection, §The Playlists tab, §Personal playlists, §The More sheet and §The messages.
- `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/Core/ListSort.swift`,
  `Rainbrook/Core/BrowserRoute.swift`, `Rainbrook/Core/ActionMessage.swift`, `Rainbrook/Core/PlaybackQueue.swift`
  (`moveUpNext`, the pattern of a move).
- `Tests/RainbrookCoreTests/LibraryStoreTests.swift` and `Tests/RainbrookCoreTests/ActionMessageTests.swift`.

## Files to change

- New: `Rainbrook/Core/PersonalPlaylists.swift`, `Tests/RainbrookCoreTests/PersonalPlaylistsTests.swift`
- Changed: `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/LibraryLists.swift`,
  `Rainbrook/Core/BrowserRoute.swift`, `Rainbrook/Core/ActionMessage.swift`,
  `Tests/RainbrookCoreTests/LibraryStoreTests.swift`, `Tests/RainbrookCoreTests/ActionMessageTests.swift`

## Do not touch

- All documents, `project.pbxproj` and each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- `Rainbrook/Core/DownloadQueue.swift`, `Rainbrook/Core/DownloadStore.swift` and their tests.
- The stored format of `queue.json` and of `library.json`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0044 items 4 and 38: one JSON file in Application Support/Rainbrook.
public struct JSONFileStore<Value: Codable & Sendable>: Sendable {
    public init(fileURL: URL, empty: Value)
    /// The file `name` in the folder of `LibraryStore.standard`.
    public static func standard(name: String, empty: Value) -> JSONFileStore<Value>
    /// A missing or bad file gives `empty`.
    public func read() -> Value
    public func write(_ value: Value) throws
}

/// ADR 0044 items 38 and 41.
public struct PersonalPlaylistEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let track: LibraryTrack
    public init(id: UUID = UUID(), track: LibraryTrack)
}

public struct PersonalPlaylist: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let created: Date
    public var entries: [PersonalPlaylistEntry]
}

public struct PersonalPlaylists: Codable, Equatable, Sendable {
    public var playlists: [PersonalPlaylist]
    public init()
    public func playlist(id: UUID) -> PersonalPlaylist?
    /// Item 39 and item 40: a name with only spaces gives nil. The tracks become the first entries.
    public mutating func create(name: String, tracks: [LibraryTrack], now: Date) -> UUID?
    /// Item 40: the tracks go at the end, in their sequence.
    public mutating func add(_ tracks: [LibraryTrack], to id: UUID)
    /// Item 43: the same index rule as `PlaybackQueue.moveUpNext`.
    public mutating func move(in id: UUID, from source: IndexSet, to destination: Int)
    public mutating func remove(entryIDs: Set<UUID>, from id: UUID)
    public mutating func delete(id: UUID)
}

/// The file `playlists.json`.
public typealias PersonalPlaylistStore = JSONFileStore<PersonalPlaylists>

extension PersonalPlaylistStore {
    public static var standardPlaylists: PersonalPlaylistStore { get }
}

/// ADR 0044 item 37: a row of Personal.
extension PersonalPlaylist: ListSortable { }

extension LibraryLists {
    /// Item 10: Newest and Oldest use `created`.
    public static func personal(_ playlists: PersonalPlaylists, sort: ListSort) -> [PersonalPlaylist]
}

extension BrowserRoute {
    // A new case: personalPlaylist(id: UUID, name: String). Its `follow` is nil.
}

extension ActionMessageText {
    public static func addedToPlaylist(_ name: String, playlist: String) -> String
    public static func createdPlaylist(_ playlist: String) -> String
    public static func moved(_ title: String, position: Int) -> String
    public static func removedFromPlaylist(_ name: String, playlist: String) -> String
    public static func deletedPlaylist(_ playlist: String) -> String
}
```

`ActionMessage.Undo` gets the case `playlists(before: PersonalPlaylists, reopen: UUID?)`. `reopen` is the ID of a
deleted playlist, else nil.

## Constraints

- `LibraryStore` keeps `init(fileURL:)`, `standard`, `read()` and `write(_:)` with the same results. It uses
  `JSONFileStore<LibraryContents>`. The existing `LibraryStoreTests` pass with no change.
- `create` trims the spaces at the two ends of the name. `create`, `add`, `move`, `remove` and `delete` with an ID
  that is not in the list change nothing.
- The texts of item 47, word for word. NAME follows `ActionMessageText.name`:
  - `Added NAME to "PLAYLIST".`
  - `Created "PLAYLIST".`
  - `Moved "TRACK" to position N.` N starts at 1.
  - `Removed NAME from "PLAYLIST".`
  - `Deleted "PLAYLIST".`
- `ListSortable` of a playlist: the sort name is the name, the sort date is `created`.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PersonalPlaylistsTests`: `create` with "  Night  " gives a playlist "Night" with the given tracks. `create` with
   "   " gives nil.
2. `PersonalPlaylistsTests`: `add` of a track that is already in the playlist gives two entries with different IDs.
3. `PersonalPlaylistsTests`: `move` of entries A, B, C from 0 to 3 gives B, C, A. `remove(entryIDs:)` removes only
   the given entries. `delete` removes the playlist.
4. `PersonalPlaylistsTests`: a write and a read in a temporary folder give the same playlists. A missing file gives
   no playlist.
5. `PersonalPlaylistsTests`: `LibraryLists.personal` with **Newest** gives the newest `created` first, and with **A
   to Z** puts "Mix 2" before "Mix 10".
6. `ActionMessageTests`: the five texts of §Constraints, for one track and for three tracks where NAME applies.
7. `LibraryStoreTests` pass with no change.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

This task has no visual criterion. Task 011 has the visual criteria of phase 7.

## Escalation

Stop and report, with no further change, in these conditions:

- An existing type already has one of the names of §The API.
- A new case of `BrowserRoute` breaks a `switch` outside `Rainbrook/Core/`. Report each place. Do not change it.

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
