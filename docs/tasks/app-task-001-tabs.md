# App task 001: The tabs, the mini player and the Settings button

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The tabs items 1 to 4, and §The shared interface
  rules. [ADR 0014](../archive/adr/0014-player-screen-with-boost-button.md) owns the player screen.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 3.
- Layout: boards 1 to 4 of the private artifact "Rainbrook browser layout". The operator approved them on
  2026-12-02 (ADR 0037).
- Operator choice by the main session, 2026-12-04: in this task, a source is loaded while a station is selected.
  ADR 0037 §The tabs item 2 does not say if a selected station that is stopped is loaded. The app selects the station
  in Settings today, so the mini player is the only path to the player screen. App task 002 adds the queue item as a
  second source.
- Depends on: no Core task. Browser task 004 and boost task 002 can run at the same time. The three tasks change
  different files.
- The commit waits for the glossary entries of **Library** and **Search** (musicindex ADR 0087 R-WORD-13). The main
  session asked the website session for them on 2026-12-04.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The app starts on a view with three tabs: **Live**, **Library** and **Search**. **Live** is the start tab. Each tab
has its own navigation stack, and a tap on the current tab goes back to the root of that tab. Each tab root has a
Settings button at the top. A mini player is above the tabs while a station is selected. A tap on the mini player
opens the player screen of ADR 0014, which does not change.

The tab roots show only their navigation title in this task. App task 003 fills **Search**, and app task 004 fills
**Live** and **Library**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Player screen | extend | Rainbrook/PlayerView.swift | Its init gets the `TrackInfoModel` from the root view. It gets a close button when it shows in a sheet. Make no other change. |
| Settings sheet and its dismiss actions | extend | Rainbrook/PlayerView.swift | Move the `.sheet` of `SettingsView` and its `onDismiss` into one view modifier in the new file. `PlayerView` and the tab roots use it. Do not make a copy. |
| Main control state | reuse | Rainbrook/Core/PlayerScreenModel.swift | The mini player uses `PlayerScreenModel.control` and `isControlEnabled`, and the same `RadioPlayer` calls as `PlayerView`. |
| Boost sheet | reuse | Rainbrook/BoostSheet.swift | The mini player opens `BoostSheet(boost:)`. |
| Boost button state | reuse | Rainbrook/Core/PlayerScreenModel.swift | The mini player uses `TrackActions.isBoostActive`. |
| Now playing lines and artwork | reuse | Rainbrook/TrackInfoModel.swift | The mini player shows `lines.title`, `lines.artist` and `image`. |
| Tab selection and the tap on the current tab | new | Rainbrook/Core/BrowserTabs.swift | Searched Rainbrook/, Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type keeps a tab. The app has no `TabView`. musicindex-lib has no Swift code. |
| Root view, tab roots and mini player | new | Rainbrook/RootView.swift | Searched Rainbrook/ on 2026-12-04. No mini player and no tab view exist. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` §The tabs and §The shared interface rules
- `docs/archive/adr/0014-player-screen-with-boost-button.md`
- `Rainbrook/RainbrookApp.swift`, `Rainbrook/PlayerView.swift`, `Rainbrook/TrackInfoModel.swift` (the init and the
  published values), `Rainbrook/SettingsView.swift` (the init), `Rainbrook/BoostSheet.swift` (the init)
- `Rainbrook/Core/PlayerScreenModel.swift`, `Rainbrook/Core/StationStore.swift`
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/Core/BrowserTabs.swift` (new)
- `Tests/RainbrookCoreTests/BrowserTabsTests.swift` (new)
- `Rainbrook/RootView.swift` (new)
- `Rainbrook/RainbrookApp.swift`: the root view only
- `Rainbrook/PlayerView.swift`: the init, the settings sheet and the close button only

## Do not touch

- All documents, `project.pbxproj`, `RadioPlayer.swift`, `TrackInfoModel.swift`, `SettingsView.swift`,
  `BoostSheet.swift` and each other file in `Rainbrook/Core/`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The tabs.
