# Library Move Visual Checks, 2026-12-10

This report is for the Library move packet (`docs/tasks/library-task-001-lib-library-model.md`). It makes no rule.
It is advisory.

The main session did each check in this report on the x86sim phone p3 with the build `a774221`. The app binary
contains the stamp `a774221`, and the build has no "-dirty" stamp. The app uses musicindex-lib `0dcc4b7`.

The phone has no internet. The main session sent the musicindex responses and the images to the app through the mocks of
x86sim. A result in this report is an agent result. It is not the check of a person, and each visual criterion
stays open for a person.

## Library Data

The app read the `library.json` file of the earlier build. Its Library had four releases: Digital Dust, Bush Storm
and two private feeds. The app wrote the file again in the lib format. Then the app read the file again with no
loss of rows.

## Library Segments

The owner is task criterion 1 of §Visual Criteria.

| Screen | Dark | Light | Agent result |
| --- | --- | --- | --- |
| Releases segment | `dark-library-releases.png` | `light-library-releases.png` | Pass |
| Artists segment | `dark-library-artists.png` | `light-library-artists.png` | Pass, see §Observations |
| Tracks segment | `dark-library-tracks.png` | `light-library-tracks.png` | Pass |
| Playlists segment | `dark-library-playlists.png` | `light-library-playlists.png` | Pass |
| Release page, row label "In Library" | `dark-release-page.png` | `light-release-page.png` | Pass |
| Saved filter page, help text | `dark-filter-help.png` | `light-filter-help.png` | Pass |
| Saved filter page, error for `rain` | `dark-filter-error-rain.png` | `light-filter-error-rain.png` | Pass |

Each path is in `docs/reviews/2026-12-10-library-move/`.

In `dark-library-playlists.png`, the public playlist images had not loaded. They show the placeholder. The light
screenshot shows the images.

The release page screenshots also show the header action row of commit `c492368` (ADR 0048 item 32).

## Follow

The owner is task criterion 2 of §Visual Criteria.

| Screen | Dark | Light | Agent result |
| --- | --- | --- | --- |
| Artist page Angels Junk after Follow | `dark-artist-following.png` | `light-artist-following.png` | Pass |
| Label page Sir Libre Records after Follow | `dark-label-following.png` | `light-label-following.png` | Pass |
| Curator page zaza after Follow | `dark-curator-following.png` | `light-curator-following.png` | Pass |
| Artists segment with the followed label | `dark-artists-followed.png` | `light-artists-followed.png` | Pass |
| Playlists segment with the followed curator | `dark-playlists-followed-curator.png` | `light-playlists-followed-curator.png` | Pass |

After the three taps, `follows.json` had three follows: `artistName` "angels junk", `artistPublisher` for Sir Libre
Records and `curator` for zaza. After the check, the main session removed the three follows through the app. The
file then had no follow.

## Screen Changes From The Lib Differences

The main session found no screen change that comes from one of the five permitted lib differences.

- Each release of the Library had a correct audio URL. Thus no screen showed `unplayableRelease`.
- The segments had not sufficient rows to show an `order_key` difference in the A to Z sorts.
- The followed feeds of the three follows showed on the Library rows with no change of name.

## Observations

These items are not changes of the Library move. The orchestrator makes the decision for each item.

1. The Artists segment shows Bush Storm as "Unknown artist". The release page of Bush Storm shows the credit
   "Under The Mulga Groove" as a link to a name artist page. The lib function `release_artist`
   (`publisher/src/release_artist.rs`) gives `NoArtist`, because the one publisher row has no role agreement. The
   credit is not the same as the publisher name "UnderTheMulgaGroove". The live row and the stored row are the same.

   Before the move, the Swift code called the same function through the binding (`releaseArtistRow`). Thus the
   result did not change.
2. The Artists segment puts "Unknown artist" in a different section with no heading. The space above that section
   is the same height as a section heading. `ListControls.swift` made the same trailing section before the move.
3. The label page of Sir Libre Records shows the type word "Artist", and the app stores the follow as
   `artistPublisher`. Search shows the same feed as "Label".
4. The curator page of zaza shows the heading "Playlists" with no rows. The curator feed lists 27 music feeds. The
   move did not change the curator page (`BrowserPages.swift`).
5. After a search error, a second search with the same text sends no new read to musicindex. A changed text sends a read.
6. One time, the app process stopped after a search text and the Return key. x86sim recorded no crash report. The
   main session did the same steps again, and the app did not stop.
7. A tap on a segment or a tab during a page change had no effect. A second tap worked.
