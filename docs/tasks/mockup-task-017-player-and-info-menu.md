# Mockup task 017: The source name, the info menu and no Settings on the player screen

- Decision: [ADR 0040](../adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 39 to 42 and 49 to 51,
  and its visual criterion for the player. musicindex ADR 0026 R-NOTICE-1 item 1 and ADR 0085 R-LINK-1 in
  `~/build/musicindex/docs/adr/`.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 9, fourth of four task packets.
- Depends on: [mockup task 015](mockup-task-015-page-and-info-models.md) (`InfoMenu`, `FeedResponse.websiteURL` and
  `FeedResponse.npub`) and [mockup task 016](mockup-task-016-page-views.md) (`SupportLinksSheet(title:links:)`). They
  are in the working tree and have no commit. Use their API. Do not change their files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The name of the source (item 40) comes from a new static function of `PlayerScreenModel`, in this sequence:
  1. A live item: the show name (`feedTitle`) with the episode name (`title`) below it. With no show name, the
     episode name only.
  2. A context of the queue: `PlaybackQueue.contextTitle`, with no subtitle.
  3. A station that plays or is selected: the station name, with no subtitle.
  4. Else "Rainbrook".
- The mini player keeps the track title and the artist of `TrackLines`. ADR 0040 item 2 points to "§The player
  screen item 2", and that item does not exist. Item 40 says that the mini player shows the source name. The track
  title is the information that the listener uses most. This point stays open in the plan for the operator.
- The values of **Now playing**:
  - The title is `TrackLines.title`.
  - The feed GUID is the feed GUID of the current queue item, else the `feedGuid` of the live item. A relay track of
    a station has no feed GUID, so its group has only the entries that need no feed.
  - The website, the npub and the RSS URL come from one read of `GET /v1/feeds/{guid}` (`.feed`) for that feed GUID.
    The read occurs when the feed GUID changes, not when the menu opens. A read error gives no values.
  - A live item has no URL of a live page in the API that Rainbrook reads. So **Open Live Page** does not show
    until a record gives a source. `InfoMenu` already hides an entry with no value.
- The values of **Station**: the name and the stream URL of the station that plays. `Station` has no website field,
  so the group has no **Website** entry.
- **Edit Station** opens `StationEditorView` for that station in a sheet over the player.
- A copy puts the text on `UIPasteboard.general` and shows "Copied" at the menu for 2 seconds, as R-NOTICE-1 item 1
  gives. The player screen does not show a toast.
- **Settings** stays at the top of the root screen of each tab (ADR 0040 item 3). The player screen loses its
  **Settings** button and the settings sheet.

## Goal

The navigation bar of the player shows the name of the source. The button row has the info button, which opens the
menu of item 49. The player screen has no **Settings** button. **Support links** opens the shared sheet with the
source name.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Player display rules | extend | Rainbrook/Core/PlayerScreenModel.swift | Add the static function of the source name. ADR 0040 item 48 puts the display logic in Core. |
| Info menu model | reuse | Rainbrook/Core/InfoMenu.swift | Task 015 gives the groups and the entries. |
| Feed read | reuse | Rainbrook/Core/MusicIndexAPI.swift | `.feed` with `FeedResponse.websiteURL`, `npub` and `feedURL`. |
| Support links sheet | reuse | Rainbrook/SupportLinksSheet.swift | Task 016 gives `SupportLinksSheet(title:links:)`. |
| Station editor | reuse | Rainbrook/StationEditorView.swift | **Edit Station** opens it. |
| Player view | extend | Rainbrook/PlayerView.swift | The title, the info button and no Settings. |
| Track data | extend | Rainbrook/TrackInfoModel.swift | It reads the feed of the current feed GUID and gives the values of **Now playing**. |

## Files to read

- ADR 0040 items 39 to 51. musicindex ADR 0026 R-NOTICE-1 item 1.
- Task 015 and task 016, and their files in `Rainbrook/Core/` and `Rainbrook/SupportLinksSheet.swift`.
- `Rainbrook/PlayerView.swift`, `Rainbrook/TrackInfoModel.swift`, `Rainbrook/RadioPlayer.swift` (the queue, the live
  item and the station), `Rainbrook/Core/PlayerScreenModel.swift`, `Rainbrook/Core/PlaybackQueue.swift`,
  `Rainbrook/Core/LiveTab.swift`, `Rainbrook/Core/Station.swift`, `Rainbrook/StationEditorView.swift`,
  `Rainbrook/StationsSection.swift` (how it opens the editor).

## Files to change

- Changed: `Rainbrook/PlayerView.swift`, `Rainbrook/TrackInfoModel.swift`, `Rainbrook/Core/PlayerScreenModel.swift`,
  `Tests/RainbrookCoreTests/PlayerScreenModelTests.swift`

## Do not touch

- All documents and `project.pbxproj`.
- The files of task 014, task 015 and task 016.
- `RootView.swift`, except where the build needs a change of a call.

## Constraints

### The navigation bar (items 39 and 40)

- The navigation title is the source name. A subtitle shows below it in the secondary style, in the principal
  place of the toolbar. VoiceOver reads the name and the subtitle as one element.
- The close button and **Up Next** stay.

### No Settings (item 42)

- Delete the **Settings** toolbar item, `showingSettings` and the `RainbrookSettingsSheet` modifier of the player.

### The info button and the menu (items 49 to 51)

- The button row has, in this sequence: the AirPlay button, the info button, **Support links** and **Boost**.
- The info button is a `Menu` with the icon `info.circle`, the name "Info" and a touch target of 44 points. It shows
  each group of `InfoMenu.groups(nowPlaying:station:)` as a `Section` with the group title.
- An `open` entry opens the URL with `openURL`. A `copy` entry copies the text and shows "Copied". `editStation`
  opens the editor.
- The info button is not active when `InfoMenu.isActive(nowPlaying:station:)` is `false`. It stays in the row (as ADR 0031 item 12 gives
  for **Support links**).

### Support links (item 37)

- The player calls `SupportLinksSheet(title:links:)` with the source name.

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlayerScreenModelTests`: the source name for a live item with a show name, a live item with no show name, a
   queue context, a station, and no source ("Rainbrook").
2. A search of `Rainbrook/PlayerView.swift` for `navigationTitle("Rainbrook")`, `settingsButton` and
   `RainbrookSettingsSheet` gives no result.
3. A search of `Rainbrook/PlayerView.swift` for `InfoMenu.groups` gives one result or more.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Play a station. The navigation bar shows the station name. The player has no **Settings** button.
2. Play a release from its page. The navigation bar shows the release name.
3. Play a live item. The navigation bar shows the show name with the episode name below it.
4. Tap the info button while a release track plays. The menu shows **Now playing: TITLE** with
   **Listing on musicindex.org** and the links that the feed has. No GUID shows.
5. Tap **Copy Stream URL** while a station plays. "Copied" shows at the menu.
6. Tap **Support links**. The sheet title is "Links of" and the source name.

## Escalation

Stop and report, with no further change, in these conditions:

- The API of task 015 or task 016 is different from its packet.
- The player cannot know the feed GUID of the current item from `RadioPlayer`.
- The removal of the Settings sheet from the player breaks a test of `scripts/check.sh` that names ADR 0040.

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
