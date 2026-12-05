# Mockup task 004: The Library store, the list sorts and the segment tokens in Core

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 2 to 4, 10 to
  12 and 14. [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md) items 7, 9 and 12.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 4, first of two task packets. Mockup task
  005 gives the views. The main session commits the two tasks together.
- Depends on: [mockup task 003](mockup-task-003-live-stations.md), committed as `7d2ab06`.
- Operator choice, selected by Rainbrook, 2026-12-05: phase 4 has two task packets, Core first, because the phase
  is too large for one run. No view uses this Core code until task 005, so the two tasks have one commit.
- Operator choice, selected by Rainbrook, 2026-12-05: the artist groups of ADR 0044 item 5 wait for an answer from
  the orchestrator session. musicindex-lib has no function that gives the group of an artist. This task makes no
  artist group.
- Operator choice, selected by Rainbrook, 2026-12-05: a followed curator keeps only its key and its name. The role
  label, the count of two-way playlist links and the date of the newest playlist change on the server. Thus the
  Public list gets them from the API when it shows, and the follows file does not keep a copy that can become old.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

Core has the Library store and the sort and the letter sections of a list. It keeps the sort and the view of each
list. It has the token values of the segmented control and of the selected look. Each part has a Core test.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library store | new | Rainbrook/Core/LibraryStore.swift | Searched Rainbrook/Core, ~/build/musicindex-lib and ~/build/HitIt for a store of added releases and tracks on 2026-12-05. HitIt has a full local library with a database, not a file of added items. Use the file pattern of the follows file and of the boost history file. |
| List sort | new | Rainbrook/Core/ListSort.swift | Searched Rainbrook/Core and ~/build/musicindex-lib on 2026-12-05. BrowserSearch.sortKey is the search order, and ADR 0042 item 4 deletes it in phase 8. Do not use it. |
| List preferences | new | Rainbrook/Core/ListPreferences.swift | Searched Rainbrook/Core on 2026-12-05 for a stored sort or view. None exists. |
| Color tokens | extend | Rainbrook/Core/ColorTokens.swift | Add the values of ADR 0041 items 7 and 9. |
| Token test | extend | Tests/RainbrookCoreTests/ColorTokensTests.swift | Compare each new value with the checked copy of tokens.json. |
| Queue item | reuse | Rainbrook/Core/PlaybackQueue.swift | A Library track gives a QueueItem for the play of item 7. |

## Files to read

- `docs/adr/0044-the-library-holds-items-downloads-and-personal-playlists.md` §The Library and §The list controls
- `docs/adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md` items 7 to 9 and 12
- `Rainbrook/Core/Follows.swift` and the code that stores the follows file, `Rainbrook/BoostModel.swift` lines 100 to
  125 (the history file), `Rainbrook/Core/PlaybackQueue.swift` (`QueueItem`), `Rainbrook/Core/MusicIndexAPI.swift`
  (`FeedResponse`, `FeedTrackRow`, `TrackResponse`), `Rainbrook/Core/BrowserContext.swift`
- `Rainbrook/Core/ColorTokens.swift`, `Tests/RainbrookCoreTests/ColorTokensTests.swift`,
  `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json`

## Files to change

- New: `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/ListSort.swift`, `Rainbrook/Core/ListPreferences.swift`,
  `Tests/RainbrookCoreTests/LibraryStoreTests.swift`, `Tests/RainbrookCoreTests/ListSortTests.swift`,
  `Tests/RainbrookCoreTests/ListPreferencesTests.swift`
- Changed: `Rainbrook/Core/ColorTokens.swift`, `Tests/RainbrookCoreTests/ColorTokensTests.swift`

## Do not touch

- All documents, `project.pbxproj`, each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- `BrowserSearch.swift`, `Follows.swift` and the stored format of each existing setting.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0044 item 4: a track that the app can show and play with no network.
public struct LibraryTrack: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String { trackGuid }
    public let feedGuid: String
    public let trackGuid: String
    public let title: String
    public let artist: String
    public let releaseTitle: String
    public let typeWord: String
    public let releaseDate: Date?
    public let durationSeconds: Int?
    public let artworkURL: URL?
    public let audioURL: URL
    /// ADR 0044 item 7: the queue item of a play.
    public var queueItem: QueueItem { get }
}

/// ADR 0044 item 2: a release that the listener added, with each of its tracks that can play.
public struct LibraryRelease: Codable, Equatable, Sendable, Identifiable {
    public var id: String { feedGuid }
    public let feedGuid: String
    public let title: String
    public let artist: String
    public let typeWord: String
    public let releaseDate: Date?
    public let artworkURL: URL?
    public let tracks: [LibraryTrack]
}

/// ADR 0044 items 2 to 4: the Library file.
public struct LibraryContents: Codable, Equatable, Sendable {
    public var releases: [LibraryRelease]
    /// The tracks that the listener added alone.
    public var singleTracks: [LibraryTrack]
    /// Each track of the Library once: the tracks of the releases and the single tracks.
    public var allTracks: [LibraryTrack] { get }
    public func contains(feedGuid: String) -> Bool
    public func contains(trackGuid: String) -> Bool
    public mutating func add(_ release: LibraryRelease)
    public mutating func add(_ track: LibraryTrack)
    public mutating func removeRelease(feedGuid: String)
    /// ADR 0044 item 3: the release leaves, and its other tracks stay as single tracks.
    public mutating func removeTrack(trackGuid: String)
}

/// ADR 0044 item 4: reads and writes `Rainbrook/library.json` in the Application Support folder.
public struct LibraryStore: Sendable {
    public init(fileURL: URL)
    public static var standard: LibraryStore { get }
    public func read() -> LibraryContents
    public func write(_ contents: LibraryContents) throws
}

