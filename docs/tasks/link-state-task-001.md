# Link State Task 001: The Four Link States Of musicindex ADR 0143

- Owner: musicindex ADR 0143 R-LINKSTATE-1 to R-LINKSTATE-4, in `../musicindex/docs/adr/`. ADR 0132 items 83, 84
  and 89 give the role agreement.
- Lib: musicindex-lib `b45bbe5` (publisher task 005 and api task 032, with their orchestrator choices).
  `scripts/build-musicindex-ffi.sh` has `lib_revision=b45bbe5`. The main session built `Vendor/musicindex-ffi`. Do
  not change the pin.
- Requester: the orchestrator session, 2026-12-12.
- Status: done in the commits `c6f2857`, `d7dfe4f` and `3a3cd47`. Lib `b45bbe5` gives a state for each place in
  §Places.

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
| Feed page runner | reuse | Rainbrook/Core/SearchListRunner.swift | Opens the two publisher kinds as it opens a release. |
| Search page | extend | Rainbrook/SearchView.swift | Takes an initial query. |
| Navigation route | extend | Rainbrook/Core/BrowserRoute.swift | Adds the search route. |

## Lib API at `aba1ab4`

- `linkState(link:)` takes a `ReleasePublisherLink?`. A nil link gives `.name`. A role conflict gives nil.
- `linkStateView(state:)` gives `label`, `helpText`, `marker` and `onEntityPage`.
- `linkRowText(state:roleWord:)`, `linkTap(link:name:)` and `entityPageWorks(links:)`.
- Only `FeedPageView.release.publishers` gives `ReleasePublisherLink` values to an app.

## Places

The search of 2026-12-12 (ChatGPT `ask`, then the main session read the code) found these places.

| Place | Code | Now | Lib state at `aba1ab4` (before `f44a634`) |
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
- Orchestrator choice, 2026-12-12: the release page shows the lib state on the header artist line (`PageSubtitle`)
  only. It gets no new section for its links, because ADR 0142 sets that page.
- Orchestrator choice, 2026-12-12: the Library artist rows are in this task. The lib adds their state with the other
  row types.

## Lib API at `f44a634`

