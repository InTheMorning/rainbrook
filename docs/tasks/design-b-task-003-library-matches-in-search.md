# Design B task 003: In your Library in Search

- Decision: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 24 to 29.
  musicindex ADR 0117 R-CORE-1 puts the match in musicindex-lib.
- Source: `~/build/musicindex-research/research_notes/ui-design/design-b/README.md` item P-9. The board Q2 is in
  `.../design-b/boards/`. The yellow labels on a board are change marks. Do not draw them.
- Library function: musicindex-lib commit c4a73f0, `ffi/src/search.rs` `library_match` and
  `search/src/library_match.rs`. The Swift name is `libraryMatch(text:items:) -> [String]` with
  `SearchLibraryItem(id:title:artist:releaseTitle:)`. It gives the matched IDs in the sequence of `items`.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file. A new file in `Rainbrook/Core/` needs no change of that file.
- The main session revises ADR 0046 item 25 and changes `AGENTS.md`. Do not change those files.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).

## Operator choices

Each choice is selected by Rainbrook on 2026-12-09 (ADR 0046 §Open Points).

- A field term `title:`, `artist:` or `release:` reads only its field, as musicindex-lib gives it. Each other field
  term has no effect on the section. The main session revises ADR 0046 item 25 for this.
- A Library track that is in a Library release shows through the release row with `track "TITLE"`. It does not also
  show as a track row. A track row is only for a single track (`LibraryContents.singleTracks`).
- When the release row matches through its own text, it shows no `track "TITLE"`. When it matches only through its
  tracks, the first matched track in the release order gives the title.

## Goal

In **All** with a query, Search shows the section **In your Library** first, before the Index sections. The section
has at most five rows, releases first, then tracks. A row uses the Library row with its state icon.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library match | reuse | /home/citizen/build/musicindex-lib/ffi/src/search.rs | `library_match` gives the matched IDs. |
| Binding pin | extend | scripts/build-musicindex-ffi.sh | `lib_revision` moves to c4a73f0. |
| Library contents | reuse | Rainbrook/Core/LibraryStore.swift | `LibraryContents` gives the releases, their tracks and the single tracks. |
| Library lists | extend | Rainbrook/Core/LibraryLists.swift | A new function gives the rows of the section. |
| Library release row | extend | Rainbrook/LibraryView.swift | `LibraryReleaseRow` becomes internal and gets an optional matched track title. |
| Library track row | reuse | Rainbrook/LibraryView.swift | `LibraryTrackRow` shows a single track with its state. |
| Release second line | reuse | Rainbrook/Core/PrivateFeedText.swift | `PrivateFeedText.row(_:).secondLine` gives the second line. |
| Search view | extend | Rainbrook/SearchView.swift | `SearchResults` shows the section first in **All**. |

## Files to read

- ADR 0046 §Search, items 24 to 29. ADR 0044 items 15 and 51.
- `/home/citizen/build/musicindex-lib/search/src/library_match.rs` lines 1 to 140.
- `Rainbrook/SearchView.swift`, `Rainbrook/LibraryView.swift` lines 320 to 420, `Rainbrook/RootView.swift` near line 126.
- `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/Core/LibraryStore.swift` lines 1 to 160.
- `Tests/RainbrookCoreTests/LibraryListsTests.swift`, `Tests/RainbrookCoreTests/SearchFieldsTests.swift`. The second
  file shows how a Core test calls an FFI function.

## Steps

1. In `scripts/build-musicindex-ffi.sh`, set `lib_revision=c4a73f0`. Run the script. Make sure that the generated
   Swift binding has `libraryMatch`.
2. In `Rainbrook/Core/LibraryLists.swift`, add the model of the section:
   - A type `LibrarySearchRow`: either `.release(LibraryRelease, matchedTrack: String?)` or `.track(LibraryTrack)`,
     with a stable `id`.
   - A function `librarySearch(_ contents: LibraryContents, text: String, limit: Int = 5) -> [LibrarySearchRow]`.
   - It gives `libraryMatch` one item for each release (`releaseTitle` empty), one item for each track of each
     release (`releaseTitle` = the release title), and one item for each single track. Use IDs with a prefix for
     each kind, so that a release ID and a track ID cannot be the same.
   - Release rows come first, in the sequence of `contents.releases`. Then the single track rows, in the sequence
     of `contents.singleTracks`. The function stops at `limit` rows.
   - Apply the operator choices above for `matchedTrack`.
