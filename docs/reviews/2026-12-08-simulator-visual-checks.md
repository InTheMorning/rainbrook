# Simulator Visual Checks, 2026-12-08

This record gives the results of a screenshot walk in the iPhone simulator. It is advisory. It closes no visual gate.
A person must do each visual check on an iPhone. Each gate stays open until a person completes that check.

## Version And Method

- Version: commit `62323f9`, Debug, for the iPhone simulator. The commit is after `fd59543`, as the task asks.
- Phone: iPhone 17 Pro simulator, iOS 27.2, portrait, dark appearance.
- Command:

  ```bash
  /etc/aiwrap-x86sim tool xcodebuild -project Rainbrook.xcodeproj -scheme Rainbrook -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath /home/citizen/build/xcode/rainbrook/.build/x86sim-dd CODE_SIGNING_ALLOWED=NO APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO build
  ```

- Network: the simulated phone has no Internet connection. The walk used a replay method:
  1. The simulator records each URL that the app opens.
  2. The host downloads each URL that did not open with `curl`.
  3. A mock with a pattern for only that URL gives that body to the app.

  Thus the musicindex data is the data of 2026-12-08 from the server. The app received it through mocks.
- Limit of the method: the downloads use a background `URLSession` (`Rainbrook/DownloadModel.swift`). That session
  operates out of the app, so the mocks do not receive its connections. A download stays at 0 percent.

### Test Data

The walk added these test data. Each test name starts with "TEST" or uses the host `private.example.test`.

- Live items: three "TEST Shadowplay" items (live, not started, ended) on the feed of "Burnt Paradise"
  (`710db032`). The live server had no live items for the follows during the walk.
- A test `unconfirmed_publisher` value (Pyrohawk) on the playlist "Songs that I like" (`9d6c5cbf`). This shows the
  "unverified link" note.
- Three private feeds at `https://private.example.test/music.xml`, `talk.xml` and `nomedium.xml`. Their enclosures
  point to an mp3 file that plays.

## Results

Each result applies only to the simulator. "Pass" means that the screenshot agrees with the criterion. It does not
close the gate.

### 1. Search List (`17e5f8a`)

Source: `rainbrook-search-list-brief.md` in musicindex-research, §Visual.

| Criterion | Result | Proof |
| --- | --- | --- |
| A search gives the same rows in each scope, and "All" shows the groups. | Pass | "All" shows Releases, Tracks and "Artists and labels" (01, 02). The Releases scope with the Relevance sort agrees with the server sequence (03). |
| Each sort gives the expected order. A to Z ignores case and accents. | Pass | The sort menu shows Relevance, A to Z, Z to A, Newest and Oldest (05). "Sông Cái" sits between "Sheets of Rain" and "Stand in the Rain". "DELICACY" comes before "Donegal" (06, 07). Z to A gives the opposite sequence (08). On Tracks, Newest and Oldest agree with `pub_date` (09, 10). |
| A scroll to the end loads more rows with no jump. | Pass, movement needs a person | The count changes to "40 or more". The last row of page 1 sits directly above the first row of page 2 (04). A screenshot cannot show the movement. |

### 2. State Icons (`a20ed59`)

Source: `library-download-icons-app-brief.md` in musicindex-research, §Visual.

| Criterion | Result | Proof |
| --- | --- | --- |
| The icons are in one column. | Pass | The Library mark and the download icon use one column in Library › Tracks (19, 31). |
| The downloading icon is a ring with a stop square. | Pass | The row shows the ring and the value "0 percent" (19). |
| The ring shows progress. | Needs a person | The background download session does not receive the mocks, so the ring stays at 0 percent. A phone with a network connection is necessary. |
| A tap on a downloading icon stops the download. | Pass | After the tap, the row shows "In Library" again, and no playback starts (20). |
| A tap on a failed icon starts the download again. | Needs a person | The failed icon did not show, because of the same cause. |
| A plus tap on a Search row adds the release. | Pass | The message "Added … to the Library" shows with Undo (15). |

### 3. Live Lists (`93b66ba`, `fd59543`)

Source: `rainbrook-live-lists-brief.md` in musicindex-research, §Visual.

| Criterion | Result | Proof |
| --- | --- | --- |
| The Live tab shows Live Now, Starting Soon, Recently Live and New from your artists. | Pass | The three live sections show the test items. "New from your artists" shows the server releases of the followed artist Angels Junk (13, 16). |
| An unfollow removes the rows of that feed at once. | Pass | After the unfollow of Shadowplay, its three rows went away immediately, with no new fetch (17). |
| The empty search screen shows Releases. | Pass | (14) |
| The field panel shows artist names for a typed prefix. | Pass | `artist:sh` shows Shadowplay and other names (11). A tap on a name puts `artist:Shadowplay` in the field (12). |

Screenshot 18 also shows Playlists › Public: the curator row of ChadF, and the "unverified link" note on a followed
playlist in "Other playlists".

