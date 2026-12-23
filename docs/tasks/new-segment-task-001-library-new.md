# New Segment Task 001: The Library Segment New, The Dot, The Tab Badge And Mark As Heard

Owner: musicindex ADR 0155 R-NEW-1, R-NEW-4, R-NEW-6 to R-NEW-10, at musicindex commits `78786a4` and `3d5cdb6`.
The crate part is musicindex-lib `1113e47`, tasks `docs/tasks/api-task-072.md` and `docs/tasks/api-task-073.md` in
`../musicindex-lib`. Read the "Decisions" and "Review Fixes" sections of the two tasks first.

Status: done. The 3 UI tests passed on x86sim. Task 003 (`docs/tasks/new-segment-task-003-release-follow-item.md` in commit `4873cdc`) added the
release **Follow** item.

The main session already changed `lib_revision` in `scripts/build-musicindex-ffi.sh` to `1113e47`. Do not change it.
The binding breaks at each exhaustive `switch` on the new variants. That is intended.

## Not In This Task

- The **Follow** item of the release page ⋯ menu (R-NEW-2 item 3). A later lib commit gives it through
  `pageActions`.
- A save of the follows file at background. A later lib commit gives `SaveFollows` at `LibraryEvent::AppPaused`.
  This task only makes sure that the app sends `.appPaused` to the Library model when the scene goes to the
  background, and `.appResumed` when it comes back, if the app does not already do that.
- The Rainbrook ADR 0037 text. The main session changes it.

## Work

1. Binding breaks. Build and correct each compile error of the new binding:
   - `LibrarySegment.new`, `RemovedItem.heard`, `TrackRowAction.markHeard`, `TrackRowPlace.new`,
     `FollowKind.release`.
   - `LibraryEvent.clock` has the new field `daySecs`/`dayStartSecs` (see the generated Swift name). Give the start of
     the local day in Unix seconds: `Calendar.current.startOfDay(for: Date()).timeIntervalSince1970`.
   - `LiveTabView.newReleases` is gone, and `LiveTabEvent.open` and `.follows` have no `artistKeys`. Remove the Live
     section **New from your artists** and each piece of code that only served it (`artistKeys` in
     `Rainbrook/FollowsModel.swift`, the section in `Rainbrook/LiveView.swift`, the tests that name it). Delete dead
     code. Do not keep it (R-NEW-9).
2. The segment New (R-NEW-1, R-NEW-4). In `Rainbrook/LibraryView.swift`, add `case .new` to the segment switch and
   to `title(of:)`. The title is "New" with the count after it when `lists.new.count > 0`, for example "New 4". The
   view is a new file `Rainbrook/LibraryNewView.swift`:
   - A `List` with one section for each `NewSection`, with `headingText` as the heading.
   - Each `NewRow`: the image of `imageUrl` (use the image view that the Library release rows use), `title`,
     `subtitle`, and a blue dot at the trailing edge. The dot color is `#0A84FF` (R-NEW-7 item 4). Use a token or
     an existing constant if one has this value; else add one named constant. The dot is hidden from the screen
     reader. The row's accessibility label is `accessibilityLabel` from the crate (R-NEW-7 item 5). The row has the
     accessibility identifier `new-row-<id>`.
   - A tap opens `pageOpen` (a `FeedPageEvent`). Use the path that already opens a page from a `FeedPageEvent` or a
     feed GUID in the Library (search `Rainbrook/BrowserPages.swift` and the Library route links). Do not write a
     second page router.
   - The empty state when `count == 0`: one line of text "No new music yet. Follow an artist, a release or a
     playlist, and new items show here." (R-NEW-1 item 4).
