# Mockup task 011: Personal, the personal playlist page, Add to Playlist… and the drag handle

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 19 to 22,
  35, 37, 39 to 49. [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md) items 7 to 9
  (the segmented control). [ADR 0034](../adr/0034-the-playback-queue.md) §The shared interface rules (the left drag
  handle).
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 7, second of two task packets.
- Depends on: mockup task 010 (`docs/tasks/mockup-task-010-personal-playlist-core.md` in commit `4873cdc`). It is in the working tree and has no
  commit. Do not change its files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The choices of mockup task 010 (`docs/tasks/mockup-task-010-personal-playlist-core.md` in commit `4873cdc`) §Operator choices apply.
- Phase 9 gives the page header of ADR 0040 item 31. Until then, the personal playlist page has the title of the
  playlist and the line **Personal playlist**. **Play** and **More** follow, as on the release page of phase 5.
- **Delete Playlist** closes the page. The message shows in the row of the playlist in **Personal**. **Undo** writes
  back the playlist and opens its page again (item 49).
- A track row of a personal playlist has **More** with **Play Next**, **Add to Queue**, **Add to Playlist…**,
  **Remove from Playlist** and **Cancel**. Item 45 gives the Library actions only to a release, a track of a release
  and a track of a public playlist.
- The selection bar of a personal playlist page has the icons of item 19. The red icon is **Remove from Playlist**
  (item 22).
- The drag code of **Up Next** moves into one shared row. **Up Next** keeps its VoiceOver adjustable action
  (ADR 0034). A personal playlist row has the named actions **Move Up** and **Move Down** (item 43).
- **Personal** has the row **New Playlist** at its top.

## Goal

The Playlists tab has **Public** and **Personal**. The listener makes a playlist, adds tracks with **Add to
Playlist…**, plays it, moves its tracks with the drag handle, removes tracks and deletes it. Each change shows its
message with **Undo**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Playlists, store and texts | new | Rainbrook/Core/PersonalPlaylists.swift | Searched Rainbrook/Core on 2026-12-05. Task 010 makes this file before this task. Use it. |
| Playlist model | new | Rainbrook/PersonalPlaylistsModel.swift | Searched Rainbrook/ on 2026-12-05. `LibraryModel` holds the Library. Use its pattern: `contents`, `change` that gives an `ActionMessage`, `restore` and the save error. |
| Drag handle row | new | Rainbrook/ReorderRow.swift | Searched Rainbrook/ on 2026-12-05. `UpNextRow` and `QueueDropDelegate` in `QueueView.swift` are private to **Up Next**. Move them into this file as a generic row. `QueueView` uses it. Do not copy them. |
| Queue screen | extend | Rainbrook/QueueView.swift | **Up Next** uses the shared row with no change of behavior. |
| Playlist sheets | new | Rainbrook/PlaylistSheets.swift | Searched Rainbrook/ on 2026-12-05. `StationEditorView` is a sheet for a station with its own fields. These sheets have one name field and a list of playlists. |
| Personal playlist page | new | Rainbrook/PersonalPlaylistPage.swift | Searched Rainbrook/ on 2026-12-05. `BrowserPage` reads a page from the API. This page reads the store on the phone. It uses `PagePlaybackActions`, `ActionMessageRow`, `SelectionBar` and `MoreSheet`. |
| Page routes | extend | Rainbrook/BrowserPages.swift | `BrowserDestinations` opens the personal playlist page. **More** of a page and of a track row gets **Add to Playlist…**. Make `PagePlaybackActions` internal to use it on the new page. |
| Playlists tab | extend | Rainbrook/PlaylistsView.swift | The segmented control, **Personal** and the message of **Delete Playlist**. |
| More sheet | extend | Rainbrook/MoreSheet.swift | **Add to Playlist…**, **Delete Playlist** and **Remove from Playlist**. |
| Selection bar | extend | Rainbrook/SelectionBar.swift | The red icon **Remove from Playlist**. |
| Message views | extend | Rainbrook/ActionMessageViews.swift | `undoAction` handles `.playlists`. |
| Library tab | extend | Rainbrook/LibraryView.swift | **Add to Playlist…** in **More** of a track row. |
| Root | extend | Rainbrook/RootView.swift | Gives the playlist model to the views, and the `path` of the Playlists tab to `PlaylistsView`. |

## Files to read

- ADR 0044 §Selection, §The Playlists tab, §Personal playlists, §The More sheet and §The messages.
- Task 010 and its files. Each file in "Files to change". `Rainbrook/LibraryModel.swift`,
  `Rainbrook/LibraryActions.swift`, `Rainbrook/SegmentedControl.swift`, `Rainbrook/StationEditorView.swift`.

## Files to change

- New: `Rainbrook/PersonalPlaylistsModel.swift`, `Rainbrook/ReorderRow.swift`, `Rainbrook/PlaylistSheets.swift`,
  `Rainbrook/PersonalPlaylistPage.swift`
