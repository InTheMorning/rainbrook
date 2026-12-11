# Browse task 002: The browse tabs of Search

- Decision: [ADR 0050](../adr/0050-the-browse-tabs-of-search.md) items 1 to 15, 18, 19 and 21 to 30.
- Mockup: `/home/citizen/build/musicindex-research/research_notes/client-apps/screenshots/browse-tabs/2-iphone.png`.
- Previous packet: [browse task 001](browse-task-001-core-and-artist-name-page.md) gives the model in
  `Rainbrook/Core/SearchBrowse.swift` and the runner.

## Goal

While the search text is empty, Search shows the browse tabs **Releases** and **Artists**. **Artists** has the sort
menu, the letter headings and the letter rail.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Browse model | reuse | Rainbrook/Core/SearchBrowse.swift | It gives the tabs, the sort entries, the sections and the rail letters. |
| List runner | reuse | Rainbrook/Core/SearchListRunner.swift | It runs `RecentFeedsList` and `ArtistBrowseList`. |
| Segmented control | reuse | Rainbrook/SegmentedControl.swift | ADR 0041 items 7 to 9. |
| Sort menu | extend | Rainbrook/SearchView.swift | `SearchSortMenu` takes its entries, so the results and **Artists** use one menu. |
| Row label | reuse | Rainbrook/ListControls.swift | `ReleaseRowLabel` shows the cover, the dot and the second line. |
| Browse screen | new | Rainbrook/SearchBrowseView.swift | Searched `Rainbrook/`. The start page is a part of `SearchView.swift`, and it moves to this file. |
| Letter rail | new | Rainbrook/LetterRailView.swift | Searched `Rainbrook/` and musicindex-lib. No view selects a letter. |

## Files to read

- `/home/citizen/.agents/skills/asd-ste100/SKILL.md` for each comment.
- ADR 0050, the mockup and the files of the table.
- `/home/citizen/.local/share/aiwrap/claude/skills/swiftui-specialist/references/foreach.md` and `structure.md`.

## Files to change

- New: `Rainbrook/SearchBrowseView.swift` and `Rainbrook/LetterRailView.swift`.
- `Rainbrook/SearchView.swift`.
- `Rainbrook/Core/SearchBrowse.swift` and its tests, only for a defect. Report the defect.

Do not change a document, `Vendor/`, `scripts/` or musicindex-lib. Do not commit.

## What to build

### 1. The lists stay in the view tree

- Search holds the browse view and the results in one `ZStack`. With a search text, the browse view stays in the tree
  with `opacity(0)`, `allowsHitTesting(false)` and `accessibilityHidden(true)`. The two browse lists do the same in
  the browse view. Thus each list keeps its sort and its scroll position (item 5).
- The results list shows only with a search text. Its behavior does not change.
- **Artists** makes its runner and its first request when the person selects it the first time. Then it stays.
- The runners live while Search lives. They get `.appPaused` and `.appResumed`, as `recentRunner` does now.

### 2. The controls

- With an empty text, the segmented control below the field has the browse tabs. With a text, it has the result
  scopes of now. The two controls have the same position and padding.
- The toolbar has one sort menu. With a text, it has the five entries of now. With an empty text, it has the entries
  of `SearchBrowse.sortMenu`, and it does not show when the array is empty. An entry sends `.sort` to the runner.

### 3. Releases

- It has the rows of the start page of now, with no section heading (item 13).
- When one of the last 20 rows appears, call `reachedEnd(of:)`. Show the progress row and a failure text at the end of
  the rows when rows show. With no rows, show them at the start. The person does not tap to continue.

### 4. Artists

- Each section of `view.sections` is a `Section`. Its heading is the letter, with the trait `isHeader`.
- A row is a `NavigationLink(value: row.target.route)` with `ReleaseRowLabel`. The second line is `row.subtitle`, the
  color is `ColorTokens.entity(row.dot)`, and `hollowDot` is `row.hollow`. The type dot shows. The row has no follow
  button, as in the mockup.
- When one of the last 20 rows appears and `canLoadMore` is true, send `.loadMore`. When one of the first 20 rows
  appears and `canLoadEarlier` is true, send `.loadEarlier`. The states `.loading` and `.failed` show at their end of
  the list.
- After earlier rows come, the first visible row keeps its position on the screen. `scrollTo` of a `List` is exact only
  for the anchors `.top`, `.center` and `.bottom`. Thus scroll the row to `.top`, and then correct the `contentOffset`
  of the scroll view with the measured position of the row. Do not animate this scroll. A scroll of the person stops
  the correction.
- When `view.jump` has a number that the list did not use, scroll one time to `rowId`. The letter heading of that row
  stays visible above it. Do not animate.
- The position of the rows comes from a geometry reader in the background of each row, with global frames. A named
  coordinate space of the `List` does not operate in its rows. Keep the positions in a
  reference type that does not cause a view update. Write to the state only when the first visible letter changes.

### 5. The letter rail

- It shows when `SearchBrowse.showsRail` is true and the list has a row or a jump is open.
- It is at the right edge of the list area, from the top of the area to the mini player. Its width is a minimum of 28
  points. The list has a trailing space of the same width, so the rail does not cover a row.
- It shows `LetterRail.shown(limit:)`, with a limit from its height and 14 points for each letter. The font has a
  fixed size of 11 points, because the rail has no more space at a large text size.
- The letter of the first visible row has a filled capsule in the accent color. During a drag, the capsule shows the
  selected letter.
- `DragGesture(minimumDistance: 0)` gives a tap and a drag. `LetterRail.letter(at:)` gives the letter. The rail sends
  `.jump` 120 milliseconds after the last change, so a quick drag does not send a request for each letter. Use
  `sensoryFeedback(.selection, trigger:)`.
- A second tap on the same letter sends a second jump.
- It is one accessibility element with the label "Letter" and the value `LetterRail.spoken(rail.value)`.
  `accessibilityAdjustableAction` uses `LetterRail.step` and sends the jump with no delay.

## Acceptance criteria

Mechanical:

1. `swift test` passes.
2. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes with no new warning.

Visual: the visual checks of ADR 0050. The main session does them on the simulator, then the operator does them.
