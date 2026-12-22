# Browse type word task 001: The recent feed row gives its type word

- Decision: musicindex ADR 0122 R-CLIENT-2 (the row text comes from a shared function) and ADR 0080 R-WORD-1 (the
  type word of a release). musicindex ADR 0124 R-PRIVATE-4 item 3 gives the word of a feed that is not music.
- Source: an operator defect of 2026-12-20, from the orchestrator session. The tiles and the rows of the Search
  browse tabs **Releases** and **Podcasts** show the type dot with no type word. The Library rows and tiles show the
  word, for example "Album".
- Owner of the change: musicindex-lib. This file is the request. Rainbrook does the second step after the lib commit.
- Status: done. musicindex-lib `e09ac39` gives the type word. Rainbrook commit `e86d750` shows it.

## Cause

`RecentFeedRow` in `musicindex-lib/api/src/recent_feeds.rs` has no type word. The Rainbrook row
`RecentSearchReleaseRow` (`Rainbrook/SearchView.swift`) thus gives `ReleaseRowLabel` no `typeWord`, and the label
shows the dot and an empty text. R-CLIENT-2 item 1 does not let the app select the word with its own rules, so the
word must come from the crate.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Release type word | reuse | ~/build/musicindex-lib/publisher/src/row_text.rs | `release_type_word(medium, release_kind, track_count)` gives the word of a search row, a release page and a Library release. |
| Recent feed row | extend | ~/build/musicindex-lib/api/src/recent_feeds.rs | The row gets one field. The response step reads `raw_medium` for the credit line now. |
| Browse row of the app | extend | Rainbrook/SearchView.swift | `RecentSearchReleaseRow` gives the field to `ReleaseRowLabel` as the Library row does. |

## Request To musicindex-lib

1. Add the field `type_word: Option<String>` to `RecentFeedRow`. The UniFFI record gets the field too.
2. In the response step of `RecentFeedsList`, set the field with `row_text::release_type_word`. Give it
   `item.raw_medium`, `item.release_kind` and the track count of the feed, if the response has one. Do not add a
   second rule for the word.
3. A row of the group podcast gets the word of a show (`SHOW_WORD`), as `release_type_word` gives for a
   `raw_medium` that is not music.
4. Add these tests in `api/tests/recent_feeds_cases.rs`:
   - A music row with `release_kind` "album" gives `type_word` "Album".
   - A music row with no `release_kind` and no count gives `None`, as `release_type_word` does.
   - A podcast row gives the word of a show.
5. Send the commit hash. Rainbrook then pins that commit.

## Rainbrook Step After The Lib Commit

1. Pin the lib commit and make the binding again (`scripts/build-musicindex-ffi.sh`).
2. Give `row.typeWord ?? ""` to `ReleaseRowLabel` in `RecentSearchReleaseRow`.
3. Keep one copy of each text on a tile and on a row. The title, the credit line and the type word each show one
   time.

## Acceptance Criteria

Mechanical:

1. The lib tests of item 4 pass.
2. A Rainbrook core test reads a recent row through the crate and finds the type word of the release. With no word,
   the test fails.
3. `scripts/check.sh` in Rainbrook passes.

Visual (open until a person examines it):

1. The tiles and the rows of **Releases** and **Podcasts** in Search show the dot with the type word, as the Library
   tiles do.
