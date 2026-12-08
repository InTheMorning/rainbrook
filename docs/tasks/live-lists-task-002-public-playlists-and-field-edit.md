# Live lists task 002: The public playlists and the field row edit come from the crate

- Decision: musicindex ADR 0125 R-API-2 and musicindex ADR 0117 R-CORE-1.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/rainbrook-live-lists-brief.md`, step 6,
  and the orchestrator message of 2026-12-08.
- Crate: musicindex-lib `854a365`, not pushed. Build from the local checkout `~/build/musicindex-lib`.
  - `2b742c6` adds `apply_field_row(text, cursor, SearchFieldChoice) -> SearchTextEdit?` in `ffi/src/search.rs`.
    The cursor is in UTF-16 units.
  - `854a365` adds `confirmed_publisher` and `unconfirmed_publisher` (`PublisherLink`: `feed_guid`, `title`, `role`,
    `role_agreement`) to `RecentFeedRow` in `ffi/src/api.rs`.
- Depends on: [live lists task 001](live-lists-task-001-crate-lists.md), commit `93b66ba`.

## Goal

The Library public playlists come from the crate list `RecentFeedsList`. The field panel applies a row through the
binding function `applyFieldRow`. Swift deletes its own copies in the same change.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API lists core | reuse | /home/citizen/build/musicindex-lib/ffi/src/api.rs | `RecentFeedsList` with the publisher links. |
| Field row edit | reuse | /home/citizen/build/musicindex-lib/ffi/src/search.rs | `apply_field_row` owns the quote and escape rule. |
| List runner | reuse | Rainbrook/Core/SearchListRunner.swift | `ListRunner<RecentFeedsList>` runs the effects. |
| Library public lists | extend | Rainbrook/Core/LibraryLists.swift | The playlists are `RecentFeedRow` from the runner. |
| Field panel rows | extend | Rainbrook/Core/SearchFields.swift | Delete `apply(row:to:)` and `Edit`. A row gives its `SearchFieldChoice`. |
| HTTP transport | extend | Rainbrook/Core/MusicIndexAPI.swift | Delete `.recentFeeds`, `PlaylistPublisherLink` and the publisher fields of `FeedSummaryRow`. |

## Files to read

- `~/build/musicindex-lib/ffi/src/search.rs` (`SearchFieldChoice`, `SearchTextEdit`, `apply_field_row`) and
  `~/build/musicindex-lib/ffi/src/api.rs` (`PublisherLink`, `RecentFeedRow`, `RecentFeedsView`).
- `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/Core/SearchFields.swift`, `Rainbrook/Core/MusicIndexAPI.swift`,
  `Rainbrook/Core/SearchListRunner.swift`, `Rainbrook/SearchFieldPanel.swift`, `Rainbrook/PlaylistsView.swift`.
- `Tests/RainbrookCoreTests/LibraryListsTests.swift`, `SearchFieldsTests.swift`, `MusicIndexAPITests.swift`,
  `SearchListRunnerTests.swift`.

## Files to change

- `scripts/build-musicindex-ffi.sh`: only the line `lib_revision=8f14f6b`, to `lib_revision=854a365`. Then run
  `scripts/build-musicindex-ffi.sh`.
- The files of the table above with the status `extend`, `Rainbrook/SearchFieldPanel.swift`, and the tests.

## Do not touch

- Each document, `Package.swift`, the other lines of `scripts/`, and musicindex-lib.
- `FeedSummaryRow` itself and the route `.feedsByName`. `FollowedFeeds` and `BrowserPages` use them.

## What to build

1. **The pin.** Move the pin to `854a365` and make the FFI output.
2. **The field row edit.** Delete `SearchFields.apply(row:to:)` and `SearchFields.Edit`. `SearchFields.Row` gives a
   `choice: SearchFieldChoice` (`.field` and `.value` give `.row(row:)`, `.name` gives `.name(name:)`).
   `SearchFieldPanel` calls `applyFieldRow(text:cursor:choice:)` with the cursor `text.utf16.count`, as the field list
   uses, and gives `edit.text` to `apply`.
3. **The public playlists.** `LibraryLists.PublicData.read` reads the playlists through a
   `ListRunner<RecentFeedsList>` with `RecentFeedsQuery(artistKey: nil, medium: "musicL", limit: 200)`.
   - Put the read of all pages in one small function of the runner for `RecentFeedsList`. It sends `.open`, reads
     the views, sends `.loadMore` while the state is `idle` and `canLoadMore` is true, and ends when the state is
     `idle` with `hasMore` false (the rows) or `failed` (nil). It sends `.closed` at the end. It has no page logic of
     its own.
   - `PublicData.playlists` is `[RecentFeedRow]`. Move `curatorLink` to an extension of `PublisherLink`.
     `publicRows` and `publicPlaylistRows` read `confirmedPublisher` and `unconfirmedPublisher` of the crate row.
     The note of a public playlist row is `subtitle ?? ""`. Keep the rest of the behavior.
   - Keep the read of the node options and of `.playlistPublishers`.
4. **The deletions.** Delete the route `.recentFeeds`, `PlaylistPublisherLink`, and the two publisher fields and
   their coding keys of `FeedSummaryRow`. Change the `private:` guard test to the route `.feedsByName`. Delete each
   test of deleted code. Keep each fixture that another test uses.
5. **The tests.**
   - `LibraryListsTests` makes `RecentFeedRow` values with the publisher links in place of decoded
     `FeedSummaryRow` values, and keeps each current case.
   - One test of the all pages read with the fake HTTP: two pages give the rows of both pages, and a throw gives nil.
   - One test in `SearchFieldsTests`: the choice of a `.name` row with a space gives the edit of the binding, and the
     cursor is in UTF-16 units (for example the name "Béa Two").

## Acceptance criteria

Mechanical:

1. A search of `Rainbrook/` for `.recentFeeds(`, `PlaylistPublisherLink`, `apply(row:` and `replacingOccurrences(of:
   "\\"` finds nothing.
2. The tests of item 5 pass.
3. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes with the xtool iPhone build.
4. The report lists each deleted test and each new test, and the test count before (838) and after.

Visual, for the operator, open until a person checks them: the public playlists of the Library show as before, with
the curator rows and the note "unverified link". A name from the field panel goes into the search text.

## Checks

- `swift build` and `swift test`. Then `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Write each comment in Simplified Technical English: `~/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave each change in the working tree. Report the files, the tests and the counts.
- If the crate needs a change, stop and report.
