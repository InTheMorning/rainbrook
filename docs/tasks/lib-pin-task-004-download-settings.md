# Lib Pin Task 004: Download Settings For Music And Podcasts

This is Block B of the app steps for musicindex-lib `2874c51`. The app already uses that revision.

Settings › Library gets the groups Music and Podcasts. Each group has **Auto-download** and **Wi-Fi only**. The crate
makes each decision. Swift stores the values, gives the network kind, starts the system tasks and shows the texts.

The owners are in `/home/citizen/build/musicindex/docs/adr/`. Read these rules first. Do not change that repository.

- ADR 0177, all of the section "Decision".
- ADR 0174 R-NOTICE-2 and R-NOTICE-6 items 7 and 9.

`/home/citizen/build/musicindex-lib/api/README.md` §Downloads and Library gives the sequence of the events.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Settings type and texts | reuse | Vendor/musicindex-ffi/MusicIndexFFI | `DownloadSettings`, `defaultDownloadSettings` and `downloadSettingsView` give the values and the texts. |
| Settings store | extend | Rainbrook/Core/DownloadWhatYouAddSetting.swift | It has the old key. It becomes the store of the four values. |
| Settings screen | extend | Rainbrook/LibrarySettingsView.swift | It has the one old switch. |
| Network monitor | extend | Rainbrook/NetworkPathMonitor.swift | It gives each path. It needs the value `isExpensive`. |
| Download model | extend | Rainbrook/DownloadModel.swift | It sends the events and starts the system tasks. |
| Download effects | extend | Rainbrook/Core/DownloadEffects.swift | It must give `needsUnmetered` to the start function. |
| Library effects | extend | Rainbrook/Core/SearchListRunner.swift | `LibraryIO` ignores the effect `download` now. |
| Library undo | extend | Rainbrook/Core/UndoPills.swift | `libraryRestorationEvents` must restore an episode of a saved show. |
| Track row | extend | Rainbrook/ListControls.swift | `LibraryItemLabel` gets the line with the reason. |

## Work

### The settings

1. Replace `DownloadWhatYouAddSetting` with one store of `DownloadSettings`. Rename the file and its type.
   - **Auto-download** of Music uses the old key `downloadWhatYouAddKey()`, so an old value stays (R-DLSET-2).
   - The other three values have new keys. A missing value has the default of `defaultDownloadSettings()`.
2. `LibrarySettingsView` draws the two groups from `downloadSettingsView`. Use its headings, labels and help texts.
   Each change is stored at once, goes to `DownloadModel` with `.settings` and to the Library with
   `.autoDownloadPodcasts`.
3. The row **Library** of the Settings root shows `libraryValue` (`Rainbrook/Core/SettingsRoot.swift`). It must be
   correct after the person comes back from the screen.
4. Remove each app text that no code uses after this change. Use `scripts/check-strings.py --update`.

### The events

5. Send `.settings` and `.network` to the download model before `.launch`, and each new value after that. Delete the
   interim values in the `init` of `DownloadModel`.
   - Not satisfied is `none`. An expensive path is `metered`. Each other satisfied path is `notMetered`. Put this
     selection in `Rainbrook/Core/`. Low Data Mode keeps `allowsConstrainedNetworkAccess = false`.
   - Before the first path of the monitor, the kind is not known. Then send no `.network` event.
6. Send `.appPaused` before `.launch` when the system starts the app in the background. Send `.appPaused` when the
   scene phase becomes `background`, and `.appResumed` when it becomes `active`.
7. Give `podcastTrackGuids()` of the Library to `.launch`. Do not read the Library file a second time at each start.
   `RainbrookApp` makes the Library model before the first screen. If the background start of the URL session can come
   first, find how the app can still give the GUIDs, and report the solution.
8. Give `needsUnmetered` of `.startDownload` to the system request: `allowsExpensiveNetworkAccess = !needsUnmetered`.
   Each subsequent range request and the full request of the same download keep the condition, also after a new start of
   the app. A test must prove the value that the request gets.

### The downloads

9. **Add to Library** makes its jobs with `autoDownloadJobs(items:)` when the action is not **Download**. The crate then
   applies the setting of the type. The app must not read the setting itself for this. Keep the filter
   `TrackSources.playable` for each job.
10. `LibraryEffect.download(tracks:)` makes jobs and sends `.enqueue`. This comes after the two save effects. It applies
    to a public show and to `applyPrivateFeed`.
11. Send `.autoDownloadPodcasts` at the start, after each change of the setting, and after `changeBase`.

### The reason

12. A track row that shows the state icon shows `waitReason` on its own line below the other text lines, in the
    secondary text color (R-WIFI-3 item 3). The row is taller when this line shows, and no text is cut.
13. The accessibility label of the icon uses `libraryItemWordWithReason`. The button of a release page
    (`ReleaseStateIcon`) uses it with `releaseWaitReason` (R-WIFI-3 item 5) and shows no reason on the screen.
    Look also at the player menu.

### The removal of an episode

14. The removal of one or more episodes of a saved show keeps the show (R-KEEPSHOW-1). The crate does this for
    `.removeTrack`. **Undo** sends `.restoreEpisodes` with the show record from before the removal and the GUIDs of only the
    episodes that this action removed. It sends no `.removeRelease` and no `.addRelease` for a show that is still saved. Each
    undo data of a Library removal thus keeps the removed track GUIDs.
15. Keep `removedEpisodes` when the app copies a `LibraryRelease`. Examine each `LibraryRelease(` in `Rainbrook/`.
16. A saved show can have no episodes. Its row stays in the Library, and its page stays open. The page of a show with no
    episodes shows one short empty text in the area of the episodes. Search `Localizable.xcstrings` for a text that fits
    first. The public show page and the private show page must both be correct.
    `PrivateReleasePage.swift` closes only when the release is gone.

Do not change the ADRs, `AGENTS.md` or the runbooks. The main session does that. Do not add a rule to Swift that the
crate has. If a rule and this task disagree, stop and report.

## Acceptance criteria (mechanical)

1. A host test of the store: an old value `true` gives Music on and Podcasts off. With no value, the two are off.
   **Wi-Fi only** is on for each type.
2. A host test gives the network kind for a path that is not satisfied, expensive, constrained and usual.
3. A host test proves that the start function gets `needsUnmetered`, and that a range request keeps the condition.
4. A host test of the value of the row **Library** for the four combinations.
5. A host test removes one episode of a saved show with three episodes, and the show stays with two. The undo events
   give the same Library as before. A test also covers the last episode, and a second episode that a different action
   removed earlier: it stays removed.
6. A host test proves that `LibraryIO` gives the tracks of `.download` after the save effects.
7. `grep -rn 'DownloadWhatYouAddSetting' Rainbrook Tests` gives no result.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual)

The main session does these checks on a simulator, at the default text size and at an accessibility size.

1. Settings › Library shows the two groups and the four switches. Each text is complete.
2. The row **Library** of the Settings root shows the correct value after a change.
3. The page and the row of a show with no episodes are correct.

The line "Waits for Wi-Fi" needs an iPhone on a mobile network. This check is for the operator.

## Constraints

- Do not commit. Leave the change in the working tree.
- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not delete files with a wildcard. Put temporary files of more than 100 MB in `.build/`.
- Do not change `Vendor/`, `scripts/` or a different repository.
- Write no URL of a private feed in a log.