3. Mark as Heard (R-NEW-10).
   - Slide to the left on each New row: only **Mark as Heard**, and a full slide does it. The button shows the SF
     Symbol `ear`, icon only, with the label "Mark as Heard" for the screen reader, and the gray `#636366`. Follow
     the slide button style of musicindex ADR 0154 R-SLIDEICON-1 that `Rainbrook/TrackRowActions.swift` already
     uses. A track row keeps the slide to the right of ADR 0152 R-SLIDE-1 as the Library track rows have it.
   - The ⋯ menu of a track row (`NewRowKind.track`): call `MusicIndexFFI.trackRowActions` with place `.new` and the
     download state of the track, as `Rainbrook/LibraryView.swift` near line 458 does for place `.list`. Reuse the
     `.trackRowActions(...)` modifier and the existing perform code for each action. Add the action `.markHeard`.
   - The ⋯ menu of a release row, a playlist row and a curator row: the items of `NewRow.menu` (only `markHeard`).
   - The `.markHeard` action sends `LibraryEvent.markHeard(rowId:)` and shows the undo pill with `RemovedItem.heard`
     through `UndoCenter`, as the other removals do. The pill text and the undo word come from the crate. The undo
     sends `LibraryEvent.undoMarkHeard(rowId:)`. No confirmation.
   - The ear glyph in the menu uses the text color of the menu (ADR 0154 R-SLIDEICON-2). Put the glyph mapping of
     `markHeard` where the other track row action glyphs are mapped.
4. The tab badge (R-NEW-7 item 3). In `Rainbrook/RootView.swift`, the Library tab gets `.badge(count)` with
   `lists.new.count`, and no badge at 0. The accessibility value of the badge is `badgeLabel`, if SwiftUI lets the
   app set it; else leave the system reading.
5. The dot on page rows (R-NEW-7 item 2). A track row of a release page and of a playlist page
   (`Rainbrook/BrowserPages.swift`) shows the same blue dot at its trailing edge when
   `lists.new.newTrackGuids` has its track GUID. Its accessibility label gets ", New" at its end. Make the dot one
   small view in `LibraryNewView.swift` and use it in the two places.
6. The play time (R-NEW-6, decision 7 of api task 073). The player sends
   `LibraryEvent.played(trackGuid:playedMs:durationMs:)` for the current track with the play time since the last
   `played` event of that track. Send it each 5 s of play, and at a pause, a stop, a seek and a change of the
   track. Use the existing periodic time path of `Rainbrook/RadioPlayer.swift`; do not add a second timer if one
   exists. Only a track with a track GUID sends it. A station or a live item sends nothing.
7. The reads (R-NEW-8 item 4). `LibraryEvent.readFollowedFeeds` must run at app start and when the Library tab opens.
   The crate stops a second read within 15 minutes, so the app does not keep its own timer for it. Remove an
   app-side one-hour limit if one exists.
8. UI test data. Extend `UITestIndexHTTP` and `UITestLaunchData` (see the `artistDownloadsArgument` pattern) with a
   new argument `-RainbrookUITestNewItems`. It stores a follows file with one followed artist that has `knownGuids`
   and `newItems` with: one release row ("Test Artist · Album · 3 tracks" or the text that the crate gives), and one
   track row. Use the JSON form of decision 7 of api task 072, with `added: true`, and put the release and the track
   into the stored Library so that the rows show (decision 6 and review fix 4 of api task 073).

## Tests

- Host tests in `Tests/RainbrookCoreTests/` for each new helper with logic (the segment title with the count, the
  play time slices of item 6, the follows fixture of item 8 decodes and gives two rows).
- UI test in `UITests/RainbrookUITests/` (a new file `LibraryNewUITests.swift`, same pattern as
  `LibraryPlaylistsUITests.swift`):
  - `testNewSegmentShowsRowsDotAndBadge`: launch with the new argument, open Library. "New" is the first segment.
    The two rows show. The Library tab has the badge. A tap on the track row opens its release page, and that track
    row shows the dot.
  - `testMarkAsHeardRemovesRowWithUndoPill`: slide a New row to the left. One button "Mark as Heard" shows. A tap
    removes the row and shows the pill "Marked as heard". Tap "Undo"; the row comes back.
  - `testLiveHasNoNewFromYourArtists`: open Live > My Stations. No text "New from your artists".
  Each test calls the accessibility audit as the other UI tests do. Do not change
  `AccessibilityAuditBaseline.swift`. The main session runs the UI tests on the simulator.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library segments view | extend | Rainbrook/LibraryView.swift | The case `new` and its title. |