/// ADR 0044 items 10 and 11, musicindex ADR 0054 R-LIST-13 item 2.
public enum ListSort: String, Codable, CaseIterable, Sendable {
    case newest, oldest, aToZ, zToA
    /// "Newest", "Oldest", "A to Z" and "Z to A".
    public var title: String { get }
}

public enum ListView: String, Codable, CaseIterable, Sendable { case rows, tiles }

/// ADR 0044 item 10: the lists, their sorts and their default sort and view.
public enum ListID: String, CaseIterable, Sendable {
    case artists, releases, tracks, publicPlaylists, personalPlaylists
    public var sorts: [ListSort] { get }
    public var defaultView: ListView { get }
}

/// A row that a list sorts: a name and an optional date.
public protocol ListSortable {
    var sortName: String { get }
    var sortDate: Date? { get }
}

public enum ListOrder {
    /// ADR 0044 items 11 and 12.
    public static func sorted<Row: ListSortable>(_ rows: [Row], by sort: ListSort) -> [Row]
    /// ADR 0044 item 12: the letter sections of a sorted list. Only for A to Z and Z to A.
    public static func letterSections<Row: ListSortable>(_ rows: [Row], by sort: ListSort) -> [(letter: String, rows: [Row])]
}

/// ADR 0044 item 14: the stored sort and view of each list.
public struct ListPreferences {
    public init(defaults: UserDefaults = .standard)
    public func sort(for list: ListID) -> ListSort
    public func setSort(_ sort: ListSort, for list: ListID)
    public func view(for list: ListID) -> ListView
    public func setView(_ view: ListView, for list: ListID)
}
```

## Constraints

### The Library

- `add(_ release:)` replaces a release with the same feed GUID. It removes each single track that the release now
  holds, so a track is in `allTracks` once.
- `add(_ track:)` adds nothing when the track is already in the Library, alone or in a release.
- `removeTrack` of a track in a release: the release leaves, and each other track of that release becomes a single
  track (item 3). `removeTrack` of a single track removes it.
- `allTracks` gives the tracks of the releases in their release order, then the single tracks.
- `LibraryStore.read` gives empty contents when the file is missing or does not decode. `write` makes the folder if
  it is missing and writes the file atomically.
- `LibraryTrack.queueItem` fills each field of `QueueItem` that the track has. Read `QueueItem` for the field names.

### The sort (ADR 0044 items 11 and 12)

- **Newest** sorts by `sortDate`, newest first. **Oldest** sorts by `sortDate`, oldest first. A row with no date
  is last in both directions. Rows with the same date keep their input sequence.
- **A to Z** compares `sortName` with `localizedStandardCompare`, so "Track 2" comes before "Track 15" (musicindex
  ADR 0053 R-LIST-12 item 1). **Z to A** is the reverse of **A to Z**.
- The letter of a row is the first character of `sortName`, with the diacritics removed and in upper case, if it is
  a letter from A to Z. Else the letter is "#".
- `letterSections` with **A to Z** gives "#" first, then A to Z. With **Z to A**, it gives Z to A, then "#". A
  letter with no row has no section. With **Newest** or **Oldest**, it gives one section with the letter "" and all
  rows.

### The stored preferences (ADR 0044 items 10 and 14)

| List | Sorts, the first is the default | Default view |
| --- | --- | --- |
| `artists` | A to Z, Z to A, Newest, Oldest | rows |
| `releases` | Newest, Oldest, A to Z, Z to A | tiles |
| `tracks` | Newest, Oldest, A to Z, Z to A | rows |
| `publicPlaylists` | Newest, Oldest, A to Z, Z to A | tiles |
| `personalPlaylists` | Newest, Oldest, A to Z, Z to A | tiles |

- The keys are `rainbrook.list.LIST.sort` and `rainbrook.list.LIST.view`, with the raw value of `ListID`.
- A stored sort that is not in the sorts of the list gives the default sort.

### The tokens (ADR 0041 items 7, 9 and 12)

- Add `Pair` values for `selected-top`, `selected-bottom`, `selected-edge`, `selected-highlight` and `fill-soft`,
  with the dark and the light value of `tokens.json`.
- Add the numbers `shape.segmented.track-radius`, `track-space`, `segment-radius`, `label-space` and
  `minimum-label-space`.
- Extend `ColorTokensTests` so it compares each new value with the checked copy of `tokens.json`.

### All code

- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `LibraryStoreTests`: add a release with three tracks. `allTracks` has three tracks. Remove the second track. The
   release leaves, and the first and the third track are single tracks.
2. `LibraryStoreTests`: add a single track, then its release. The track is in `allTracks` once.
3. `LibraryStoreTests`: write and read a file in a temporary folder. A missing file and a file with bad data give
   empty contents.
4. `ListSortTests`: **A to Z** gives "Track 2" before "Track 15", and "Été" with the letter "E". **Newest** and
   **Oldest** put a row with no date last.
5. `ListSortTests`: `letterSections` with **A to Z** of "2 Live", "Beta" and "alpha" gives "#", "A" and "B". With
   **Z to A**, it gives "B", "A" and "#".
6. `ListPreferencesTests`: each list gives the default sort and view of the table. A stored sort that the list does
   not have gives the default.
7. `ColorTokensTests` compares each new token with `tokens.json`.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

This task has no visual criterion. Task 005 has the visual criteria of phase 4.

## Escalation

Stop and report, with no further change, in these conditions:

- `tokens.json` does not have one of the token names of §The tokens.
- `QueueItem` needs a field that a Library track does not keep.
- An existing type has one of the names of §The API.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
