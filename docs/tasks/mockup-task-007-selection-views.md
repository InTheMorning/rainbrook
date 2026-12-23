# Mockup task 007: Select, the selection bar, the More sheet and the messages with Undo

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15 to 24 and
  45 to 49. [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 59 to 65.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 5, second of two task packets.
- Depends on: mockup task 006 (`docs/tasks/mockup-task-006-selection-core.md` in commit `4873cdc`). It is in the working tree and has no commit. Do not
  change its files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The **More** sheet of this phase has **Play Next**, **Add to Queue**, **Add to Library**, **Remove from Library**
  and **Cancel**. Phase 6 adds **Download** and **Remove Download**. Phase 7 adds **Add to Playlist…** and the
  actions of a personal playlist.
- In the selection bar, **Download** and **Remove Download** always show and are not active until phase 6 (item 20).
- Phase 9 gives the page header. Until then, **More** is a button adjacent to **Play** on a release page and a
  playlist page. The message of a page action shows in one line below these two buttons (ADR 0040 item 63).
- **Artists** has no **Select** in this phase. Its rows are followed artists with no Library item, so no action of
  the bar applies to them.
- When a selection adds tracks, the first selected row shows the message.
- The swipe action and the context menu item **Remove from Library** of phase 4 go away. The **More** sheet and the
  selection replace them. The context menu and the leading swipe with **Play Next** and **Add to Queue** stay.

## Goal

A Library list and the **Tracks** of a page have **Select** and the selection bar. A release page, a playlist page
and each track row have **More**. Each change of ADR 0044 item 47 that this phase has shows its message with
**Undo** until the next action.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Selection, messages and rows | new | Rainbrook/Core/ListSelection.swift | Searched Rainbrook/Core on 2026-12-05. Task 006 makes this file, `ActionMessage.swift` and `LibraryTrackSource.swift` before this task. Use them. |
| Message row and clear | new | Rainbrook/ActionMessageViews.swift | Searched Rainbrook/ on 2026-12-05. The Live tab clears its message with two modifiers in `LiveView.swift`. Move them into one modifier, and make `LiveView` use it. Do not copy them. |
| Selection bar | new | Rainbrook/SelectionBar.swift | Searched Rainbrook/ on 2026-12-05. None exists. |
| More sheet | new | Rainbrook/MoreSheet.swift | Searched Rainbrook/ on 2026-12-05. None exists. |
| Player | extend | Rainbrook/RadioPlayer.swift | Add the list form of `playNext` and `addToQueue`, and `removeUpNext(ids:)`. |
| Library model | extend | Rainbrook/LibraryModel.swift | The changes give an `ActionMessage`, and **Undo** writes back the contents. |
| Library tab | extend | Rainbrook/LibraryView.swift | **Select**, the bar, the message rows and **More** on a track row. |
| Release and playlist page | extend | Rainbrook/BrowserPages.swift | **More**, the **Tracks** heading with **Select**, the Library state of a track row and the message line. |
| Live tab | extend | Rainbrook/LiveView.swift | It uses the new clear modifier. |

## Files to read

- ADR 0044 §The Library state, §Selection, §The More sheet and §The messages. ADR 0040 §The message of an action.
- Task 006 and its files. Each file in "Files to change". `Rainbrook/StationsSection.swift` (the message row of
  phase 3), `Rainbrook/ListControls.swift`, `Rainbrook/FollowsModel.swift` (`client`).

## Files to change

- New: `Rainbrook/ActionMessageViews.swift`, `Rainbrook/SelectionBar.swift`, `Rainbrook/MoreSheet.swift`
- Changed: `Rainbrook/RadioPlayer.swift`, `Rainbrook/LibraryModel.swift`, `Rainbrook/LibraryView.swift`,
  `Rainbrook/BrowserPages.swift`, `Rainbrook/LiveView.swift`, `Rainbrook/ListControls.swift`

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/` and in `Tests/`.
- `StationsSection.swift`, except a change of the message row to the new shared row view, if the shared view fits
  without a change of its behavior.

## Constraints

### The messages (ADR 0040 items 59 to 65, ADR 0044 items 47 to 49)

- One view shows a message row: the text and a button **Undo** at its end. It posts
  `AccessibilityNotification.Announcement` with the text when it shows.
- One modifier clears a message at the next action: `.simultaneousGesture(TapGesture())` on the list, and
  `.onDisappear`. `LiveView` uses it in place of its two modifiers. A scroll does not clear the message.
- **Undo** uses the message that the button captured, not the current state. For `.library(before:)` it writes back
  the contents. For `.queue(ids:)` it calls `removeUpNext(ids:)`. Then the message goes.
- A list with a message shows its rows from `ActionRows.rows(before:after:message:)`. The view keeps the shown rows
  from before the change with the message.
- A new action while a message shows replaces the message.

### Select and the selection bar (ADR 0044 items 17 to 24)

- **Select** is in the title row of **Releases** and **Tracks**, adjacent to the controls of `ListControls`, and in the
  heading row **Tracks** of a release page and a playlist page.
- In the selection, each row shows a check circle, and a tap on a row selects it or clears it. A row that cannot
  play is gray and cannot be selected. The place of **Select** shows `ListSelection.toggleAllTitle`.
- The bar shows **Done**, the count of `ActionMessageText.count`, and four icon buttons in this sequence: **Add to
  Library**, **Download**, **Remove Download** and **Remove from Library**. The last icon is red. Each icon always
  shows, has its name for VoiceOver, and has a touch target of 44 points. An icon that does not apply is not active.
- In a Library list, **Add to Library** is not in the bar (item 21). The bar keeps its size.
- **Add to Library** is active when a selected item is not in the Library. **Remove from Library** is active when a
  selected item is in the Library.
- After an action, the selection ends (item 24).
- When **Remove from Library** removes more than one row, the first selected row shows one message, for example
  `Removed 3 tracks from the Library.` The other rows leave (ADR 0040 item 61).

### The More sheet (ADR 0044 items 45 and 46)

- **More** on a release page, a playlist page and each track row opens a confirmation dialog with the name of the
  item as its title, and the actions of §Operator choices in the sequence of item 45. **Remove from Library** has
  the destructive role. **Cancel** has the cancel role.
- For a list, **Play Next** and **Add to Queue** take each track that can play, in the list sequence.
- **Add to Library** of a release page adds the release with `LibraryRelease.init?(feedGuid:context:)`. Of a track of
  a release page, it adds the track with `LibraryTrack(item:release:)`. Of a playlist page or a playlist track, it
  uses `LibraryTrackSource.tracks` with `FollowsModel.client`. If the read fails, the message line shows
  "musicindex is not available", with no **Undo**, and nothing changes.
- An action of a row shows its message in that row after the sheet closes. An action of the page shows its message in
  the line below **Play** and **More**.

### The Library state (ADR 0044 items 15 and 16)

- A track row of a page shows the state **In Library** when the track is in the Library, with the icon of phase 4.
- On a release page, **In Library** becomes a button that opens the **More** sheet of the release.

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. A search of `Rainbrook/LibraryView.swift` for `swipeActions` gives no result.
2. A search of `Rainbrook/LiveView.swift` for `simultaneousGesture` gives no result. The shared modifier has it.
3. A search of `Rainbrook/` for `Text("Undo")` and `Button("Undo")` gives one result, in `ActionMessageViews.swift`.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. In **Tracks**, tap **Select**, select two tracks and tap **Remove from Library**. The first row shows `Removed 2
   tracks from the Library.` with **Undo**. The second row leaves. Tap **Undo**. The two tracks come back.
2. The selection bar keeps its size when the selection changes. **Download** and **Remove Download** are gray.
3. On a release page, tap **More**, then **Add to Library**. The line below **Play** and **More** shows `Added
   "TITLE" to the Library.` Tap another control. The line goes.
4. On a playlist page, tap **More** on a track, then **Add to Library**. The row shows the message. The track is in
   **Tracks** of the Library with the date of its release.
5. Tap **More** on a track, then **Play Next**. The row shows `"TITLE" plays next.` Tap **Undo**. The track leaves
   **Up Next**.
6. On a release in the Library, tap **In Library**. The **More** sheet opens.
7. With VoiceOver on, each message is read. Each icon of the bar reads its name.

## Escalation

Stop and report, with no further change, in these conditions:

- Task 006 is not in the working tree, or its API is different from its packet.
- A confirmation dialog cannot show the actions in the sequence of item 45.
- The row of a message cannot keep its place in a tile list.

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
