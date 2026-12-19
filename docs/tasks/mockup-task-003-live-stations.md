# Mockup task 003: Stations move to the Live tab, with Delete Station and Undo

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 1 to 11 and 59 to 65.
  [ADR 0017](../archive/adr/0017-stations-with-alternate-stream.md) §The station list, as ADR 0040 changes it.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 3.
- Depends on: [mockup task 002](mockup-task-002-settings.md), committed as `dcdfa0b`.
- Operator choice, selected by Rainbrook, 2026-12-05 (plan §Phase order): the **Playlists** tab comes in phase 7,
  because no screen gives it content before then. This task keeps the tabs **Live**, **Library** and **Search**.
- Operator choice, selected by Rainbrook, 2026-12-05 (plan §Phase order): the station rows of `LibraryView` stay
  until phase 4 replaces the Library. The **Settings** button of the player screen stays until phase 9. The mini
  player does not change in this task.
- Operator choice, selected by Rainbrook, 2026-12-05: the delete of a station occurs in the store at once. The
  message row holds a copy of the station, its position and its selection. **Undo** puts them back. Thus the next
  action only removes the message, and a stored change never waits for a timer.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The **Stations** section moves from Settings to the Live tab, between **Starting soon** and **Recently live**. A
station can be deleted with the swipe or with **Delete Station** in the editor. After the delete, the row stays in
its place with the text `Deleted "NAME".` and an **Undo** button. The message stays until the next action of the listener. A change of
the selected station starts the relay client again.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Station store | extend | Rainbrook/Core/StationStore.swift | Add the delete with an undo record and the restore. |
| Station deletion and rows | new | Rainbrook/Core/StationList.swift | Searched Rainbrook/Core, ~/build/musicindex-lib and ~/build/HitIt for an undo record or an action message type on 2026-12-05. None exists. |
| Stations section | new | Rainbrook/StationsSection.swift | Searched Rainbrook/ on 2026-12-05. The rows are in SettingsView. Move them. Do not copy them. |
| Live tab | extend | Rainbrook/LiveView.swift | It gets the Stations section. |
| Station editor | extend | Rainbrook/StationEditorView.swift | It gets Delete Station. |
| Settings sheet | extend | Rainbrook/SettingsView.swift | The Stations section leaves it. |
| Root view | extend | Rainbrook/RootView.swift | It gives the player and the track info model to the Live tab. |
| Relay restart | reuse | Rainbrook/TrackInfoModel.swift | reloadSettings reads the event address of the selected station again. |
| Relay status text | reuse | Rainbrook/Core/RelayStatusText.swift | The footer of the section. |

## Files to read

- `docs/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md` §The tabs, §The Live tab and §The message of an
  action
- `docs/adr/0017-stations-with-alternate-stream.md` §The station list
- Each file in "Files to change"
- `Rainbrook/LibraryView.swift` (its station rows select and play a station), `Rainbrook/TrackInfoModel.swift`
  (`reloadSettings`), `Rainbrook/RadioPlayer.swift` (`playStationFromControls` and the stop function),
  `Rainbrook/Core/Station.swift`, `Rainbrook/Core/RelayStatusText.swift`, `Tests/RainbrookCoreTests/StationStoreTests.swift`

## Files to change

- New: `Rainbrook/Core/StationList.swift`, `Rainbrook/StationsSection.swift`,
  `Tests/RainbrookCoreTests/StationListTests.swift`
- Changed: `Rainbrook/Core/StationStore.swift`, `Rainbrook/LiveView.swift`, `Rainbrook/StationEditorView.swift`,
  `Rainbrook/SettingsView.swift`, `Rainbrook/RootView.swift`, `Tests/RainbrookCoreTests/StationStoreTests.swift`

## Do not touch

- All documents, `project.pbxproj`, `LibraryView.swift`, `PlayerView.swift` and `Rainbrook/Core/BrowserTabs.swift`.
- The stored format of the station list and of the selected station.
- The fields, the checks and the **Save** rule of the station editor.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0040 item 10: the record of a deleted station. Undo uses it.
public struct StationDeletion: Equatable, Sendable {
    public let station: Station
    /// The position of the station in the list before the delete.
    public let index: Int
    public let wasSelected: Bool
    /// ADR 0040 item 60, for example `Deleted "Night Drive".`
    public var message: String { get }
}

/// ADR 0040 item 60: a row of the Stations section.
public enum StationListRow: Equatable, Sendable {
    case station(Station)
    case deleted(StationDeletion)
}

public enum StationList {
    /// The stations, with the deleted row at its old position. A position after the end gives the last row.
    public static func rows(stations: [Station], pending: StationDeletion?) -> [StationListRow]
}

