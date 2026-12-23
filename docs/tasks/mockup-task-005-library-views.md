# Mockup task 005: The Library tab, the Playlists tab with Public and Add to Library

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 1 to 16 and 35
  to 37. [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md) items 7 to 9 and 12.
  [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 1.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 4, second of two task packets.
- Depends on: mockup task 004 (`docs/tasks/mockup-task-004-library-core.md` in commit `4873cdc`). It is in the working tree and has no commit. Do not
  change its files, except where §Files to change names them.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05. The plan records them in §Phase order.

- The **Playlists** tab comes in this task, with **Public** only. Without it, the followed playlists and curators
  have no place when the Library changes. Phase 7 adds **Personal** and the segmented control of item 35.
- **Artists** shows each followed artist in one list, with **Following**. The groups of item 5 and the artists of
  the Library items wait for a musicindex-lib commit (musicindex ADR 0117 R-CORE-1). A Library item keeps no artist
  key, so a tap on its artist cannot open a page.
- **Public** shows the followed curators as plain rows, then **Other playlists** with each followed playlist. The
  curator details of item 36 and the test for a confirmed curator wait for the same musicindex-lib commit.
- A followed item keeps no date. **Newest** and **Oldest** of **Artists** and **Public** keep the sequence of the
  follows file (item 11: a row with no date is last).
- The only Library state in this task is **In Library**. Phase 6 adds the download states.
- Phase 5 adds the **More** sheet and the selection. Until then, a release row and a track row of the Library have
  the swipe action **Remove from Library**. On the release page, **In Library** is a label with no action.
- The tile does not show the hollow dot of item 13, because **Artists** has no inferred artist yet.

## Goal

The Library tab shows **Artists**, **Releases** and **Tracks** with the segmented control, the sort menu and the view
icons. A release page has **Add to Library**. A track of the Library plays with the **Tracks** list as its context.
The new **Playlists** tab shows **Public**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library store and sort | reuse | Rainbrook/Core/LibraryStore.swift | From task 004. |
| List sort and preferences | reuse | Rainbrook/Core/ListSort.swift | From task 004. Also `ListPreferences.swift`. |
| Release context | extend | Rainbrook/Core/BrowserContext.swift | It keeps the release fields that a Library release needs. |
| Release type word | extend | Rainbrook/Core/BrowserSearch.swift | Move the word of a release kind into one Core function. Search and the Library use it. Do not copy it. |
| Color tokens | extend | Rainbrook/Core/ColorTokens.swift | Add the type colors and the type dot size. |
| Library rows | new | Rainbrook/Core/LibraryLists.swift | Searched Rainbrook/Core and ~/build/musicindex-lib on 2026-12-05. No row model for a Library list exists. |
| Tabs | extend | Rainbrook/Core/BrowserTabs.swift | Add **Playlists**. |
| Segmented control | new | Rainbrook/SegmentedControl.swift | Searched Rainbrook/ on 2026-12-05. None exists. ADR 0041 item 8 forbids `Picker` with `.segmented`. |
| List controls | new | Rainbrook/ListControls.swift | Searched Rainbrook/ on 2026-12-05. None exists. The sort menu and the view icons of item 10. |
| Library model | new | Rainbrook/LibraryModel.swift | Searched Rainbrook/ on 2026-12-05. Use the pattern of `FollowsModel`: one `ObservableObject` in the environment. |
| Library tab | extend | Rainbrook/LibraryView.swift | It gets the segments. The follow sections leave it. |
| Playlists tab | new | Rainbrook/PlaylistsView.swift | Searched Rainbrook/ on 2026-12-05. Move the playlist and curator follow rows from `LibraryView`. Do not copy them. |
| Release page | extend | Rainbrook/BrowserPages.swift | It gets the Library row. |
| Root view | extend | Rainbrook/RootView.swift | It gets the fourth tab and the Library model. |
| Artwork | reuse | Rainbrook/BrowserPages.swift | `BrowserArtwork`. |
| Token color | reuse | Rainbrook/TokenColor.swift | `Color(token:)`. |
| Play time text | reuse | Rainbrook/Core/PlayTimeText.swift | The duration of a track row. |

## Files to read

- ADR 0044 §The Library, §The list controls, §The Library state and §The Playlists tab. ADR 0041 items 7 to 9 and
  12. ADR 0040 §The tabs.
- Task 004 and its files. Each file in "Files to change".
- `Rainbrook/FollowsModel.swift`, `Rainbrook/RadioPlayer.swift` (`playContext`), `Rainbrook/TokenColor.swift`,
  `Rainbrook/Core/BrowserRoute.swift`, `Rainbrook/SearchView.swift` (the use of `typeWord`),
  `Tests/RainbrookCoreTests/BrowserContextTests.swift`, `Tests/RainbrookCoreTests/BrowserSearchTests.swift`.

## Files to change

- New: `Rainbrook/Core/LibraryLists.swift`, `Rainbrook/SegmentedControl.swift`, `Rainbrook/ListControls.swift`,
  `Rainbrook/LibraryModel.swift`, `Rainbrook/PlaylistsView.swift`, `Tests/RainbrookCoreTests/LibraryListsTests.swift`
- Changed: `Rainbrook/Core/BrowserContext.swift`, `Rainbrook/Core/BrowserSearch.swift`,
  `Rainbrook/Core/BrowserTabs.swift`, `Rainbrook/Core/ColorTokens.swift`, `Rainbrook/Core/LibraryStore.swift` (only
  to add the init of a release from a context), `Rainbrook/LibraryView.swift`, `Rainbrook/BrowserPages.swift`,
  `Rainbrook/RootView.swift` and the tests of each changed Core file.

## Do not touch

- All documents, `project.pbxproj`, `SearchView.swift` except the call of the moved type word function,
  `LiveView.swift`, `PlayerView.swift` and `SettingsView.swift`.
- The stored format of the follows file and of the Library file of task 004.
- The search order and `BrowserSearch.sortKey` (phase 8 deletes it).

## Constraints

### Core

- `ReleaseTypeWord.word(releaseKind:)` gives "Album", "EP", "Single" and else "Release", as `BrowserSearch` gives
  them now. `BrowserSearch` calls it. Its tests stay green.
- `BrowserContext` keeps the release fields of an album: the title, the release artist, the type word, the release
  date and the artwork URL, as one `Equatable` value. `FeedResponse.releaseDate` is in seconds since 1970.
- `LibraryRelease.init?(feedGuid:context:)` gives nil for a playlist context and for a context with no row that can
  play. The tracks are the rows that can play, in feed sequence.
- `LibraryLists` gives the rows of each list as `ListSortable` values:
  - A release row: the release, with `sortDate` the release date.
  - A track row: the track, with `sortDate` the release date of its release (item 11).
  - An artist row: a followed artist (`artistName` or `artistPublisher`) with no date.
  - A public row: a followed curator or a followed playlist with no date. Curators come first, then the playlists
    under **Other playlists**. Each part has the sort of the list.
- `ColorTokens` gets `entity.*.feed`, `track`, `playlist`, `artist` and `curator` as `Pair` values and
  `shape.type-dot.size-px`. `ColorTokensTests` compares them with `tokens.json`.
- `BrowserTabs.Tab` gets `playlists` between `library` and `search` (ADR 0040 item 1).

### The segmented control (ADR 0041 items 7 to 9)

- One view `SegmentedControl` with a binding to a selected value and a list of titles. Use it for the Library
  segments. Do not use `Picker` with `.segmented`.
- Use the values of `ColorTokens` and the segment sizes of item 7. A segment is 44 points high.
- The selected segment has the look of item 9: the gradient, the inner edge, the top line and the semibold label.
- VoiceOver reads each segment as a button with the selected trait on the selected segment.

### The list controls (ADR 0044 items 10 and 14)

- The title row of the Library tab and of the Playlists tab has the sort menu and the view icons **Rows** and
  **Tiles**, from `ListControls`. The menu shows the sorts of the list in the sequence of the table of task 004, with
  a check mark on the current sort. Each icon has its name for VoiceOver and a touch target of 44 points.
- The sort and the view of each list come from `ListPreferences` and go back to it at each change.
- In **A to Z** and **Z to A**, the rows show the letter sections of `ListOrder.letterSections` (item 12).
- **Tiles** shows two columns (item 13). A tile has the artwork, the name, a type dot of the type color with the
  type word, and the date line. **Rows** shows one row for each item.

### The Library tab (ADR 0044 items 1 and 5 to 9)

- **Releases**: a row shows the artwork, the title, "TYPE · ARTIST" and the state **In Library**. A tap opens the
  release page.
- **Tracks**: a row shows the artwork, the title, "ARTIST · RELEASE", the state and the duration. A tap plays the
  track with `player.playContext`. The context is the shown **Tracks** list, in its shown sequence.
- **Artists**: a row shows the name and **Following**. A tap opens the artist page.
- The footers and the empty text are the texts of items 8 and 9, word for word.
- The state **In Library** is an icon with the label "In Library" for VoiceOver. Color is not the only sign.
- A release row and a track row have the swipe action **Remove from Library**. A track row keeps **Play Next** and
  **Add to Queue** in its context menu.
- `LibraryModel` loads `LibraryStore.standard` once, keeps the contents, and writes each change. Put it in the
  environment from `RootView`, as `FollowsModel`.
- The station rows and the follow sections leave `LibraryView`. The stations are in the Live tab since task 003.

### The Playlists tab (ADR 0044 items 35 and 36)

- The title is **Playlists**, with the sort menu and the view icons of the **Public** list.
- The rows of `LibraryLists` for **Public**. A tap opens the curator page or the playlist page.
- The footer is "The curators and the public playlists that you follow."
- With no row: "Follow a curator or a playlist in Search."
- The tab has the **Settings** button of `BrowserTabRoot` and its own navigation stack. A second tap on the tab
  returns it to its root, as the other tabs.

### The release page (ADR 0044 item 16)

- Put the Library row after the **Follow** row of a release page. When the release is not in the Library, it is the
  button **Add to Library**. It is not active until the context loads, and not active when
  `LibraryRelease.init?(feedGuid:context:)` gives nil. A tap adds the release.
- When the release is in the Library, the row is the label **In Library** with its icon.

### All code

- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Each view with a text field uses the keyboard modifier of ADR 0043. `scripts/check.sh` checks it.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `LibraryListsTests`: the track rows of a Library with two releases have the release date of their release. With
   **Newest**, the tracks of the newer release come first.
2. `LibraryListsTests`: the public rows give the curators first, then the playlists, each part in the sort of the
   list.
3. `BrowserContextTests`: `LibraryRelease.init?(feedGuid:context:)` of an album with three rows, one with no audio,
   gives two tracks with the release fields of the feed. A playlist context gives nil.
4. `BrowserSearchTests` pass with the moved type word function. A test of `ReleaseTypeWord` gives the four words.
5. `ColorTokensTests` compares the type colors and the dot size with `tokens.json`.
6. A test of `BrowserTabs` gives the tabs **Live**, **Library**, **Playlists** and **Search** in that sequence.
7. A search of `Rainbrook/` for `pickerStyle(.segmented)` gives no result.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. The tab bar shows **Live**, **Library**, **Playlists** and **Search**.
2. The Library segments have the tray and the selected look of ADR 0041 items 7 and 9, in dark and light.
3. On a release page, tap **Add to Library**. The row changes to **In Library**. The release is in **Releases**, and
   its tracks are in **Tracks**.
4. Tap a track in **Tracks**. It plays, and **Next** plays the next track of the shown list.
5. Select **A to Z** in **Releases**. Letter sections show. Close the app and open it. The sort and the view stay.
6. Swipe **Remove from Library** on a track of a release. The release leaves **Releases**. Its other tracks stay in
   **Tracks**.
7. The Playlists tab shows the followed curators, then **Other playlists**.
8. With VoiceOver, each segment, each view icon and the state **In Library** read their names.

## Escalation

Stop and report, with no further change, in these conditions:

- Task 004 is not in the working tree, or its API is different from its packet.
- `BrowserContext` cannot keep the release fields without a change to the decoded form of `FeedResponse`.
- A view needs the artist key of a Library item.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