public struct BrowserTabs: Equatable, Sendable {
    public enum Tab: String, CaseIterable, Sendable { case live, library, search }
    /// ADR 0037 §The tabs item 1: **Live** is the start tab.
    public private(set) var selected: Tab = .live
    public init()
    /// Selects a tab. Returns true when the tab was already selected. Then the caller goes back to the root of
    /// that tab (ADR 0037 §The tabs item 4).
    public mutating func select(_ tab: Tab) -> Bool
}
```

## Constraints

- `RootView` owns `TrackInfoModel` with `@StateObject`, and it keeps `hasSelectedStation` as `PlayerView` does today.
  `PlayerView` gets the `TrackInfoModel` as a parameter and does not make one. Its init becomes
  `init(player: RadioPlayer, trackInfo: TrackInfoModel)`.
- `RootView` uses `TabView` with a selection binding that calls `BrowserTabs.select`. Use only API of iOS 17. Each
  tab holds a `NavigationStack` with its own path. When `select` returns true, empty the path of that tab.
- The tab labels are **Live**, **Library** and **Search**, with the SF Symbols `dot.radiowaves.left.and.right`,
  `square.stack` and `magnifyingglass`.
- Each tab root has a `ToolbarItem(placement: .topBarTrailing)` with the same Settings button as `PlayerView`:
  `Label("Settings", systemImage: "gearshape")`. Give each one the accessibility identifier `settingsButton`
  followed by the tab name, for example `settingsButtonLive`.
- The settings sheet modifier keeps the `onDismiss` actions of today: read `StationStore().selected` again and call
  `trackInfo.reloadSettings()`. It shows `SettingsView` with the same parameters and `.environmentObject(trackInfo.boost)`.
- The mini player shows above the tab bar while `hasSelectedStation` is true, with `safeAreaInset(edge: .bottom)` on
  each tab. It has, from the left:
  - one button that opens the player: the artwork at 44 points, the title on one line and the artist on one line in
    the secondary style. Its accessibility label is "Open the player".
  - the Boost button: `bolt.heart`, active only with `trackInfo.boost.actions.isBoostActive`. It opens
    `BoostSheet(boost:)`.
  - the main control: the symbol of `PlayerScreenModel.control`, with the same actions and accessibility label as
    the main control of `PlayerView`. It is active only with `isControlEnabled`.
- Each control of the mini player has a touch target of 44 points (ADR 0037 §The shared interface rules).
- The player screen opens in a `.sheet` from the root view. `PlayerView` shows a close button at
  `.topBarLeading`, with `chevron.down` and the accessibility label "Close the player", only when it is in a sheet.
  Use `@Environment(\.dismiss)` for the close action. Make no other change to `PlayerView`.
- `RainbrookApp` shows `RootView(player: RadioPlayer.shared)` and keeps `.onOpenURL` and the scene phase action.
- Each tab root shows only its navigation title: **Live**, **Library** or **Search**. Add no other text.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BrowserTabsTests`: a new value selects **Live**. `select` of a different tab returns false and selects it.
   `select` of the current tab returns true and keeps it.
2. `swift test --build-system native` passes. The station tests pass with no change.
3. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.
4. `PlayerView` makes no `TrackInfoModel`, and the app has one `.sheet` with `SettingsView`. The main session checks
   this with `grep` in the review.

### Visual

A person must examine these items on an iPhone. Report each item as open.

1. The app opens on **Live**. The three tabs, the mini player and the Settings button match boards 1 to 4 of the
   layout. The tab roots are empty in this task.
2. A tap on the current tab, on a page below its root, goes back to the root. App task 003 adds the first page, so
   this check waits for it.
3. With no station, the mini player does not show. After a station is selected in Settings, it shows. **Play** in
   the mini player starts the station, and the symbol changes to the control of the stream.
4. A tap on the mini player opens the player screen. The player screen is the same as before, with the close button
   at the top left. Settings and Boost operate on it.
5. Each control of the mini player has a touch target of 44 points, and VoiceOver reads its label.

## Escalation

Stop and report, with no further change, in these conditions:

- The mini player needs a change of `RadioPlayer`, `TrackInfoModel` or `SettingsView`.
- The settings sheet cannot be one modifier for `PlayerView` and the tab roots.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints"

Do not touch:
- the items of "Do not touch"

Acceptance criteria:
- the items of "Acceptance criteria", section "Mechanical"

Test commands:
- `swift test --build-system native`
- `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
