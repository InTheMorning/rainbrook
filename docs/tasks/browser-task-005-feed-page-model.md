# Browser Task 005: The Release Page And The Playlist Page Use The Lib Feed Page Model

Status: done.

## Source

- Brief: `~/build/musicindex-research/research_notes/client-apps/rainbrook-feed-page-move-brief.md`
  (musicindex-research `b93aa26`).
- Model: musicindex-lib `b3e631c`, `api/src/feed_page.rs` and `ffi/src/api.rs` (the binding).
- Differences from the Swift code: musicindex-lib `docs/tasks/api-task-006.md`, section "Differences From The
  Swift Code".

## Owning Records

- musicindex ADR 0117 R-CORE-1, ADR 0121 R-IO-1 and ADR 0125 R-VIEW-4.
- musicindex ADR 0122 R-CLIENT-3 items 1 and 2.
- Rainbrook ADR 0037 §The sources of a context items 1 to 3 and §The pages item 2.
- Rainbrook ADR 0040 items 31 to 36, and ADR 0044 items 7 and 45.

## Goal

The release page and the public playlist page get their header and rows from the binding type `FeedPage`. The
Library makes a saved release and its tracks from `FeedPageRelease` and `feedPageLibraryTrack(item:release:)`. The
personal playlist page gets its actions from `pageActions(kind:canPlay:hasFunding:)`. Then
`Rainbrook/Core/BrowserContext.swift` and the page functions of `Rainbrook/Core/PageHeader.swift` are deleted.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page model | reuse | ~/build/musicindex-lib/api/src/feed_page.rs | `FeedPage`, `FeedPageView`, `FeedPageRelease`, `feedPageLibraryTrack` and `pageActions`, through the binding. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` is `b3e631c`. The main session ran the script. `Vendor/musicindex-ffi/` has the new binding. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | `FeedPage` conforms to `CrateList`. Do not write a second runner. |
| Release artist row | reuse | ~/build/musicindex-lib/ffi/src/api.rs | `release_artist_row` reads `FeedPageRelease.publishers`. |
| Header view | extend | Rainbrook/PageHeaderView.swift | It takes the type word, the subtitle and the actions from the caller. |
| Library store | extend | Rainbrook/Core/LibraryStore.swift | `LibraryTrack` and `LibraryRelease` get initializers from the model types. |
| Library track source | extend | Rainbrook/Core/LibraryTrackSource.swift | It drives `FeedPage` with the runner. |

Deleted: `Rainbrook/Core/BrowserContext.swift` and the page functions of `Rainbrook/Core/PageHeader.swift`. The
model gives each value.

## Steps

1. Done by the main session: `lib_revision=b3e631c` in `scripts/build-musicindex-ffi.sh`, and the binding is
   built. Do not run the script again. Read the generated types in
   `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`.
2. Runner. `FeedPageEvent` has no filter event.
   - Change the `CrateList` requirement `static func filter(_ filter: ListFilter?) -> Event` to give `Event?`.
   - `bindFilter` sends nothing for `nil`. The other four lists keep their behavior.
   - Add `extension FeedPage: CrateList`. `clock(nowMs:unixSecs:)` gives `.clock(nowMs:)`. `isFilter` gives
     `false`.
   - Add a test: a `ListRunner<FeedPage>` with a fake `MusicIndexHTTP` gives the rows of a release and of a
     playlist. Use the fake HTTP type of the other runner tests.
3. `Rainbrook/BrowserPages.swift`: for `.release` and `.playlist`, the page makes a `ListRunner<FeedPage>`, sends
   `.open(kind:feedGuid:)`, reads `views`, and sends `.closed` when the page goes away. Remove `BrowserContext`
   from the page.
   - The header uses `FeedPageView.header`: `typeWord`, `subtitle` (the text, and the link from
     `subtitle.link`, a `RowTarget`, as a `BrowserRoute`), `imageUrl`, `fundingLinks` and `actions`.
   - The rows use `FeedPageView.rows`. A row with `pending` true shows a progress view in place of the duration.
     A row with no `item` is gray (`.secondary` foreground) and its tap does nothing.
   - Play and a row tap use the queue items of the view: `rows.compactMap(\.item)` converted to `QueueItem`, and
     the row `queueIndex` as the start index.
   - `FeedPageView.state` `.failed` shows the current error text of the page.
   - The Library add on a release page uses `FeedPageView.release`.
4. Library, `Rainbrook/Core/LibraryStore.swift` and `Rainbrook/Core/LibraryTrackSource.swift`:
   - `LibraryTrack.init(item: FeedPageItem, release: FeedPageRelease)` calls `feedPageLibraryTrack(item:release:)`.
     It stores `""` when the artist is `nil`, as today.
   - `LibraryRelease` is made from `FeedPageRelease`, `FeedPageView.rows` and the feed GUID. The stored values
     (title, artist, type word, date, artwork address, release kind, track count, artist inputs) are the same as
     before for an album with a stated artist.
   - `LibraryArtistInputs` gets `init(release: FeedPageRelease)`. Keep `init(feed:)` only if a caller that is not
     a page still needs it (`Rainbrook/LibraryModel.swift` line 69).
   - `LibraryTrackSource` drives `FeedPage` with `ListRunner<FeedPage>`, not with `BrowserContext.load`. It waits
     until the view state is not `.loading` and no row is `pending`.
   - `BrowserContext.queueItem` goes away. Convert `FeedPageItem` to `QueueItem` in one place, for example
     `extension QueueItem { init?(_ item: FeedPageItem) }` in `Rainbrook/Core/`.
5. `Rainbrook/PersonalPlaylistPage.swift`: use `pageActions(kind: .personalPlaylist, canPlay:, hasFunding: false)`.
6. `Rainbrook/Core/PageHeader.swift`: delete `actions`, `typeWord`, `subtitle`, `Kind`, `Action` and `Subtitle`.
   Use the binding types `PageKind` and `PageAction`. Move `artIsRound` into `Rainbrook/PageHeaderView.swift`. The
   artist, curator and personal playlist pages give their fixed type word ("Artist", "Curator", "Your playlist · on
   this iPhone") to `PageHeaderView`. If `PageHeader.swift` is then empty, delete it.
7. `Rainbrook/Core/TrackSection.swift`: `reverseName(kind:reversed:)` takes `FeedPageKind`.
8. Tests: delete `Tests/RainbrookCoreTests/BrowserContextTests.swift` and the tests of the deleted `PageHeader`
   functions. Change `LibraryStoreTests` and `LibraryArtistsTests` to the model types. Add the test of acceptance
   criterion 3. In the report, name each deleted test case and say if a case in
   `~/build/musicindex-lib/api/tests/feed_page_cases.rs` covers it.

Do not change a file that is not in this list without a reason in the report.

## Acceptance Criteria

Mechanical:

1. `Rainbrook/Core/BrowserContext.swift` is deleted. `grep -rn BrowserContext Rainbrook Tests` finds nothing.
2. `Rainbrook/Core/PageHeader.swift` has no function `actions`, `typeWord` or `subtitle`. `grep -rn
   "PageHeader\.\(actions\|typeWord\|subtitle\)" Rainbrook Tests` finds nothing.
3. A test shows that a `LibraryRelease` and its `LibraryTrack` values from a `FeedPageRelease` are the same as the
   values that the deleted code stored, for an album with a stated artist. Write the expected values as
   literals in the test.
4. A `ListRunner<FeedPage>` test gives the release rows and the playlist rows from a fake HTTP answer.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` exits 0.

Visual (the main session takes the screenshots; the orchestrator and then the operator examine them):

1. A release page and the public playlist `8a9e6834-f8cc-4b85-ac85-2cc718f6d04f` show the header and the rows as
   before, except the five differences of `api-task-006.md` and no row for a `podcast_publisher` entry.
2. An unresolved row is gray.

## Rules For The Delegate

- Read `/home/citizen/.agents/skills/asd-ste100/SKILL.md`. Write code comments and the report in STE.
- Do not commit. Leave the change in the working tree. The main session reads the diff, runs the gate and
  commits.
- If a step needs an architecture decision that this file does not give, stop and report.