3. Make `LibraryReleaseRow` internal. Add `var matchedTrack: String? = nil`. When it is set, the second line ends
   with ` · track "TITLE"`. Keep each other behavior of the row.
4. In `Rainbrook/SearchView.swift`, `SearchResults` gets the rows of step 2 from `LibraryModel.contents` and the
   query. When `scope == nil` and the rows are not empty, it shows `Section("In your Library")` before the Index
   sections. The section shows also while the Index request loads. A release row uses `LibraryReleaseRow` with the
   rows view, `selecting: false`. A track row uses `LibraryTrackRow` with the single tracks of the section as its
   play context and the context title "In your Library".
   - The section has no effect on the empty state "No results for …". Show that text only when the Index has no
     row and the section has no row.
   - The other scopes do not show the section.
5. Add the tests of the mechanical criteria in `Tests/RainbrookCoreTests/LibrarySearchTests.swift`.

## Acceptance criteria

### Mechanical

Each criterion is proved by a test in `LibrarySearchTests`, except the last.

- A query word that is in a release title gives that release row, with no matched track.
- A query word that is only in a track title of a Library release gives the release row with `matchedTrack` set to
  that track title. The track does not give a second row.
- A query word in a single track gives a track row after each release row.
- The function gives at most five rows, and the releases come first.
- `title:`, `artist:` and `-` apply as musicindex-lib gives them. One test for each.
- A query with no match, and an empty query, give no row.
- In **All**, the section rows come before the Index rows. This criterion is a test of `librarySearch` plus the
  order in `SearchResults`. The main session examines the order in the visual check, because `SearchResults` is a
  SwiftUI view that the Linux tests cannot reach.
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

The main session does these checks on the simulator, in dark and in light. A person examines them after.

- Board Q2: in **All**, **In your Library** is the first section, with the state icons of the Library rows.
- A release that matches only through a track shows `track "TITLE"` at the end of its second line.
- The scopes **Releases**, **Tracks**, **Artists** and **Labels** do not show the section.
- A query with no Library match shows no section.

## Checks

- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`
- `swift test --filter LibrarySearchTests`

## Review corrections

The review of the first change found four defects. Correct each one. Keep each other part of the change.

1. `SearchResults` puts `.sheet`, `.clearsActionMessage`, `.commitsDownloadDeletions` and the two `.onChange` on a
   `Group` in a `List`. SwiftUI applies a modifier of a `Group` to each child. Thus a child that goes away, for example
   the `ProgressView`, can remove the message and commit a download deletion. Move `message`, `beforeRows`,
   `playlistTrack` and these modifiers to `SearchView`, on the `List`. Give `SearchResults` the bindings or the
   closures that it needs.
2. When six single tracks match and the listener removes the fifth, the section shows six rows and the message
   moves to the end. Correction: while a message shows, the section shows only the rows whose IDs are in
   `beforeRows`. When the message goes away, the section shows the new rows. Put the row filter in a Core function
   and add a test for this case in `LibrarySearchTests`.
3. Each read of `libraryRows` calls `librarySearch`, and the body reads it more than one time. Calculate the rows one
   time for each change of the query, the scope or `library.contents`. For example, use `.task(id:)` in `SearchView`
   on a value that holds the query and the contents. Use the same rows for the section, the empty state
   and `beforeRows`.
4. When a Library write fails, `library.error` has the text, but Search does not show it. Show
   `library.error` in the section, as `LibraryView` does at line 88.

## Status

- The code and the corrections are in commit `bd966af`. The gate passes with 858 tests.
- The agent visual checks are done on build `bd966af`
  ([review](../reviews/2026-12-09-design-b-packet-3.md)).
- The simulator checks used recorded Index answers, because the simulator has no network route (error -1009 on each
  request, also on a new device). The answers are real. Each one came from `curl` on the host on 2026-12-09, and
  [the record list](design-b-task-003-recorded/recorded.tsv) gives each command and time.
- Open: the check with a live network, and the human visual checks.