- Changed: `Rainbrook/QueueView.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/PlaylistsView.swift`,
  `Rainbrook/MoreSheet.swift`, `Rainbrook/SelectionBar.swift`, `Rainbrook/ActionMessageViews.swift`,
  `Rainbrook/LibraryView.swift`, `Rainbrook/RootView.swift`

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/` and in `Tests/`.
- The behavior of **Up Next**: the left handle, the drop line, the adjustable action and the delete.

## Constraints

### The Playlists tab (items 35 and 37)

- The title row keeps **Playlists**, the sort menu and the view icons. Below it, `SegmentedControl` has **Public**
  and **Personal**. The sort and the view are those of the shown list (`ListID.publicPlaylists` or
  `ListID.personalPlaylists`).
- **Personal** shows **New Playlist**, then the rows of `LibraryLists.personal` with `LibraryListSections`. A row
  shows the name and the count of tracks, and opens the page. The footer is "Your own playlists. They stay on this
  iPhone. Use More on a track or a list to add tracks."
- The segment of **Public** keeps its rows and its footer of phase 4.

### The sheets (items 39 and 40)

- **New Playlist** opens a sheet with **Cancel**, the title **New Playlist** and **Create**. It has one field
  **Name**. **Create** is not active while the trimmed name is empty. **Create** makes the playlist, closes the sheet
  and shows `Created "PLAYLIST".` with **Undo**.
- **Add to Playlist…** opens a sheet with **New Playlist**, then each personal playlist. A tap on a playlist adds the
  tracks at its end and closes the sheet. The view then shows `Added NAME to "PLAYLIST".` **New Playlist** in this sheet opens the
  name sheet. **Create** makes a playlist that starts with the tracks, and shows `Created "PLAYLIST".`
- The message shows where the action started: the row of the track, or the line below **Play** and **More**.

### The personal playlist page (items 41 to 44)

- `BrowserRoute.personalPlaylist` opens `PersonalPlaylistPage`. A playlist that is not in the store shows "This
  playlist was deleted." and no action.
- **Play** makes the entries the context with `playContext`, with the name of the playlist as its title. A tap on a
  row plays from that entry.
- **More** of the page: **Play Next**, **Add to Queue**, **Add to Playlist…**, **Delete Playlist** and **Cancel**.
- The heading row **Tracks** has **Select**. The selection bar acts on the selected entries. **Add to Library**,
  **Download** and **Remove Download** use `libraryActionMessage`. **Remove from Playlist** removes the entries.
- With two entries or more, each row has the drag handle of `ReorderRow` at its left side, and the VoiceOver actions
  **Move Up** and **Move Down**. A move shows `Moved "TRACK" to position N.` in the row of the track, with **Undo**.
- Each change uses `PersonalPlaylistsModel.change`, which gives the message with `.playlists(before:reopen:)`. The
  rows use `ActionRows.rows` with the entry IDs.

### The More sheet and the bar (items 19 to 22, 45 and 46)

- `MoreAction` gets `addToPlaylist`, `deletePlaylist` and `removeFromPlaylist`. The sheet shows the actions in the
  sequence of item 45. **Delete Playlist** and **Remove from Playlist** have the destructive role.
- **Add to Playlist…** is in **More** of a release page, a public playlist page, a personal playlist page and each
  track row. For a playlist page, the tracks come from `LibraryTrackSource` as for **Add to Library**.
- `SelectionBar` gets a parameter for the red icon: **Remove from Library** with `trash`, or **Remove from
  Playlist** with `minus.circle`. The bar keeps its size and its sequence.

### Undo (item 49)

- `undoAction` writes back the playlists for `.playlists(before:reopen:)`.
- When **Delete Playlist** closes the page, `PersonalPlaylistsModel` keeps the message. **Personal** shows it in the
  row of the deleted playlist, with the rows before the change. **Undo** writes back the playlists and appends
  `.personalPlaylist` with `reopen` to the `path` of the Playlists tab. The message goes at the next action, as each
  message.

### The switches of task 010

- Task 010 added `.playlists` and `.personalPlaylist`. Complete the switch in `ActionMessageViews.swift` near line 70
  and the two switches in `BrowserPages.swift` near lines 87 and 303.

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. A search of `Rainbrook/QueueView.swift` for `DropDelegate` and `onDrag` gives no result. `ReorderRow.swift` has
   them.
2. A search of `Rainbrook/` for `"Move Up"` and `"Move Down"` gives results only in `ReorderRow.swift` or
   `PersonalPlaylistPage.swift`.
3. A search of `Rainbrook/` for `playlists.change(` gives no result outside `PersonalPlaylistPage.swift`,
   `PlaylistSheets.swift` and `PlaylistsView.swift`.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Playlists › **Personal** › **New Playlist**. **Create** is gray while the name is empty. Type "Night" and tap
   **Create**. The row shows `Created "Night".` with **Undo**.
2. On a release page, tap **More** on a track, then **Add to Playlist…**, then **Night**. The row shows `Added
   "TITLE" to "Night".`
3. Add the same track again. **Night** has two rows of the track.
4. On the page of **Night**, drag the handle of the second row to the top. The row shows `Moved "TITLE" to position
   1.` Tap **Undo**. The rows go back.
5. With VoiceOver on, a row of **Night** has **Move Up** and **Move Down**. In **Up Next**, a swipe up or down still
   moves a row.
6. Tap **More** on the page, then **Delete Playlist**. The page closes, and **Personal** shows `Deleted "Night".`
   Tap **Undo**. The page opens again with its tracks.
7. Tap **Select** on the page. The red icon of the bar reads **Remove from Playlist**.

## Escalation

Stop and report, with no further change, in these conditions:

- Task 010 is not in the working tree, or its API is different from its packet.
- The shared row cannot keep the behavior of **Up Next**.
- `PlaylistsView` cannot get the `path` of its tab without a change of `BrowserTabRoot` other than one binding.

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