### 4. Private Feed (ADR 0045 §Visual)

Sources: ADR 0045 §Visual, and `private-feed-rainbrook-brief.md` in musicindex-research, §Acceptance Criteria.

| Criterion | Result | Proof |
| --- | --- | --- |
| The Library title row shows the `plus` button at its leading side on each segment. | Pass | Artists, Releases and Tracks (21, 28, 31). |
| No `plus` button shows during a selection. | Pass | (22) |
| The sheet shows the field, Cancel and Add. Add is not active with an empty field. | Pass | (23) |
| A music feed shows in the Library with the mark "Private" and plays. | Pass, sound needs a person | The release row shows "Private" (26). Play starts "Demo One" in the mini player, and the app gets the mp3 file (27). The simulator cannot prove the sound. |
| A talk podcast shows in Releases with the type word "Show". | Pass | The row shows "Private" and "Show · Test Host" (28). |
| The episodes are on its page and not in Tracks. | Pass | The page shows two episodes (29). Library › Tracks shows no episode (31). |
| The show plays. | Pass, sound needs a person | A tap on episode 1 starts it in the mini player (30). |
| A feed with no medium tag shows the `NoMedium` text and adds nothing. | Pass | The alert says "This feed does not say what kind of feed it is." (24). Releases shows no new row (28). |

## Observations

These items are not confirmed Rainbrook defects. This record changes no code for them.

1. The Artists and Labels scopes of Search show 0 rows. The server rows have an empty `agreed_roles` list. The
   deleted Swift code used the same filter.
2. Newest and Oldest do not change the sequence of release rows in Search. The feed rows have no `pub_date`.
3. In a scope with no top section, a part of the first row can be behind the scope bar.
4. One time, the Labels scope button looked gray and did not become selected.
5. The curator row of ChadF shows the type word "Feed", not "Curator" (18). The index gives ChadF an empty
   `agreed_roles` list. This is a question for the musicindex data, not for Rainbrook.
6. The Library title row cuts the title "Library" to "L" when all buttons show (21, 28). The full title shows in
   select mode.
7. In tile view, the message "Added … Undo" uses one tile cell and wraps in a narrow column (25).
8. With the sort Newest, the private release (items of 7 and 8 December) sits below "Digital Dust" (6 December).
9. The private feed tracks show "Unknown artist" (31), but the release row shows "Test Band" from the channel
   `itunes:author` value (26).
10. Many rows in "Other playlists" in Playlists › Public show "Unknown artist".
11. Without a network connection, the track rows on a release page from the index did not operate.

## Screenshots

All files are in `2026-12-08-simulator-visual-checks/`, in the same folder as this record.

| File | Shows |
| --- | --- |
| `01-search-all-love.png` | Search, scope All, groups |
| `02-search-all-rain-publishers.png` | Search, scope All, "Artists and labels" group |
| `03-search-releases-rain.png` | Search › Releases, relevance |
| `04-search-releases-page-2.png` | Search, second page loaded |
| `05-search-sort-menu.png` | Search sort menu |
| `06-search-releases-a-to-z-top.png` | A to Z, top |
| `07-search-releases-a-to-z-accent.png` | A to Z, accents and capital letters |
| `08-search-releases-z-to-a.png` | Z to A |
| `09-search-tracks-newest.png` | Tracks, Newest |
| `10-search-tracks-oldest.png` | Tracks, Oldest |
| `11-search-field-panel-artist-names.png` | Field panel with artist names |
| `12-search-field-panel-name-applied.png` | Field after a name tap |
| `13-live-sections-top.png` | Live, top sections |
| `14-search-empty-releases.png` | Empty search, Releases |
| `15-search-row-plus-added.png` | Plus tap on a Search row |
| `16-live-sections-bottom.png` | Live, "New from your artists" |
| `17-live-after-unfollow.png` | Live after an unfollow |
| `18-public-curator-and-unverified-link.png` | Playlists › Public |
| `19-library-tracks-downloading-icon.png` | Downloading ring |
| `20-library-tracks-after-stop-tap.png` | After the stop tap |
| `21-library-releases-plus-button.png` | `plus` button in the title row |
| `22-library-select-mode-no-plus.png` | Select mode, no `plus` button |
| `23-add-feed-sheet-empty.png` | Add Feed by URL, empty field |
| `24-add-feed-no-medium-text.png` | `NoMedium` alert |
| `25-private-music-added-tile-message.png` | Added message in tile view |
| `26-private-music-release-row.png` | Private music release row |
| `27-private-music-playing.png` | Private music track plays |
| `28-private-talk-show-row.png` | Talk show row with "Show" |
| `29-private-talk-show-page.png` | Talk show page with episodes |
| `30-private-talk-episode-playing.png` | Episode plays |
| `31-library-tracks-no-episodes.png` | Library › Tracks with no episode |
