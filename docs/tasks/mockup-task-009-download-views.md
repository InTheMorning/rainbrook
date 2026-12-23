# Mockup task 009: The download session, the player source, the download states and Download what you add

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15, 16, 19
  to 21, 25 to 33, 45 and 47 to 49. [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items
  22, 23 and 59 to 65.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 6, second of two task packets.
- Depends on: mockup task 008 (`docs/tasks/mockup-task-008-download-core.md` in commit `4873cdc`). It is in the working tree and has no commit. Do not
  change its files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The choices of mockup task 008 (`docs/tasks/mockup-task-008-download-core.md` in commit `4873cdc`) §Operator choices apply.
- One app function makes each Library and download change of a list or a page, with its message. `LibraryView`
  and `BrowserPages` call it. Thus the rules of item 47 and item 33 have one place in the views.
- The release page shows **Download failed** when a track of the release failed. Item 16 does not name this state,
  and item 15 gives it for the release page.
- The icons: **Downloading** `arrow.down.circle`, **Downloaded** `arrow.down.circle.fill`, a part count
  `circle.lefthalf.filled` and **Download failed** `exclamationmark.circle`. Each icon has its word for VoiceOver.
- Defect correction: `LibraryModel.add`, `LibraryModel.removeRelease` and `LibraryModel.removeTrack` have no caller
  since phase 5. Delete them (global rule "Delete dead things").

## Goal

**Download** and **Remove Download** work in the selection bar and in the **More** sheet. Each Library row, each
track row of a page and the release page show the download state. A track with a file plays from the file.
**Download what you add** is on the Playback screen.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Download queue, store and texts | new | Rainbrook/Core/DownloadQueue.swift | Searched Rainbrook/Core on 2026-12-05. Task 008 makes this file and `DownloadStore.swift` before this task. Use them. |
| Download model and session | new | Rainbrook/DownloadModel.swift | Searched Rainbrook/ on 2026-12-05. No `URLSessionDownloadTask` and no background session exist. `ArtworkLoader` reads small images with a plain session. |
| Library actions | new | Rainbrook/LibraryActions.swift | Searched Rainbrook/ on 2026-12-05. `LibraryView` and `BrowserPages` each call `LibraryModel.change` with their own code. Move that code into this file. Do not copy it. |
| Library model | extend | Rainbrook/LibraryModel.swift | Delete the three functions with no caller. Keep `change` and `restore`. |
| Message views | extend | Rainbrook/ActionMessageViews.swift | `undoAction` handles the new Undo cases. Add the modifier that deletes the files when the message goes. |
| More sheet | extend | Rainbrook/MoreSheet.swift | Add **Download** and **Remove Download**. |
| Selection bar | extend | Rainbrook/SelectionBar.swift | Make **Download** and **Remove Download** active. |
| Row label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` shows the download state. |
| Library tab | extend | Rainbrook/LibraryView.swift | The download actions and states. |
| Release and playlist page | extend | Rainbrook/BrowserPages.swift | The download actions and states. |
| Player | extend | Rainbrook/RadioPlayer.swift | `startTrack` uses `PlaybackSource.url`. |
| Playback screen | extend | Rainbrook/PlaybackSettingsView.swift | The row **Download what you add**. |
| App and root | extend | Rainbrook/RainbrookApp.swift | The background session events. `RootView.swift` gives the model to the views. |

## Files to read

- ADR 0044 §The Library state, §Selection, §Downloads, §The More sheet and §The messages. ADR 0040 items 22, 23 and
  §The message of an action.
- Task 008 and its files. Each file in "Files to change".

## Files to change

- New: `Rainbrook/DownloadModel.swift`, `Rainbrook/LibraryActions.swift`
- Changed: `Rainbrook/LibraryModel.swift`, `Rainbrook/ActionMessageViews.swift`, `Rainbrook/MoreSheet.swift`,
  `Rainbrook/SelectionBar.swift`, `Rainbrook/ListControls.swift`, `Rainbrook/LibraryView.swift`,
  `Rainbrook/BrowserPages.swift`, `Rainbrook/RadioPlayer.swift`, `Rainbrook/PlaybackSettingsView.swift`,
  `Rainbrook/RainbrookApp.swift`, `Rainbrook/RootView.swift`

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/` and in `Tests/`.

## Constraints

### The download model (items 26 to 28 and 33)

- `DownloadModel` is a `@MainActor` `ObservableObject` with one shared instance, as `RadioPlayer.shared`.
  `RootView` gives it to the views with `environmentObject`.
- It uses one background `URLSession` with the identifier of the bundle ID and `.downloads`.
  `allowsConstrainedNetworkAccess` is false, `allowsCellularAccess` is true and `sessionSendsLaunchEvents` is true
  (item 27). The task description of each download task is the track GUID.
- The session delegate moves the file with `DownloadStore.store` before `didFinishDownloadingTo` returns. A status of
  200 to 299 calls `finished`. A status of 429 calls `failed` with `RetryAfter.seconds` of the header. Another status
  or an error calls `failed` with no seconds. A cancel is not a failure.
- After each change, the model calls `start(now:)`, makes a task for each job that it gives, and writes the queue
  with `DownloadStore.writeQueue`. When `nextStart` is not nil, the model starts again at that time.
- At its start, the model deletes the files of `readPendingDeletions` and writes an empty set (item 33). It reads the
  queue, calls `requeueRunning(except:)` with the track GUIDs of the tasks of the session, and starts the queue.
- `RainbrookApp` adds `.backgroundTask(.urlSession(IDENTIFIER))` to the scene, so the system can wake the app for the
  events of the session.
- The model gives the state of a track and of a release with `DownloadDisplay`. A track in the pending deletions has
  no state.
- `keep(_ message:)` removes `message.deleteOnClear` from the pending deletions. `commit(_ message:)` cancels the jobs
  and the tasks of each GUID of `message.deleteOnClear` that is still pending, deletes their files and removes them
  from the pending deletions. The two functions write the pending deletions file.

### The Library actions (items 25, 31, 32 and 47 to 49)

- `LibraryActions.swift` has one function that takes the action, the release of a page or nil, the Library tracks,
  the titles, the unit, the anchor ID, the `LibraryModel` and the `DownloadModel`. It gives the `ActionMessage` or nil.
  - **Add to Library** adds the release or the tracks. With `DownloadWhatYouAddSetting` on, it also queues each
    track and gives `addedToLibraryDownloading` with the Undo `.download(before:trackGuids:)`. Else it gives
    `addedToLibrary` with `.library(before:)`.
  - **Download** adds the items that are not in the Library, and queues each track that has no file and no queued
    or running job. It gives `downloading` with `.download(before:trackGuids:)`, with the queued GUIDs.
  - **Remove Download** adds each track with a file or a job to the pending deletions. It gives `removedDownload`
    with `.keepDownloads`, and `deleteOnClear` holds those GUIDs.
  - **Remove from Library** removes the items as phase 5 does. `deleteOnClear` holds each removed track with a file
    or a job.
  - When the action changes nothing, the function gives nil.
- `undoAction` handles each case. `.library` writes back the Library and calls `keep`. `.download` writes back the
  Library, then cancels the jobs and deletes the files of its GUIDs. `.keepDownloads` calls `keep`.
- One modifier in `ActionMessageViews.swift` calls `commit` with the old message when the message changes to another
  value or to nil, and with the current message `onDisappear`. `LibraryView` and the page use it.
- The pages resolve the tracks of a playlist with `LibraryTrackSource` as phase 5 does, before they call the function.

### The views (items 15, 16, 19 to 21 and 45)

- The **More** sheet shows its actions in the sequence of item 45: **Play Next**, **Add to Queue**, **Add to
  Library**, **Download**, **Remove Download**, **Remove from Library** and **Cancel**. **Download** shows when a
  track of the item has no file and no queued or running job. **Remove Download** shows when a track has a file or a
  job.
- In the selection bar, **Download** and **Remove Download** are active under the conditions of the **More** sheet,
  for the selected items. The bar keeps its size and its icon sequence.
- `LibraryItemLabel` shows the download state, with the icon and the word of §Operator choices, adjacent to the
  **In Library** icon. A page track row shows the state of its track.
- The Library action of the release page shows `DownloadDisplay.pageWord` when the release has a state, else **In
  Library**. A tap opens the **More** sheet, as in phase 5.
- `RadioPlayer.startTrack` makes its stream URL with `PlaybackSource.url(for:store:)` and `DownloadStore.standard`.
- The Playback screen has the toggle **Download what you add** between **Then play the station** and **Stream
  quality** (ADR 0040 item 22). Its change is stored at once. The footer gets this sentence after the sentence about
  the chime: "Download what you add also downloads each release and track that you add to the Library."

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. A search of `Rainbrook/` for `library.change(` gives results only in `LibraryActions.swift`.
2. A search of `Rainbrook/SelectionBar.swift` for `enabled: false` gives no result.
3. A search of `Rainbrook/RadioPlayer.swift` for `PlaybackSource.url` gives one result in `startTrack`.
4. A search of `Rainbrook/DownloadModel.swift` for `allowsConstrainedNetworkAccess = false` gives one result.
5. A search of `Rainbrook/` for `func removeRelease(` and `func removeTrack(` gives no result outside `Rainbrook/Core/`.
6. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. On a release page, tap **Select**, then **Select all**, then **Download**. Each row shows **Downloading**, then
   **Downloaded**. The page shows **Downloaded**. In flight mode, a downloaded track plays.
2. Tap **More** on the page, then **Remove Download**. The line shows `Removed the download of "TITLE". It stays in
   the Library.` Tap **Undo**. The tracks stay **Downloaded**.
3. Do step 2 again, and tap another control. The rows show no download state. The files are gone.
4. Turn on **Download what you add**. Add a release. The line shows `Added "TITLE" to the Library. Downloading.`
5. Turn on Low Data Mode, and tap **Download**. The rows show **Downloading**, and no download starts until Low Data
   Mode is off.
6. With VoiceOver on, each download state reads its word.

## Escalation

Stop and report, with no further change, in these conditions:

- Task 008 is not in the working tree, or its API is different from its packet.
- The xtool iOS build does not have `.backgroundTask(.urlSession(_:))`.
- The delegate cannot move the file before `didFinishDownloadingTo` returns under strict concurrency.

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
