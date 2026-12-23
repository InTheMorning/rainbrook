# Mockup task 013: The Search tab with the scopes, the field list and the notes

- Decision: [ADR 0042](../adr/0042-search-reads-the-shared-query-text.md) items 5 to 15.
  [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md) items 7 to 9 (the segmented
  control). [ADR 0043](../adr/0043-the-on-screen-keyboard-closes-as-in-system-apps.md) (the keyboard).
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 8, second of two task packets.
- Depends on: mockup task 012 (`docs/tasks/mockup-task-012-search-core.md` in commit `4873cdc`). It is in the working tree and has no commit. Use its
  API. Change its files only where §Files to change names them.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The choices of mockup task 012 (`docs/tasks/mockup-task-012-search-core.md` in commit `4873cdc`) §Operator choices apply.
- The app has iOS 17 as its minimum. A `TextField` of iOS 17 gives no cursor. So the field list reads the cursor at
  the end of the text. A row edits the range that the crate gives for that cursor.
- The Search tab has its own field at the top of the screen, in place of `.searchable`. The field list is a panel
  between the results and the keyboard (`.safeAreaInset(edge: .bottom)`), so its rows are above the keyboard (item
  12). It shows while the field has focus.
- The start page of Search is the list **Releases** of `GET /v1/feeds/recent` (item 7 and musicindex ADR 0107
  R-SITE-3 item 1). It has no scope bar, as musicindex ADR 0107 R-SITE-3 item 5 gives, and no live section.
- Search runs 500 ms after the last change of the text, as now. It runs at once after the Search key or a tap on
  an example query.
- The sort menu is a new menu in the Search view. `ListControls` has the view icons, and a result has no view icons
  (item 10).

## Goal

The Search tab reads the query text of musicindex.org. The listener types a query with the aid of the field list.
The listener selects a scope with its count, sorts the rows and reads the note of a query that sends nothing. Before a query, the
tab shows the recent releases.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Search results, counts, notes and field list | reuse | Rainbrook/Core/BrowserSearch.swift | Task 012 gives them. |
| Field list in Core | new | Rainbrook/Core/SearchFields.swift | Searched Rainbrook/Core on 2026-12-05. Task 012 makes this file before this task. Use it. |
| Node capabilities | new | Rainbrook/Core/NodeCapabilities.swift | Searched Rainbrook/Core on 2026-12-05. Task 012 makes this file before this task. The view reads it one time for each launch of the tab. |
| Recent releases route | extend | Rainbrook/Core/MusicIndexAPI.swift | `recentFeeds` gets an optional `artistKey`. With `nil`, the route sends no `artist_key`. `LiveTab` keeps its call. |
| Segmented control | extend | Rainbrook/SegmentedControl.swift | An optional name for VoiceOver for each segment (musicindex ADR 0118 R-QUERY-9 item 4). The other users keep their look. |
| Search view | extend | Rainbrook/SearchView.swift | The field, the scopes, the rows, the notes, the sort and the start page. |
| Field list panel | new | Rainbrook/SearchFieldPanel.swift | Searched Rainbrook/ on 2026-12-05. No view shows rows above the keyboard. |
| Result row | reuse | Rainbrook/SearchView.swift | `BrowserResultRow` stays. |
| Keyboard | reuse | Rainbrook/KeyboardDismissal.swift | The Search screen applies `.keyboardDismissal(.screen)`. |

## Files to read

- ADR 0042, ADR 0041 items 7 to 9, ADR 0043.
- Task 012 and its files. Each file in "Files to change". `Rainbrook/ListControls.swift` (the pattern of the sort
  menu). `Rainbrook/Core/LiveTab.swift` (the caller of `recentFeeds`).
- `~/build/musicindex/search.html`: the field list, the scope bar and the notes. Copy its structure where this file
  gives no other rule.

## Files to change

- New: `Rainbrook/SearchFieldPanel.swift`
- Changed: `Rainbrook/SearchView.swift`, `Rainbrook/SegmentedControl.swift`, `Rainbrook/Core/MusicIndexAPI.swift`,
  `Rainbrook/Core/LiveTab.swift` (only the call of `recentFeeds`), `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`

## Do not touch

- All documents, `project.pbxproj`, `BrowserSearch.swift`, `SearchFields.swift` and `NodeCapabilities.swift`.
- The look of the Library and Playlists segments.

## Constraints

### The field and the field list (items 11 to 13 and 15)

- One `TextField` with the placeholder "Search", `.submitLabel(.search)`, no automatic capitals and no automatic
  correction. A clear button shows when the text is not empty.
- While the field has focus, the panel shows the rows of `SearchFields` for the text and its end. A field row shows
  its token, its values text and its description. A value row shows the value word and its description. A name row
  shows the name. Each row is a button for VoiceOver, with the text of the row as its name.
- A tap on a row applies it to the text, keeps the focus and moves the cursor to the end.
- With an empty text, the panel shows the example queries. A tap on an example query puts it in the field, runs it at
  once and removes the focus.
- The Search key runs the search at once and removes the focus. The panel closes when the field loses focus.
- The error of the field list shows below the rows, in the secondary color.

### The scopes and the rows (items 5 to 10)

- With a query, `SegmentedControl` shows the five scopes. A title has the count when `countText` gives one, for
  example "Releases 20+". The name for VoiceOver is `countLabel`.
- **All** shows a section for each entity with rows, a maximum of 5 rows each. The other scopes show their rows.
- With a query, the toolbar has the sort menu with **Relevance**, **A to Z**, **Z to A**, **Newest** and **Oldest**,
  with a check on the selected sort. The rows have no view icons.
- A note shows its title and its text at the top of the list. The view adds no other words.
- A result with no rows and no note shows "No results for QUERY." and the example queries. A tap on one runs it.
- "musicindex is not available" stays for a read error.

### The start page (item 7)

- With an empty text, the list shows the section **Releases** with the rows of `GET /v1/feeds/recent`, one page. A row
  opens the release page. No scope bar and no live row show.

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests`: `recentFeeds(artistKey: nil)` gives `/v1/feeds/recent` with no `artist_key`.
2. A search of `Rainbrook/SearchView.swift` for `searchable`, `liveRows` and `Live` gives no result.
3. A search of `Rainbrook/` for `BrowserSearch.Kind` gives no result.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Open Search. **Releases** shows the recent releases. No scope bar and no **Live now** show.
2. Tap the field. The example queries show above the keyboard. Tap one. It runs, and the keyboard closes.
3. Type `artist:` and select a name from the list. Type ` kind:` and select `single`. Tap Search. Compare the scopes,
   the counts and the rows with musicindex.org for the same text.
4. Type `is:downloaded`. The note of musicindex ADR 0049 R-QUERY-2 shows.
5. With VoiceOver on, a scope reads its count, for example "Releases, 20 or more results".
6. Select **A to Z** in the sort menu. The rows of the scope sort by name.

## Escalation

Stop and report, with no further change, in these conditions:

- Task 012 is not in the working tree, or its API is different from its packet.
- The field cannot keep its focus after a tap on a row of the panel.
- The keyboard check of `scripts/check.sh` fails for the new field and `.keyboardDismissal` does not correct it.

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
