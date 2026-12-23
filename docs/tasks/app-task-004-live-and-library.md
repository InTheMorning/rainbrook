# App task 004: The Live tab, the Library and the play of a live item

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §Follows items 4 to 6, §The Live tab, §A live item and
  §The shared interface rules. [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The HLS window item 9
  and §The player screen items 5 and 6.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step C.
- Depends on: browser task 004 (`docs/tasks/browser-task-004-live-tab.md` in commit `4873cdc`), [app task 002](app-task-002-on-demand-player.md),
  [app task 003](app-task-003-search-pages-follow.md) and [app task 006](app-task-006-live-dot-and-tokens.md),
  committed. No other task runs at the same time.
- Operator choice by the main session, 2026-12-04: a tap on a row of **Stations** in the Library selects that station
  and plays it. Settings still adds, changes and removes the stations.
- Operator choice by the main session, 2026-12-04: the player shows the live dot of a live item on two conditions.
  The row was in **Live now** at the last read. The position is not behind live by more than the effective offset
  (ADR 0035 §The HLS window items 8 and 9). An Icecast live item has no window, so it shows the dot while its row is
  in **Live now**.
- Operator choice by the main session, 2026-12-04, at the review: **Play** is active while a live item is the only
  source. `FollowsModel` gives the uptime clock to `MusicIndexClient`, as Search does, and the wall clock only to
  `unixNow`. The image of a live item replaces the image of the selected station.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The **Live** tab shows **Live now**, **Starting soon**, **Recently live** and **New from your artists** for the
follows. A tap on a live item with a stream plays it as a station plays. The **Library** tab shows **Artists**,
**Playlists**, **Curators** and **Stations**. The live dot shows on a row of **Live now** and on the player of a live
item that is live now.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Live tab model | reuse | Rainbrook/Core/LiveTab.swift | `refresh`, `isDue`, `needsFollow` and the sections. Do not change this file. |
| Followed feeds | reuse | Rainbrook/Core/Follows.swift | `FollowedFeeds.read`, `isDue` and `allFeeds`. |
| Follows model of the app | extend | Rainbrook/FollowsModel.swift | Add the `FollowedFeeds` and the read of ADR 0037 §Follows item 5. Keep the one `MusicIndexClient`. |
| Live dot | reuse | Rainbrook/LiveDot.swift | The dot and **Live now** of app task 006. |
| Page routes | reuse | Rainbrook/Core/BrowserRoute.swift | A Library row and a release row open a page through the destinations of app task 003. |
| Page destinations | reuse | Rainbrook/BrowserPages.swift | `BrowserDestinations` is already on the root of each tab. `BrowserArtwork` shows the image of a row. |
| Station list | reuse | Rainbrook/Core/StationStore.swift | The rows of **Stations** and the selection. |
| Station play path | extend | Rainbrook/RadioPlayer.swift | Add the live item as a source of the station path. Its streams replace the streams of the selected station. |
| Lines, artwork and relay event | extend | Rainbrook/TrackInfoModel.swift | While a live item is the source, the event comes from its `liveValueURI` and the lines from the row. |
| Player screen | extend | Rainbrook/PlayerView.swift | Show `LiveDot` for a live item that is live now. |
| Tab roots and mini player | extend | Rainbrook/RootView.swift | The **Live** and **Library** roots, and the mini player while a live item is the source. |
| Live tab screen | new | Rainbrook/LiveView.swift | Searched Rainbrook/ on 2026-12-04. No screen shows live items. |
| Library screen | new | Rainbrook/LibraryView.swift | Searched Rainbrook/ on 2026-12-04. No screen lists the follows. The station list of Settings edits the stations and does not play them. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` (all), `docs/adr/0035-transport-seek-and-the-hls-window.md` §The HLS
  window and §The player screen
- `~/build/musicindex/docs/adr/0085-the-words-links-and-messages-of-the-three-apps.md` R-DATE-1, for the start time
- `Rainbrook/Core/LiveTab.swift`, `Rainbrook/Core/Follows.swift`, `Rainbrook/Core/BrowserRoute.swift`,
  `Rainbrook/Core/Station.swift` (`event`, `streams`), `Rainbrook/Core/StationStore.swift`,
  `Rainbrook/Core/PlayerScreenModel.swift`
- `Rainbrook/FollowsModel.swift`, `Rainbrook/RootView.swift`, `Rainbrook/LiveDot.swift`, `Rainbrook/BrowserPages.swift`
- `Rainbrook/RadioPlayer.swift`: `play()`, `playOrResume()`, the last source of app task 002, `updateNowPlaying`
- `Rainbrook/TrackInfoModel.swift`: `init`, `applyEvent` and the code around it, `updateLines` and the artwork
  functions
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/LiveView.swift` and `Rainbrook/LibraryView.swift` (new)
- `Rainbrook/FollowsModel.swift`
- `Rainbrook/RootView.swift`: the **Live** and **Library** roots and the condition of the mini player only
- `Rainbrook/RadioPlayer.swift`: the live item source only
- `Rainbrook/TrackInfoModel.swift`: the event, the lines and the artwork of a live item only
- `Rainbrook/PlayerView.swift`: the live dot only

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/`, `SearchView.swift`, `BrowserPages.swift`,
  `QueueView.swift`, `SettingsView.swift` and `LiveDot.swift`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
// Rainbrook/RadioPlayer.swift
/// ADR 0037 §A live item item 1: plays the stream of the row as a station plays.
func playLiveItem(_ row: LiveTab.Row)
/// The live item that is the source, or nil.
@Published private(set) var liveItem: LiveTab.Row?
```

## Constraints

- `playLiveItem` uses the station path: the same stream resolution, transport source, window, stall rules and
  Now Playing as a station. The streams are `[row.streamURL]`. A row with no stream has no tap action and shows no
  **Play** (ADR 0037 §A live item item 1). The queue stays (ADR 0034 §A station and a live item).
- **Play** from the controls plays the last source. A live item is a last source, as a station and a track are in
  app task 002. A start of a station or of a track clears `liveItem`. `TransportModel.Source` does not change: a
  live item uses `.hlsStation` or `.icecastStation`, and `liveItem` tells it apart from a station.
- `TrackInfoModel`: while a live item is the source, the event is `try? RelayEvent(uri: row.liveValueURI)` in place
  of the event of the selected station, with the same restart rule of the relay clients. The base lines are the
  title of the row and its `feedTitle`. The artwork of the row shows when the relay gives no artwork. When a station
  starts again, the event of the selected station comes back.
- The Live tab:
  - On appear, `FollowsModel` reads the followed feeds when `FollowedFeeds.isDue` is true (ADR 0037 §Follows item 5).
    A change of the follow list also starts this read, so a new follow shows at the next refresh. Then
    `LiveTab.refresh` runs with `allFeeds`, the keys of the follows of the kind `artistName`, and the Unix time now.
  - While the tab shows, a task calls `refresh` when `isDue` is true, each 60 s. The task stops when the tab goes
    away. No read runs in the background (ADR 0037 §The Live tab item 5).
  - **Live now** rows show `LiveDot`. The other sections have no red and no dot (ADR 0037 §The Live tab item 3).
  - **Starting soon** rows show the start time in the form of R-DATE-1.
  - **New from your artists** rows open `.release(feedGuid:title:)`.
  - A section with no row is not shown. With no follow, the tab shows one line: "Follow an artist in Search to see
    their live items here." (ADR 0037 §The Live tab item 6).
  - `isUnavailable` shows the line "musicindex is not available" above the sections.
- The Library has the sections **Artists**, **Playlists**, **Curators** and **Stations**. A follow row shows the stored
  name and opens its page. An empty section shows one line that tells how to fill it, for example "Follow an artist
  in Search." **Stations** shows the stations of `StationStore`. A tap selects the station and plays it.
- Keep the `FollowedFeeds` and the `LiveTab` value in `FollowsModel`, or in one new `@MainActor` object that
  `RootView` owns, so a tab switch does not read again before `isDue`.
- The player shows `LiveDot` below the lines while the operator choice above is true. A station never shows it (ADR
  0035 §The HLS window item 9).
- `RootView` shows the mini player also while `player.liveItem` is not nil.
- Each row and each button has a touch target of 44 points. Rows have sentence case.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `swift test --build-system native` passes. The Core tests of `LiveTab`, `FollowedFeeds` and the station path pass
   with no change.
2. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.
3. The main session checks with `grep` that `LiveView` and `LibraryView` make no `MusicIndexClient`, and that the
   app makes one `MusicIndexClient`.
4. The main session checks with `grep` that `PlayerView` shows `LiveDot` only in the branch of a live item.

### Visual

A person must examine these items on an iPhone. The live node must run stophammer ADR 0120. Report each item as open.

1. With no follow, the Live tab shows the line of the constraints.
2. After a follow of an artist with a live item, **Live now** shows the row with the dot and **Live now**. The
   other sections show no red.
3. A tap on a row of **Live now** plays the stream. The player shows the dot. A row with no stream has no **Play**.
4. On an HLS live item, a seek back past the offset removes the dot. **Go live** brings it back.
5. **New from your artists** opens a release page.
6. The Library shows each follow in its section. A tap on a station plays it, with no dot.
7. The dot is #ff453a in dark mode and #d70015 in light mode. It does not pulse. VoiceOver reads "Live now".
8. With no network, the Live tab keeps its rows and shows "musicindex is not available".

## Escalation

Stop and report, with no further change, in these conditions:

- `playLiveItem` needs a second station path or a change of the stall rules.
- `TrackInfoModel` cannot take the event of a live item without a change of a Core file.
- A rule of `LiveTab` or `FollowedFeeds` is not sufficient.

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
