# Icon Column Checks, 2026-12-11

This report is for [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15 and
51. It makes no rule. It is advisory.

A result in this report is an agent result. It is not the check of a person, and each visual criterion stays open
for a person.

## Mechanical Criteria

`ItemRowTests` checks the source of the icon, the link arrow and the duration column. It also checks the width of the
duration column. The gate runs on Linux with no SwiftUI. Thus no test measures the layout, and the measurement below
replaces it.

## Test Data

Phone `p3` (iPhone 17 Pro, iOS 27.2) has no internet. The answers of the node come from the network mock. The
download queue, two audio files of the release and one audio file of a private release were written into the app data.
Thus this check does not prove a download.

The durations in the lists are 0:59, 3:05, 3:26, 12:40, 1:02:03 and no duration.

## The Center Of Each State Icon

The main session measured the icon in each visible row. The screenshots have one pixel for each point, so the
measurement can be incorrect by approximately one point.

| List | States | Center of each icon |
| --- | --- | --- |
| Search, [first part](2026-12-11-icon-column/search.png) and [second part](2026-12-11-icon-column/search-2.png) | Downloading, In Library, Downloaded, Queued | 239 points |
| [Tab **Tracks** of Search](2026-12-11-icon-column/browse-tracks.png) | Downloaded, Downloading, Queued, Not in Library, Download failed | 269 points |
| [Library, **Tracks**](2026-12-11-icon-column/library-tracks.png) | In Library, Downloaded, Queued, Download failed | 239 points |
| [Library, **Releases**](2026-12-11-icon-column/library-releases.png) | Downloading, In Library, partly downloaded | 322 points |
| [Release page](2026-12-11-icon-column/release.png) | Downloaded, Queued, Download failed, Downloading, In Library | 259 points |
| [Personal playlist](2026-12-11-icon-column/playlist.png) | Downloaded, Queued, Download failed | 259 points |
| [Up Next](2026-12-11-icon-column/up-next.png) | In Library, Queued, Download failed, Downloaded, Downloading | 291 points |

## Defects That The Checks Found

| Defect | Correction |
| --- | --- |
| In Search, the icon of a track row with **More** was 30 points to the left of the icons of the link rows. | The arrow of a link row uses the width of **More** in that list (`RowLink`). A tap on the arrow opens the page. |
| At the largest text size, the count "1 of 2" touched the ring and made the title narrow. | The count is below the second line at an accessibility text size ([screen](2026-12-11-icon-column/library-releases-largest-text.png)). |

During one scroll at the largest text size, the home screen process of the simulator started again. The app has no
crash report. The same steps did not cause it a second time. The cause is not known.

## Independent Review

A ChatGPT run (`gpt-6-astra`) examined the diff before the last correction. The main session examined each point.

| Point | Result |
| --- | --- |
| A large count can make the row too wide at an accessibility text size. | Corrected, with the second defect above. |
| A list with only "3:05" gets the width of "00:00", and the ADR did not say so. | The ADR now gives this minimum width. A subsequent page with a longer duration then does not move the icons. |

## Open

- A person examines the lists on an iPhone (ADR 0044 §Visual).
- The artist page and **New from your artists** use the same row view. The agent did not make screenshots of them.
