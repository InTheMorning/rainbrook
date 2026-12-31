# Lib Pin Task 003: The Button Of A Release Page Adds And Removes

This is Block A of the app steps for musicindex-lib `2874c51`. The app already uses that revision.

The right button of a release page and of a show page becomes a button again. It adds the release, or it removes the
release with an undo. The crate gives the action, the hint and the reason. Swift draws the button and does the action.

The owners are in `/home/citizen/build/musicindex/docs/adr/`. Read these rules first. Do not change that repository.

- ADR 0179 R-LIBRARY-7, all items. Items 10 and 11 give the two special cases.
- ADR 0166 R-PAGEHEADER-1 item 3, R-PAGEHEADER-3 item 9 and R-PAGEHEADER-5 item 1.
- ADR 0174 R-NOTICE-2.
- ADR 0153 R-GROUPDL-1 to R-GROUPDL-3.
- ADR 0148 R-UICHECK-8, for the look of a control that is not available.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page button rule | reuse | Vendor/musicindex-ffi/MusicIndexFFI | `pageButton` and `PageButtonState.release` give the action, the hint and the reason. |
| State icon of a release page | extend | Rainbrook/BrowserPages.swift | `ReleaseStateIcon` has the layout and the count. It becomes the one button for the two pages. |
| Library actions | extend | Rainbrook/LibraryActions.swift | `performLibraryAction` adds, removes and gives the pill. |
| Undo pill | extend | Rainbrook/UndoCenter.swift | It puts back the Library and the downloads. |
| Download model | reuse | Rainbrook/DownloadModel.swift | `markForDeletion`, `keep` and `commit` stop, restore and delete. |
| State picture | reuse | Rainbrook/ListControls.swift | `LibraryStatePicture` draws each state. |

## Work

1. Use `pageButton(state:language:)` for the button of the public release page and the public show page. Use it also for
   the page of a private release (`Rainbrook/PrivateReleasePage.swift`). Give `PageButtonState.release` the state, the `PageLibrary`,
   `addReleaseReason` of the feed page view and the track count.
   - On the page of a private release, `inLibrary` is true and `canAdd` is false.
2. Use one view for the button on the two pages. Extend `ReleaseStateIcon`, then delete `ReleaseLibraryAction` and each
   part that only it used. `showingMore` and its `MoreSheet` go away if nothing else opens that sheet.
   - The label is `libraryItemWord`. The hint is `hint` of the page button. Keep the identifier `releaseState`.
   - The ring has no square on the two pages.
3. The actions are:
   - `addToLibrary`: the same code path as the entry **Add to Library** of the ⋯ menu.
   - `removeFromLibrary`: the same code path as the entry **Remove from Library** of the ⋯ menu.
   - `notAvailable`: draw the plus as not available. A tap shows `reason` with `undoCenter.notice`. With no reason, a tap
     does nothing.
   - `removeDownloads`: the removal of the downloads of the release, with the pill `RemovedItem.allDownloads`, or
     `RemovedItem.download` for a release with one track. It also clears each failed download.
4. The crate now holds a removed job until the undo ends. `markForDeletion` stops a running job, and `keep` starts it
   again. Thus use `markForDeletion` for the waiting, running and failed jobs too, in **Remove from Library** and in
   **Remove Downloads**. Delete `stoppedTracks` of the undo data and the second enqueue if no other code needs them.
   - **Stop Downloads** of the ⋯ menu does not change.
5. Delete the interim notice in `BrowserPages.swift` that shows `libraryItemWord` after a tap.
6. Correct each sentence of `AGENTS.md` and of a code comment that says that a tap on this icon only shows a text. Name
   ADR 0179 where the code names ADR 0126.
7. `followButton` pages do not change.

Do not add a rule to Swift that the crate has. If a rule and this task disagree, stop and report.

## Acceptance criteria (mechanical)

1. A host test uses a release with a file, a running job and a failed job. The removal gives `markForDeletion` for the
   three tracks. Undo gives `keep` for the same tracks. Put the selection of the tracks
   in `Rainbrook/Core/` if a test cannot reach it now.
2. `grep -rn 'ReleaseLibraryAction\|stoppedTracks' Rainbrook Tests` gives no result.
3. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual)

The main session does these checks on a simulator, at the default text size and at an accessibility size.

1. One tap on the plus adds the release. The icon changes and no text shows.
2. A second tap removes the release and shows the pill. **Undo** puts back the release and its downloads.
3. The plus of a page that cannot add the release looks not available. A tap shows the reason.

## Constraints

- Do not commit. Leave the change in the working tree.
- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not delete files with a wildcard. Put temporary files of more than 100 MB in `.build/`.
- Do not change `Vendor/`, `scripts/` or a different repository.
