# Parity Task 001: Select In The More Menu Of The Private Release Page

- Status: done
- Owner decision: Rainbrook ADR 0044 items 17 and 18, musicindex ADR 0142 R-PAGEHEADER-4 item 1

## Defect

`Rainbrook/PrivateReleasePage.swift` lines 66 to 73 show **Select** in the top bar. ADR 0044 item 17 puts
**Select** in ⋯ on each page. The browse release page (`Rainbrook/BrowserPages.swift` lines 340 to 348) does this. The top bar shows ⋯.
During a selection, it shows only the **Select all** or **Clear** button.

## Change

1. `Rainbrook/MoreSheet.swift`: add an optional parameter `select: (() -> Void)? = nil` to `MoreSheet`. When it is
   not nil, the sheet shows a button "Select" before the Reverse item. The tap calls `undoCenter.action()` and then
   `select()`. The other callers do not change.
2. `Rainbrook/PrivateReleasePage.swift`: replace the two `ToolbarItem`s with one, as in `BrowserPages.swift`: during
   a selection, the button with `selection.toggleAllTitle(selectable:)` that calls `selection.toggleAll`. At other
   times, the `MoreButton`. Give `select: { selection.start() }` to `MoreSheet` when `!tracks.isEmpty`.
3. `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`, function `checkPrivateReleaseReverse`: before the tap on
   More, assert that the navigation bar has no button "Select". After the tap on More, assert that the button
   "Select" is on the screen. Do not change the other lines of the function.

Do not change other files.

## Base components

| Component | Status | Location | Reason |
|---|---|---|---|
| More sheet | extend | Rainbrook/MoreSheet.swift | Add the optional Select item. |
| Top bar of a page | reuse | Rainbrook/BrowserPages.swift | The same toolbar pattern. |

## Acceptance criteria

Mechanical:

- `scripts/check.sh` passes. The main session runs it.
- The UI test bundle builds. The main session runs it.

Visual:

- None.

## Rules

- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit.

## Result

- ChatGPT Sol made the three changes. The main session read the diff.
- The app build and the UI test bundle build passed. The UI test did not run.
- Rainbrook ADR 0046 item 11 puts **Show** only on **Releases**. Thus the iPhone does not filter **Tracks** by
  **Show**. Rainbrook for Android commit `c0f3b0a` filters **Tracks** also. That is a selection of the Android
  session, and the operator has not decided it.
- On a private key, `playFeedUrl` gives no address, and `playFeed` stops with `privateItem`. Thus the info menu
  gets no feed and shows no **Now playing** group. Android does the same.
