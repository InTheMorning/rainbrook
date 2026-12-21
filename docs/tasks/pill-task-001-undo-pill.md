# Pill task 001: The undo pill and the short pill

- Decision: [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) items 10 and 59 to 65,
  [ADR 0034](../adr/0034-the-playback-queue.md) §Start, add and remove item 4 and
  [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15, 33, 47 and 48.
- Source of the rules: musicindex ADR 0139 R-NOTICE-2 and R-NOTICE-4 at musicindex commit `205339b`.
- Crate: musicindex-lib `3b2fbfc`, `~/build/musicindex-lib/docs/tasks/api-task-024.md`. Read that file first. It
  gives `PillModel`, `PillEvent`, `PillView`, `Pill`, `Removal`, `RemovedItem`, `UndoEnd`, `UndoPillTime` and
  `UpNextPlace`, and the rules of the state.
- The pin in `scripts/build-musicindex-ffi.sh` is already `3b2fbfc`. Run that script before the first build.
- The ADR changes and `AGENTS.md` are already in the working tree. Do not change them.

## Goal

Each removal shows one small pill with **Undo** at the bottom of the screen. **Play Next** and **Add to Queue** show
a short pill with no **Undo** for 3 seconds. The old action message in a row, and the messages of an addition, are
deleted.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Undo and pill state | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `PillModel` keeps the pending undo, the pill, its number and its end time. The app adds no rule. |
| Undo data | extend | Rainbrook/Core/ActionMessage.swift | `ActionMessage.Undo` becomes the data of one undo below a `PillModel` number. Its row text goes. |
| Undo bookkeeping | new | Rainbrook/Core/UndoPills.swift | Searched Rainbrook/Core, Rainbrook/ActionMessageViews.swift and musicindex-lib api/src/pill.rs. The crate keeps no app data, and no Core type maps undo numbers to data. |
| Up Next restore | extend | Rainbrook/Core/PlaybackQueue.swift | It gets one function that puts back removed items at their positions. |
| Station restore | reuse | Rainbrook/Core/StationStore.swift | `deleteForUndo(id:)` and `restore(_:)` already exist. |
| Library restore | reuse | Rainbrook/LibraryModel.swift | `restore(_:)` already exists. |
| Playlist restore | reuse | Rainbrook/PersonalPlaylistsModel.swift | `restore(_:)` already exists. |
| Download deletion | extend | Rainbrook/DownloadModel.swift | `keep` and `commit` take a set of track GUIDs, not an `ActionMessage`. The pending set on disk stays. |
| Pill view | new | Rainbrook/UndoPillView.swift | Searched Rainbrook/*.swift and Rainbrook/ActionMessageViews.swift. No view floats above the mini player. The old row message goes. |

## What to build

### Core, testable on Linux

1. `UndoPills` in `Rainbrook/Core/UndoPills.swift`. It is a struct. It holds one `PillModel`, the next undo number
   and a dictionary from undo number to `ActionMessage.Undo`. It has these functions:
   - `removed(_ removal: Removal, undo data, time: UndoPillTime, nowMs:) -> [UndoEffect]`.
   - `addedToUpNext(place:tracks:nowMs:) -> [UndoEffect]`.
   - `clock(nowMs:)`, `action()`, `undo(number:)` and `background()`, each `-> [UndoEffect]`.
   - `view: PillView`.
   `UndoEffect` is an enum: `putBack(ActionMessage.Undo)`, `discard(ActionMessage.Undo)`, `announce(String)` and
   `schedule(atMs: UInt64)`. An `UndoEnd` of the crate becomes `putBack` or `discard`, and the data leaves the
   dictionary. `announce` comes one time for each new `Pill.number`. A covered pill that comes back with the same number
   gives no second `announce`. `schedule` comes when the `ends_at_ms` of the pill on the screen changes to a value.
2. `ActionMessage.Undo` keeps `.playlists(before:reopen:)`, `.library(before:downloads:)` and
   `.download(trackGuids:)`. It gets `.station(StationDeletion)` and `.upNext([IndexedQueueItem])`.
   `.queue(ids:)` and `.keepDownloads` go, because an addition has no undo. Each case that removes downloaded files
   gives the GUIDs to delete at `discard` (ADR 0044 item 33). Delete `ActionMessage`, `ActionRow`, `ActionRows`,
   `ActionUnit` and `ActionMessageText` if no live code uses them after this task. Keep the failure text of an action
   (ADR 0048 item 60) where it shows now.
3. `PlaybackQueue.restoreUpNext(_ items: [IndexedQueueItem])` puts each item back at its old index, in increasing
   index order, clamped to the count. It skips an item whose id is in `upNext` or is the current item (ADR 0034 item 4).
   `IndexedQueueItem` has `index: Int` and `item: QueueItem`.
4. `StationList` loses the deleted row: `StationListRow.deleted`, `StationDeletion.message` and the `pending` argument go.

### App

5. One `@MainActor final class UndoCenter: ObservableObject`, made in `RainbrookApp` and given to the views as an
   environment object. It holds `UndoPills` and publishes `view`. It does these steps:
   - It reads the time in milliseconds from one clock (`ContinuousClock` or `Date`), the same in each event.
   - The time of a removal is `.untilNextAction` when `UIAccessibility.isVoiceOverRunning`, else `.usual`.
   - On `schedule(atMs:)` it cancels its last timer task and starts one that sends `clock` at that time.
   - On `announce(text)` it posts `UIAccessibility.post(notification: .announcement, argument: text)`.
   - On `putBack` it applies the undo: library, playlists (and it opens the deleted playlist again, as
     `PlaylistsView` does now), station, Up Next, and for a download it keeps the files.
   - On `discard` it calls `DownloadModel.commit(guids)` with the GUIDs of that undo.
   - At `scenePhase == .background` it sends `background()`.
6. `UndoPillView` and a modifier `.undoPill()`. The pill is a capsule with the text of `pill.text` and, when
   `pill.undo` is not nil, a button with the name "Undo". It sits above the mini player and the tab bar on the root,
   and at the bottom of `PlayerView` and of `QueueView`. Only one of these hosts shows the pill: the one at the front.
   Use the system material and the fonts of the existing rows. It grows with Dynamic Type and wraps its text.
7. The shake undo: the root registers the pending undo of `view.undo` with `@Environment(\.undoManager)`, with the
   action name set to the last undo pill text. Its handler calls `undo(number:)`. A new removal or an end of the undo
   removes the registration (`removeAllActions`).
8. The app sends `action()` at a tab change. It also sends it at each action of a More sheet or of the selection
   bar, but not at a removal, **Play Next** or **Add to Queue**.

### The removals (ADR 0048 item 59)

| Action | Where | `RemovedItem` | Count and title |
| --- | --- | --- | --- |
| **Remove from Library** | rows, pages, More sheet, selection bar | `track`, `release` or `artist` | the count of the selection, the title for one |
| **Remove Download** | the same | `download` | the same |
| **Remove from Playlist** | `PersonalPlaylistPage` | `track` | the same |
| **Delete Playlist** | `PlaylistsView`, `PersonalPlaylistPage` | `playlist` | 1 and the name |
| Delete of a station | `LiveView` swipe, `PlayerView` | `station` | 1 and the name |
| **Clear** of **Up Next** | `QueueView` | `track` | the count of the items |
| Swipe delete in **Up Next** | `QueueView` | `track` | 1 and the title |

The row leaves at once. **Play Next** and **Add to Queue** send `addedToUpNext` with `.next` or `.end` and the count of
tracks. An addition to the Library, an addition to a playlist, a move and **New Playlist** show no message.

### Delete

9. The row message: `ActionMessageRow`, `ClearActionMessage`, `CommitDownloadDeletions`, `LibraryRowMessage`,
   `LibraryRowActionMessages` message state, `libraryActionMessage`, `moreActionMessage`, `queueActionMessage`, the
   `message` and `addedMessage` states of the screens, `LiveView.pendingDeletion` and the tests of these types in
   `Tests/RainbrookCoreTests/ActionMessageTests.swift`. Move a test that still tests live code to the new test file.
   Keep `testClearedMessageKeepsItsDownloadsUntilUndoOperates` in `ItemRowTests` as a test of `UndoPills`: the files
   stay until the undo ends.

## Acceptance criteria

Mechanical, in `Tests/RainbrookCoreTests/UndoPillsTests.swift` and `PlaybackQueueTests.swift`:

1. A removal gives `announce` with the pill text one time and a `schedule` 10 seconds later. A pill that comes back
   after a short pill gives no second `announce`.
2. A second removal gives `discard` with the data of the first one, and the data leaves the dictionary.
3. `undo(number:)` after the pill left gives `putBack` with the data. A second `undo` gives nothing.
4. `background()` gives `discard` for the pending undo.
5. A removed download gives the GUIDs at `discard` and gives none at `putBack` (ADR 0044 items 33 and 49).
6. `addedToUpNext` gives a short pill with no undo and a `schedule` 3 seconds later.
7. `restoreUpNext` puts back two items at their indices after **Clear**, and after one swipe delete. It skips the
   current item and an item already in `upNext`.
8. No file in `Rainbrook/` uses `ActionRows`, `ActionMessageRow` or `StationListRow.deleted`. A source test checks it.
9. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

Visual, by the main session on the simulator first, then by the operator on the iPhone:

1. A removal from a personal playlist shows the pill above the mini player. **Undo** puts the track back. The shake
   shows "Undo" with the pill text and puts the track back.
2. **Clear** in **Up Next** shows the pill in the sheet. **Undo** puts the items back in their order.
3. A station deleted from the player shows the pill in the player. **Undo** puts the station back.
4. **Play Next** shows "Plays next" for approximately 3 seconds, with no **Undo**.
5. The pill is readable in Light and in Dark, and at the largest text size.

## Rules for the delegate

- Write each code comment in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit. Leave the change in the working tree and report it.
- Do not change a file in a different repository, an ADR or `AGENTS.md`. If the design here cannot work, stop and
  report the cause.
- The tests run on Linux with no SwiftUI. Test `Rainbrook/Core`, or read the source.

## Operator choices

The operator can change these choices of the main session:

- One undo center for the app, and not one for each screen. One pending undo exists at a time (musicindex ADR 0139).
- Only the front host shows the pill, so a sheet does not hide it.

## Review round 1

The main session and the review of `gpt-6-astra` found these defects in the first change. Correct each one in the
working tree. Do not commit.

1. **The shake undo does nothing.** On the simulator, a removal and then a shake show no alert, and the track does not
   come back. A shake while the Search field has text shows "Undo Typing", so the shake reaches the app. Cause: no
   view is the first responder, so UIKit finds no undo manager with the action. Correction:
   - `UndoCenter` owns one `UndoManager`. It registers the pending undo there, with the action name set to the pill
     text, and it removes the registration when the undo ends. `RootView` does not use `@Environment(\.undoManager)`.
   - A hidden `UIViewRepresentable` in the root holds a `UIView` subclass with `canBecomeFirstResponder == true`. Its
     `undoManager` gives the manager of `UndoCenter`.
   - When a new undo starts, that view becomes the first responder only if no other responder is the first responder.
     Find the first responder with `UIApplication.shared.sendAction(_:to:from:for:)` and a selector on a `UIResponder`
     extension. Thus a removal does not close the keyboard of a text field.
2. **Undo removes later additions** (`UndoCenter.swift:63`). `LibraryModel.restore` and `PersonalPlaylistsModel.restore`
   replace the current data with the snapshot. Remove track A, add track B, then shake: B goes. Correction: Undo puts
   back only what the removal removed, and keeps each later change.
   - Add a pure function in `Rainbrook/Core` for the Library. Its inputs are `before` and the current `LibraryView`.
     It gives one add event for each release and each single track of `before` that is not in the current view.
     Keep each item of the current view.
   - Add `PersonalPlaylists.restoring(_ before:) -> PersonalPlaylists` in `Rainbrook/Core/PersonalPlaylists.swift`.
     It puts back each missing playlist of `before` at its old index. It also puts back each missing entry of a
     playlist (by entry id) at its old index. It keeps each later playlist and entry.
   - Test each function in `UndoPillsTests.swift` with a later addition.
3. **A failed playlist write loses the only undo** (`UndoCenter.swift:68`). Correction: when `restore` returns `false`,
   send the same `Removal` and the same data to `UndoPills.removed` again, so the pill with **Undo** comes back. The
   error text of `PersonalPlaylistsModel` stays. Keep the `Removal` with the data of each undo for this.
4. **Undo does not open the playlist again after a segment change** (`PlaylistsView.swift:56`). Correction: use
   `onChange(of:initial: true)`, so `PlaylistsView` reads the value when it appears. `UndoCenter.action()` sets
   `reopenPlaylist` to nil, so an old value does not open a page later.
5. **Dead code.** Delete the code that no app code calls after the change, and its tests: `mergeSections` in
   `Rainbrook/Core/LibraryPresentation.swift`, `PlaybackQueue.removeUpNext(ids:)` and the `RadioPlayer` path to it,
   `NewPlaylistSheet.anchorID`, `anchorCreatedPlaylist`, and the `anchorID` argument of `AddToPlaylistSheet` if no
   failure text uses it. Keep each anchor that a failure text uses. Search for each other symbol that the first change
   left with no caller.

Checks: `swift test` on Linux and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`. Report each file that you changed.

## Result

`gpt-6.1-sol` wrote the first change and the corrections of review round 1. `gpt-6-astra` reviewed the first change.

The main session made these corrections after round 1:

- Each pill host holds its own hidden first responder for the shake undo, and only the front host claims it. A sheet
  resigns the first responder of the view below it, so a responder in the root only did not operate in **Up Next**.
- `ActionMessage.Undo.download` keeps only the track GUIDs. No code read its snapshot.

The main session read the diff, ran `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` (912 tests, 0 failures) and built
the app for the simulator. On the simulator `p3` it did these checks:

- A removal from a personal playlist shows the pill above the mini player. The shake shows
  `Undo Removed "Dataman"`, and **Undo** puts the track back.
- **Clear** in **Up Next** shows the pill in the sheet. **Undo** and the shake put the item back.
- A station deleted from the player shows the pill in the player. **Undo** puts back the station and selects it.
- **Play Next** shows "Plays next" with no **Undo**, and the pill leaves after approximately 3 seconds.

One tap on **Undo** in **Up Next** had no effect during a slow update of the simulator screen. The next attempts
operated, and the main session could not cause the fault again.

Open: the visual criteria for the operator on the iPhone, Dark and the largest text size, and VoiceOver.