extension StationStore {
    /// Deletes the station and returns its record. An unknown id gives nil and changes nothing.
    public func deleteForUndo(id: UUID) -> StationDeletion?
    /// ADR 0040 item 10: puts the station back at its position, or at the end if the list is shorter.
    /// If the station was selected, it is selected again. A station with the same id that exists changes nothing.
    public func restore(_ deletion: StationDeletion)
}
```

## Constraints

### The Live tab (ADR 0040 items 5 to 8)

- The sections of `LiveView`, in this sequence: **Live now**, **Starting soon**, **Stations**, **Recently live**
  and **New from your artists**. The other sections keep their rule: a section with no row does not show.
- When `LiveTab.needsFollow` is true, the text "Follow an artist in Search to see their live items here." shows
  first, then the **Stations** section. The **Stations** section always shows.
- Move the station code of `SettingsView` into `StationsSection.swift`: the rows, the selected mark, the info button,
  the swipe delete, **Add Station** with its limit, the editor sheet and the relay status footer. Delete it from
  `SettingsView`, with each state, parameter and function that only it used.
- A row shows the name and the host of the stream, as now. A tap on a row selects the station and plays it, as the
  current code does, but there is no Settings sheet to close.
- The footer is "A tap on a station plays it. The info button edits it." Below it is the text of `RelayStatusText`,
  if there is one.
- With no station and no message row, the section shows "Add a station to play." and **Add Station**.

### Delete and Undo (ADR 0040 items 10 and 59 to 65)

- The swipe delete and **Delete Station** call `deleteForUndo`. If the station was selected, the playback stops,
  with the stop function that the mini player uses. The view keeps the record in `@State` as the pending message.
- The rows come from `StationList.rows`. A `.deleted` row shows the message text and a button **Undo** at its end.
  It has no tap action, no info button and no swipe.
- **Undo** calls `restore` with the record that the button captured in its closure, not with the `@State` value.
  Then it removes the message. It does not start the playback.
- The next action removes the message, and the deleted row leaves:
  - A tap anywhere in the list. Use `.simultaneousGesture(TapGesture())` on the `List` of `LiveView`. Because
    **Undo** uses its captured record, the order of the two actions does not matter.
  - The editor sheet opens.
  - `LiveView` disappears, for a navigation or a tab change.
  - A scroll does not remove it.
- A new delete while a message shows replaces the message. The first deleted row leaves.
- When the message shows, post `AccessibilityNotification.Announcement` with its text (item 65).

### The station editor (ADR 0040 items 9 and 10)

- The editor of a station that exists has a section at the end with the button **Delete Station**, with the
  destructive role and no confirmation. The editor of a new station has no such button.
- The editor gets the delete action from its parent as a closure. The parent deletes the station and shows the
  message in the row of the list (item 62). Then the editor closes.

### The relay (ADR 0040 item 11)

- After a select, an editor save, a delete and an **Undo**, call `trackInfo.reloadSettings()`. It reads the event
  address of the selected station again and starts the relay client again if the address changed.
- `RootView` gives the player and `TrackInfoModel` to `LiveView`.

### Settings

- The Settings root has no **Stations** section. Its rows, footer, version line and **Done** do not change.

### All code

- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `StationListTests`: with no pending record, the rows are the stations in order. With a record at index 1 of
   three remaining stations, the deleted row is the second row. A record with an index after the end gives the last
   row.
2. `StationListTests`: the message of a station with the name "Night Drive" is `Deleted "Night Drive".`
3. `StationStoreTests`: `deleteForUndo` of the selected second station of three gives index 1 and `wasSelected`
   true, removes the station and clears the selection. `restore` puts it back at index 1 and selects it again.
4. `StationStoreTests`: `restore` of a station whose id is in the list changes nothing. `deleteForUndo` of an unknown
   id gives nil.
5. A search of `Rainbrook/SettingsView.swift` for `StationEditorView`, `StationStore` and `stationsSection` gives no
   result.
6. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. The Live tab shows **Stations** after **Starting soon**, with the footer. Settings has no **Stations**.
2. Swipe to delete a station. The row stays with `Deleted "NAME".` and **Undo**. Scroll the list. The row stays.
   Tap another row. The deleted row leaves.
3. Delete the selected station from its editor with **Delete Station**. The playback stops, the editor closes and the
   row shows the message. Tap **Undo**. The station is back in its place and selected, and the playback does not
   start.
4. With VoiceOver on, delete a station. VoiceOver reads the message.

## Escalation

Stop and report, with no further change, in these conditions:

- The current delete in `SettingsView` does not stop the playback, and `RadioPlayer` has no stop function that the
  view can call.
- A file that is not in "Files to change" uses the `stationsSection` code of `SettingsView`.
- `TrackInfoModel.reloadSettings` does more than reload the settings and the event address, so a call after a select
  changes other state.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed, new and deleted file
- do not commit and do not stage