| Track row ⋯ menu and slide actions | extend | Rainbrook/TrackRowActions.swift | The action `markHeard`, its glyph and the place `new`. |
| Undo pill | reuse | Rainbrook/UndoCenter.swift | The removal `heard`. |
| Library actions | extend | Rainbrook/LibraryActions.swift | The perform of `markHeard`, if the actions go through it. |
| Page track rows | extend | Rainbrook/BrowserPages.swift | The dot on a new track. |
| Tab bar | extend | Rainbrook/RootView.swift | The Library badge. |
| Player | extend | Rainbrook/RadioPlayer.swift | The `played` event. |
| Follows and Live model | extend | Rainbrook/FollowsModel.swift | Remove the artist keys of the Live tab. |
| Live tab view | extend | Rainbrook/LiveView.swift | Remove the section. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | The new items fixture. |
| New segment view | new | Rainbrook/LibraryNewView.swift | Searched Rainbrook/ for a list of NewRow or of mixed release and playlist rows with headings: none. |

## Checks

- Run `scripts/check.sh` from the repository root with
  `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1`. It must print "All checks passed".
- Do not run the simulator. Do not commit. Do not stage `.claude/`.
- Write comments and prose in ASD-STE100 (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put large files in `.build/` and delete your temporary files.

## Result

The Library opens on **New**. The segment shows the new rows and their count. The Library tab shows a count badge.
**Mark as Heard** removes items from **New** and shows **Undo**. Release and public playlist pages show a blue dot on new tracks.

The player sends the play time, and the app reads the followed feeds at startup and when the Library tab opens.
**My Stations** has no **New from your artists** section.

`scripts/check.sh` printed `==> All checks passed`. The gate ran 615 host tests and built the iPhone app.
The UI test sources passed the iPhone SDK type check.

### Open points

- The main session ran the 3 UI tests on x86sim. They passed after 22 new baseline lines and one corrected line.
- The system supplies the badge text for VoiceOver.
- The shared icon map needs the meaning **Mark as Heard** with the SF Symbol `ear`.
- A subsequent binding revision supplies the release follow control and saves follows when the app enters the background.

### Changed files

- `Rainbrook/BrowserPages.swift`
- `Rainbrook/Core/ActionMessage.swift`
- `Rainbrook/Core/BrowserRoute.swift`
- `Rainbrook/Core/LibraryPlatform.swift`
- `Rainbrook/Core/LibraryPresentation.swift`
- `Rainbrook/Core/LibraryRequests.swift`
- `Rainbrook/Core/SearchListRunner.swift`
- `Rainbrook/Core/SlideGlyph.swift`
- `Rainbrook/Core/TrackPlayTime.swift`
- `Rainbrook/Core/UITestIndexHTTP.swift`
- `Rainbrook/Core/UITestLaunchData.swift`
- `Rainbrook/FollowsModel.swift`
- `Rainbrook/LibraryActions.swift`
- `Rainbrook/LibraryNewView.swift`
- `Rainbrook/LibraryView.swift`
- `Rainbrook/LiveView.swift`
- `Rainbrook/RadioPlayer.swift`
- `Rainbrook/RainbrookApp.swift`
- `Rainbrook/RootView.swift`
- `Rainbrook/TrackRowActions.swift`
- `Rainbrook/UndoCenter.swift`
- `Tests/RainbrookCoreTests/LibraryRunnerTests.swift`
- `Tests/RainbrookCoreTests/LibrarySegmentTests.swift`
- `Tests/RainbrookCoreTests/SearchListRunnerTests.swift`
- `Tests/RainbrookCoreTests/SearchPodcastsTests.swift`
- `Tests/RainbrookCoreTests/TrackPlayTimeTests.swift`
- `Tests/RainbrookCoreTests/UITestLaunchDataTests.swift`
- `UITests/RainbrookUITests.xcodeproj/project.pbxproj`
- `UITests/RainbrookUITests/LibraryNewUITests.swift`
- `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`
- `docs/tasks/new-segment-task-001-library-new.md`
