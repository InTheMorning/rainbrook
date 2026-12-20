# Page Downloads Task 004: The Artist Page Download Entries And The Undo Word Of The Pill

Owner: musicindex ADR 0153 R-GROUPDL-1 item 7 and R-GROUPDL-3 item 3 (musicindex commit `5cae4bb`). The crate part is
musicindex-lib `dcc8248`. Its rules are in `~/build/musicindex-lib/docs/tasks/api-task-071.md`.

Source: the orchestrator session, 2026-12-20.

Status: done.

## Goal

The More menu (⋯) of an artist page shows **Download All** and **Remove All Downloads** as `pageActions` gives them.
**Remove All Downloads** shows a pill with only the button "Undo remove all". Each undo pill shows `Pill.undoWord` on
its button.

The main session already changed `scripts/build-musicindex-ffi.sh` to `lib_revision=dcc8248`. Do not change the pin.
The gate builds `Vendor/musicindex-ffi` again.

## Crate Interface (dcc8248)

- `pageActions(kind: .artist, ...)` gives `.download` and `.removeDownloads` with the rules of a release page.
  `trackCount` and `PageDownloads.states` are the tracks of each release that the page lists. `complete` is false
  when the app does not have each listed release with its full track list. Then the crate gives both entries.
- `RemovedItem.allDownloads`. Its pill has the empty text.
- `Pill.undoWord: String?`: "Undo", "Undo remove all", or nil for a short pill.

## Changes

1. `Rainbrook/BrowserPages.swift`, `actions`: for an artist page (`headerKind == .artist`, routes `.artistName` and
   `.artistPublisher`), call `pageActions` with `downloads:`. Make the states from the Library:
   for each listed release GUID (`links` for `.artistName`, `page.works.listed` for `.artistPublisher`), take the
   Library release with that `feedGuid`. If each listed release is in the Library with `tracks.count == trackCount`,
   `complete` is true and the states are `downloads.state(trackGuid:library:)` of these tracks. Else `complete` is
   false. `trackCount` is the count of the known tracks (0 when no track is known). Keep the other inputs as now.
   Put the pure part (release GUIDs plus Library releases to `trackCount` and `PageDownloads`) in a function in
   `Rainbrook/Core/TrackSection.swift` adjacent to `pageDownloads`, so that a host test can call it.
2. `menuAction`, `.removeDownloads` on an artist page: get the release GUIDs with `artistReleaseGuids()`. Take each
   Library track (releases and single tracks) with one of these feed GUIDs. Run the remove download code of
   `performLibraryAction` on them, but the pill uses `RemovedItem.allDownloads`. Add a parameter to
   `performLibraryAction` (for example `removedItem: RemovedItem = .download`) for this. Do not copy the code.
   Do not change **Download All** (`.download` already loads the artist items).
3. Each other caller of `.removeDownloads` (release page, playlist page, personal playlist page, private release page)
   also uses `RemovedItem.allDownloads` when the menu word is the word for all tracks (the track count is more than 1).
   **Remove Download** of one track and the More sheet of one row keep `RemovedItem.download`.
4. `Rainbrook/UndoPillView.swift`: the button shows `pill.undoWord ?? "Undo"` in place of the fixed "Undo". When
   `pill.text` is empty, show no text view.
5. UI test in `UITests/RainbrookUITests/` (read `docs/runbooks/ui-tests.md`): open an artist page with the fixed test
   data, open ⋯, and assert both **Download All** and **Remove All Downloads**. Then tap **Remove All Downloads** and
   assert a button "Undo remove all". Run `performAccessibilityAudit` on the page. If the test data has no artist page
   that opens offline, extend `Rainbrook/Core/UITestIndexHTTP.swift` and `UITestLaunchData.swift` with the fewest fixed
   answers that make one artist page with two releases, where at least one track has a download. The main session
   runs this test on x86sim. You only build it.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page download states | extend | Rainbrook/Core/TrackSection.swift | `pageDownloads` makes the input of `pageActions`. |
| Library action | extend | Rainbrook/LibraryActions.swift | `performLibraryAction` has the remove download code and its pill. |
| Pill view | extend | Rainbrook/UndoPillView.swift | It shows the crate pill. |
| Artist page | extend | Rainbrook/BrowserPages.swift | It has `actions`, `menuAction` and `artistReleaseGuids`. |
| UI test data | extend | Rainbrook/Core/UITestIndexHTTP.swift | It gives the fixed index answers. |

## Acceptance Criteria

Mechanical:

1. A host test in `Tests/RainbrookCoreTests/` of the function of change 1: each listed release in the Library and
   partly downloaded (both entries), each track downloaded (only the remove entry), and one listed release not in the
   Library (`complete` false, both entries).
2. Each `switch` on `RemovedItem` handles `.allDownloads`.
3. `UndoPillView` has no fixed text "Undo" (a search of `Button("Undo")` in `Rainbrook/` finds nothing).
4. The UI test target builds:
   `/etc/aiwrap-x86sim tool xcodebuild -project UITests/RainbrookUITests.xcodeproj -scheme RainbrookUITests -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/.build/x86sim-uitests" CODE_SIGNING_ALLOWED=NO build-for-testing`
5. `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` ends with "All checks passed".

Visual (the main session does these on x86sim):

1. The ⋯ menu of the artist page shows **Download All** and **Remove All Downloads**.
2. After **Remove All Downloads**, the pill shows only the button "Undo remove all".

## Rules For The Delegate

- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit. Do not change `AGENTS.md`, the pin or this task file.
- Put temporary files in `$TMPDIR`, and delete them at the end. `/tmp` is a RAM disk.

## Result

- ChatGPT (gpt-6.2-sol, medium) wrote the change. The main session read the diff and ran the gate: 610 tests, all
  checks passed.
- The UI test `testArtistPageRemovesAllDownloadsWithOneUndoButton` passed on x86sim. The audit of its two new screens
  found only secondary text, the mini player title and Select. These issues have the causes of the other screens, so
  the baseline got their lines.
- Screenshots: `.build/artist-page-menu.png` and `.build/artist-remove-all-pill.png`.