Read these in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`:

- `LinkState`, `LinkMarker`, `LinkStateView`, `linkStateView(state:)`, `linkRowText(state:roleWord:)`.
- `PageSubtitle.state` and `PageSubtitle.link`. The link of a credit with no feed GUID is
  `SearchListRowTarget.search(query:)`.
- `SearchListRow.linkState`, `ArtistBrowseRow.linkState`, `LibraryArtistRow.linkState`. The type word and the
  subtitle of these rows already hold the row text, for example "Claim" or "Feed · role from the release".
- `FeedPageKind.artistPublisher` and `.curator`, `FeedPageView.works` (`PageWorks`, `PageWork`).
- The lib task with the rules: `../musicindex-lib/docs/tasks/api-task-032.md`. Read it with
  `git -C ../musicindex-lib show f44a634:docs/tasks/api-task-032.md`.

## Work

1. `SearchListRowTarget.search(query:)` (R-LINKSTATE-2 item 4). Each `switch` statement of `SearchListRowTarget`
   handles it.
   Add `BrowserRoute.search(query:)`. Its destination is the search page with the query in the field and the
   results open. Extend `SearchView` with an initial query. Do not copy it. `BrowserRoute.follow` gives nil for it.
   A tap opens no entity page.
2. The marker. Add one Core function that gives the marker of a row from its lib state:
   `linkStateView(state:).marker` when the row has a state, else the current `hollow` flag (a row with no state, for
   example a "Feed" row with a ring). `.none` shows no dot and no ring. `hollow == false` does not mean a filled
   dot when the state is `.name`. Do not derive a state from `hollow`.
3. The dot view in `Rainbrook/ListControls.swift` takes the marker in place of `hollowDot`. Keep the ring width
   1.5. `.hollowWithClaim` draws the ring. The row text of the lib already holds the word "Claim", so the row shows
   no second word. Show the type word of a claim row in the muted text color.
4. The accessibility hint of each row with a state is `linkStateView(state:).helpText` (R-LINKSTATE-2 item 3). The
   dot stays hidden from accessibility.
5. The places: search rows (`SearchView.swift` `BrowserResultRow`), artist browse rows (`SearchBrowseView.swift`
   `ArtistBrowseRowView`), Library artist rows (`LibraryView.swift` `LibraryArtistRowView`). Use the lib
   `linkState` field of each row. Delete `LibraryArtistRow.hollowDot` in `Rainbrook/Core/LibraryPlatform.swift`
   when no code uses it.
6. The release header artist line (`PageHeaderView.swift`). The line shows no dot (R-LINKSTATE-3 item 4).
   - State 1 and state 4: the text only.
   - State 2 and state 3: `linkRowText(state:roleWord:)` with the credit text as the role word, for example
     "Sakrecoer · claim". The name keeps the accent color. The state words are in the muted text color.
   - No state: the text only.
   - The hint is the help text of the state. A tap on `.search` pushes `BrowserRoute.search(query:)`.
7. The artist publisher page and the curator page (`BrowserPages.swift`, the `.artistPublisher` and `.curator`
   case of `load()`). Open them with the `FeedPage` runner and `FeedPageKind.artistPublisher` or `.curator`, the
   same as `.release`. Delete the Swift selection of the `publisher_to_music` and `publisher_to_playlist` rows.
   - The list shows `works.listed`. The muted subtitle of each work is `PageWork.rowText` (lib `b73ce84`), for
     example "Artist" or "Artist · role from the release". The color of the dot is `PageWork.dot`, and the ring
     comes from `PageWork.hollow` (lib `b45bbe5`), with the same calls as a search row.
   - `works.claims` shows in a second section "Claims" after the list, only when it is not empty. The section
     note is `linkStateView(state: .claim).helpText`. Each claim row has the ring and the muted subtitle
     `PageWork.rowText`.
   - A conflict link shows nowhere. The lib puts it in no list. The app adds no rule.
   - Use `PageWork.imageUrl`. Delete the extra feed reads for the image when the work has an image URL.
   - Use the header of `FeedPageView` for these pages, as the release page does. Remove the Swift count of
     `headerMetadata` for `.artistPublisher` when the lib header gives the line.
8. The Library artist inputs in `Rainbrook/LibraryModel.swift` map `release.publishers`. Change them only when the
   compiler needs it.

## Choices

- Main session choice, open for the orchestrator: a tap on a state 4 name pushes the search page with the name.
  It does not change the tab.
- Main session choice, open for the orchestrator: the claims section heading is "Claims". The note is the lib help
  text of state 3.
- Main session choice, open for the orchestrator: the header line of states 2 and 3 uses `linkRowText` with the
  credit name as the role word. The lib has no function for a line that starts with a name.

## Checks

Mechanical:

1. A Core test of the marker function: one case for each state, and one case for a row with no state and a ring.
2. A Core test of the header line values: one case for each state, no state, and the `.search` route.
3. A Core test of the entity page: a `FeedPage` view of kind `.artistPublisher` from a JSON body with a state 1, a
   state 2, a claim and a conflict row. The listed works and the claims are correct, and the conflict GUID is in no
   list. Use the pattern of `Tests/RainbrookCoreTests/FeedPageTests.swift`.
4. A Core test: `SearchListRowTarget.search(query:)` gives `BrowserRoute.search(query:)`, and its `follow` is nil.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes. It builds the app with xtool.

Visual, by the main session on the simulator:

1. Dark and light shots of the artist publisher page with a state 1 row, a state 2 row and a claim section.
2. Dark and light shots of a release header artist line with its state.

## Rules For The Implementer

- Do not commit. Leave the change in the working tree. The main session reads the diff and commits.
- Write comments in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not change the lib pin, `Vendor/`, `.claude/` or the musicindex-lib checkout.
- `/tmp` is a RAM disk. Put build output in `.build/`. Delete your temporary files at the end.
- If the lib lacks a value that a place needs, stop and report it. Do not write the rule in Swift.
- After the gate, run `rm -rf xtool/Rainbrook.app && cp -a .build/operator-3ff3291/xtool/Rainbrook.app xtool/`.
- Report each changed file, the test names and the gate result.

## Review

Main session review, 2026-12-12:

- ChatGPT (`gpt-6.1-sol -e medium`) did the first change. The main session read the diff and made these corrections:
  - The muted type word is only for the claim marker. The other rows keep the type word color that they had.
  - The tile type word keeps the primary color, except for a claim.
  - The note of the "Claims" section uses the secondary color, as the footer of the track section does.
- Mechanical: `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed with 671 tests and 0 failures.
- Visual: the main session took the dark and light shots on the simulator. The publisher page used a mock body. In
  that body, one row has `role_agreement` "both", so the page shows one state 1 row, three state 2 rows and one
  claim. The live node gives no claim on a search row yet, because stophammer d44b07b is not deployed.
- Closed: a confirmed row on the publisher page showed the filled dot with no word after it. Lib `b73ce84` gives
  `PageWork.rowText`, and lib `62b1ace` joins two or more roles, for example "Artist · Label". The works rows show
  that text. The app adds no rule.
- Closed: the dot of a works row had the feed color for each role. Lib `b45bbe5` gives `PageWork.dot` and
  `PageWork.hollow`, and the works row uses them. The `links` list of a page with no works (`BrowserPages.swift`,
  the `headerKind` color) keeps the type color of the item, because it shows no link state (ADR 0143
  R-LINKSTATE-3 item 4).
- Operator choice, open: a tap on a header name with no feed GUID opens the search page in the current tab.
- Operator choice, open: the Library artist rows now show the type word next to the dot.
