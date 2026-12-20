# Library Podcasts Task 001: The Library Keeps Podcasts In Their Own Segment

Owner: musicindex ADR 0151 R-LIBPOD-1 to R-LIBPOD-7, in `~/build/musicindex/docs/adr/`. The crate part is
musicindex-lib `docs/tasks/api-task-065.md`. Read both before you start. Rainbrook pins musicindex-lib `bdee525`, and
`Vendor/musicindex-ffi` is built.

Status: done.

## Goal

The Library has five segments from the crate: Artists, Releases, Tracks, Playlists, Podcasts. Podcasts has the views
Shows and Episodes. A tap on a show opens a page with its saved episodes. The app only shows the lists of the crate.

## Changes

1. Segments. `Rainbrook/LibraryView.swift` gets its segments from `LibraryListsView.segments`, in that sequence.
   Remove `LibraryList.ordered` in `Rainbrook/Core/LibraryPresentation.swift` if no other code uses it. The first
   segment that opens is the first segment of the crate.
2. Segment row form (R-LIBPOD-1 items 3 and 4). Use the `scrolls` form of `Rainbrook/SegmentedControl.swift` only
   when the five labels do not fit with fixed widths. The measure is ADR 0051 R-SEG-1 item 5: the widest label, plus
   4 pt at each side, times the number of segments, against the width of the row.
   - Put the measure in `Rainbrook/Core/` as a pure function that takes the label widths and the row width. Test it
     in `Tests/RainbrookCoreTests/` at the width 375 pt and at the width 402 pt.
   - The app measures the labels with the font of the control, `.subheadline` with the weight `.semibold`.
3. Podcasts segment. Show a `SegmentedControl` with `LibraryPodcastsView.views` ("Shows", "Episodes") below the
   segment row. A selection sends `LibraryEvent.podcastView(view:)`. The view that shows is
   `LibraryPodcastsView.view`.
   - Shows: one row for each `LibraryShowRow`, in the order of the crate. Reuse the release row of the Library.
   - Episodes: one row for each episode, in the order of the crate. Reuse the track row of the Library.
   - Do not filter, merge or sort a list (R-LIBPOD-6 item 3). Add no sort, reverse or view control (R-LIBPOD-7).
4. Empty state. When `shows_empty` is true, Shows shows "Add a show or an episode with More." When `episodes_empty`
   is true, Episodes shows "Add an episode with More." Use the empty state view of the other Library segments.
5. Show page. A tap on a show row opens the Library page of the show. It lists
   `LibraryModel.showEpisodes(feedGuid:)` in the order of the crate. Reuse the Library release page if it can take a
   list of tracks. Else make the smallest page that reuses the track row. The text below the list says "1 episode" or
   "N episodes" (musicindex ADR 0149 R-PODSEARCH-1 item 6). A tap on an episode plays it with the page list as the
   context, as a release page does.
6. Test data. Add the launch argument `-RainbrookUITestPodcasts` to `Rainbrook/Core/UITestLaunchData.swift`, as
   `-RainbrookUITestPlaylist` does. With `-RainbrookUITestData`, it adds to the Library:
   - the saved show "Alpha Test Show" (group `podcast`, host "Test Host"), with 2 episodes:
     "Alpha Episode Old" (pub date 2026-01-01) and "Alpha Episode New" (pub date 2026-06-01).
   - one saved episode "Beta Episode Middle" (pub date 2026-03-01) of the show "Beta Test Show", host "Test Host",
     with no saved show.
   - Each audio URL is on `https://private.invalid/`. Use the group `podcast` and the field `pubDate`.
   Add a core test that the reset stores these records, as `testResetStoresTheTestPlaylistInTrackOrder` does.
7. UI test. Add `testLibraryPodcastsSegment` to `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`. Launch with
   `-RainbrookUITestData` and `-RainbrookUITestPodcasts`. Check:
   - The Library segment buttons are "Artists", "Releases", "Tracks", "Playlists", "Podcasts", in that sequence from
     left to right.
   - Artists has no "Test Host". Releases has no "Alpha Test Show". Tracks has no "Alpha Episode New".
   - Podcasts opens Shows. The rows are "Alpha Test Show", then "Beta Test Show".
   - Episodes: the first row is "Alpha Episode New", then "Beta Episode Middle", then "Alpha Episode Old".
   - A tap on "Alpha Test Show" opens its page with the two Alpha episodes and the text "2 episodes".
   - Attach screenshots with `attach(app, NAME)`: `library-artists`, `library-podcasts-shows`,
     `library-podcasts-episodes` and `library-podcast-show-page`.
   - Call `auditAccessibility(of:screen:)` on Shows, Episodes and the show page. Do not edit
     `AccessibilityAuditBaseline.swift`. The main session adds the new lines after a run on x86sim.

Do not change `docs/`, `AGENTS.md` or the `Vendor/` folder. The main session edits the Rainbrook ADRs.
If the crate does not give a list or an order that this task needs, stop and report it. Do not add the list in the
app.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Segmented control | extend | Rainbrook/SegmentedControl.swift | The Library uses the scroll form when the labels do not fit. |
| Library view | extend | Rainbrook/LibraryView.swift | It gets the segments and the Podcasts views of the crate. |
| Library list order | reuse | Vendor/musicindex-ffi | The crate gives the segments, the lists and their order. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | It gets the podcast records. |

## Acceptance Criteria

Mechanical:

1. `swift build --build-tests` passes. The new core tests pass: the measure at 375 pt and 402 pt, and the reset with
   the podcast records.
2. The app builds with the `xcodebuild` command of `AGENTS.md`. The UI test bundle builds with `build-for-testing`.
3. No Library code in `Rainbrook/` sorts or filters a list of the crate. The review reads the diff for this.

The main session runs the UI test on x86sim.

Visual, by the main session: the screenshots of item 7, and the segment row on the smallest phone.

## Rules For The Delegate

- Write code comments and the empty state words in Simplified Technical English:
  `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree.
- `/tmp` is a RAM disk. Put build output in `.build/`.

## Result

- ChatGPT (`gpt-6.2-sol -e medium`) wrote the code and the tests. The main session read the diff.
- Gate: 595 tests, all checks passed. The app and the UI test bundle build.
- UI test `testLibraryPodcastsSegment` on x86sim: the flow passed. The audit found 14 new issues on the three new
  screens. `AccessibilityAuditBaseline.swift` records them with their cause.
- Screenshot of the Shows view: `library-podcasts-shows.png` in the attachments of the UI test run.
- Open, visual: on the 402 pt phone of x86sim, the segment row scrolls. The core test uses assumed label widths, and
  with those widths the labels fit at 402 pt. A person must examine the row on a 375 pt phone and on a 402 pt phone.
