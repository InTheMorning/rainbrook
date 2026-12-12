# Link State Task 001: The Four Link States Of musicindex ADR 0143

- Owner: musicindex ADR 0143 R-LINKSTATE-1 to R-LINKSTATE-4, in `../musicindex/docs/adr/`. ADR 0132 items 83, 84
  and 89 give the role agreement.
- Lib: musicindex-lib `aba1ab4` (publisher task 005, commit `84f7966`, and its "Orchestrator Choices, 2026-12-12").
  `scripts/build-musicindex-ffi.sh` has `lib_revision=aba1ab4`.
- Requester: the orchestrator session, 2026-12-12.
- Status: blocked. The current lib gives a state for no place that Rainbrook shows. See §Places.

## Goal

Each place that shows a link of a person or a page gets its values from the lib (R-LINKSTATE-4). The values are the
state, the row text, the help text, the marker and the tap. The app keeps no copy of the words or of the state logic.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Link state, words, marker and tap | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | The binding of the lib. The lib owns them (R-LINKSTATE-4). |
| Entity dot and ring | extend | Rainbrook/ListControls.swift | Adds the word "claim" after the ring. |
| Entity colors | reuse | Rainbrook/Core/ColorTokens.swift | |
| Release list of an entity page | extend | Rainbrook/BrowserPages.swift | Adds the claim section. |

## Lib API at `aba1ab4`

- `linkState(link:)` takes a `ReleasePublisherLink?`. A nil link gives `.name`. A role conflict gives nil.
- `linkStateView(state:)` gives `label`, `helpText`, `marker` and `onEntityPage`.
- `linkRowText(state:roleWord:)`, `linkTap(link:name:)` and `entityPageWorks(links:)`.
- Only `FeedPageView.release.publishers` gives `ReleasePublisherLink` values to an app.

## Places

The search of 2026-12-12 (ChatGPT `ask`, then the main session read the code) found these places.

| Place | Code | Now | Lib state at `aba1ab4` |
| --- | --- | --- | --- |
| Release header artist line | `PageHeaderView.swift` (`FeedPageHeader.subtitle`, a `PageSubtitle`) | Accent text, a tap opens the linked page | None. Waits for the lib. |
| Release credit and publisher rows | None | The release page shows no rows for `release.publishers` | The input exists. No place shows it. |
| Artist page (name list) releases | `BrowserPages.swift` (`RecentFeedsView.rows`) | Release rows, no marker | None. Waits for the lib. |
| Artist publisher page releases | `BrowserPages.swift:661-676` | Swift selects the `publisher_to_music` rows | None. Waits for the lib (`entityPageWorks` input). |
| Curator page playlists | `BrowserPages.swift:661-676` | Swift selects the `publisher_to_playlist` rows | None. Waits for the lib. |
| Search rows of artists and publishers | `SearchView.swift` (`BrowserResultRow`) | Dot or ring from `SearchListRow.hollow` | None. Waits for the lib. |
| Search browse artist rows | `SearchBrowseView.swift` (`ArtistBrowseRowView`) | Dot or ring from `ArtistBrowseRow.hollow` | None. Waits for the lib. |
| Library artist rows | `LibraryView.swift` (`LibraryArtistRowView`) | Dot or ring from `LibraryArtistRow.hollowDot` | None. Waits for the lib. |

- Orchestrator choice, 2026-12-12: do not derive a state in Swift from `hollow`, and do not match a credit GUID in
  Swift. The lib adds the missing states with the publisher page rows.
- Open point for the orchestrator: the release page has no rows for its publisher links. The site shows them as the
  Artist, Label and Other feeds rows of an album page (ADR 0132 item 93). A new section in Rainbrook is a design
  choice. This task does not add it unless the orchestrator says so.

## Checks

Mechanical:

1. A view model test at the layer that owns each place: one case for each state, and one case for a conflict link
   that does not show.
2. `scripts/check.sh` passes.

Visual, by the main session on the simulator:

1. Dark and light shots of a release with a state 1 row, a state 2 row and a claim row.
2. Dark and light shots of an entity page with a claim section.

## Review

Open.
