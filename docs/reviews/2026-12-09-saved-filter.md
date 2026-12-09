# Saved Filter And Open iPhone Visual Checks, 2026-12-09

This report is for the saved filter packet (`docs/tasks/saved-filter-task-002-settings-adr.md`). It makes no rule.
It is advisory.

An agent did each check in this report on the x86sim phone p3 with the build `645760d`. The version line of the app
shows "0.1.0 (645760d, 2026-12-09)". The phone has no internet. The agent sent the musicindex responses and the
images to the app through the mocks of x86sim. A result in this report is an agent result. It is not the check of a
person, and each visual criterion stays open for a person.

## Saved Filter Screenshots

The owner is ADR 0048 §The saved filter and its §Visual list.

| Criterion | Dark | Light | Agent result |
| --- | --- | --- | --- |
| The row shows "Off" with no saved text | `dark-row-off.png` | `light-row-off.png` | Pass |
| The row shows `-host:wavlake.com` after a save | `dark-row-saved.png` | `light-row-saved.png` | Pass |
| The page shows the field, the example and the help text | `dark-page-empty.png` | `light-page-empty.png` | Pass |
| The page shows an error for `rain` | `dark-page-error-rain.png` | `light-page-error-rain.png` | Pass |
| The page shows a warning for `-host:wavlake` | `dark-page-warning.png` | `light-page-warning.png` | Pass |
| Search shows the note when the node cannot apply the field | `dark-search-note.png` | `light-search-note.png` | Pass |
| Search shows no note when the node applies `not_host` | `dark-search-full-no-note.png` | `light-search-full-no-note.png` | Pass |

Each path is in `docs/reviews/2026-12-09-saved-filter/`.

For the note screenshots, the agent removed `list_filters` from the mocked capabilities. Then the request has no
`not_host`, and the note shows. With `list_filters`, the request has `not_host=wavlake.com`, and no note shows.

## Correction Of A Criterion

The earlier ADR 0048 §Visual item said that the note shows after each save of `-host:wavlake.com`. That is not
correct. The note shows only when the node cannot apply the field (musicindex ADR 0128 R-QUERY-26 items 5 and 6).
This commit corrects the item. The visual item 4 of Rainbrook for Android ADR 0005 has the same problem. The
orchestrator gets a report about it.

## Open iPhone Visual Criteria

The operator let the agent examine these criteria on 2026-12-08. Each path is in
`docs/reviews/2026-12-09-saved-filter/step4/`.

| Item | Criterion | Screenshot | Agent result |
| --- | --- | --- | --- |
| 1 | Live sections | None | Needs a person. The phone has no live data. |
| 2 | Unfollow on Live | None | Needs a person. The phone has no live data. |
| 3 | Search groups in **All** | `03-search-all-love-dark.png`, `03-search-all-love-groups-dark.png` | Pass |
| 4 | Sort A to Z and Z to A | `04-releases-a-to-z-top-dark.png`, `04-releases-a-to-z-accent-dark.png`, `04-releases-z-to-a-end-dark.png` | Pass |
| 5 | Pagination | None | Pass for the rows: "40 or more", then "55 results". The movement needs a person. |
| 6 | Public playlists, curator rows and the field panel | `06-field-artist-sh-dark.png` | Not complete. The followed playlist shows. The curator rows, the "unverified link" note and the field panel need a person. The mocked search for `artist:sh` gave no results. |
| 7 | State icons in one column, and the ring with a stop square | `07-library-tracks-downloading-ring-dark.png` | Pass |
| 8 | The ring shows how much of the download is complete | None | Needs a person. The download session does not use the mocks. |
| 9 | Stop a download | `09-library-tracks-after-stop-dark.png` | Pass. The row is "In Library" again, and no playback starts. |
| 10 | Try a download again after an error | None | Needs a person |
| 11 | Plus on a Search row | `11-search-plus-added-dark.png` | Pass. "Added "Bush Storm" to the Library." shows with **Undo**. |
| 12 | ADR 0045, the add control | `12-library-releases-add-row-dark.png`, `12-library-select-no-add-row-dark.png`, `12-add-feed-sheet-empty-dark.png` | Pass for the current row **Add Private Feed…**. The `plus` item of ADR 0045 §Visual is stale. ADR 0046 item 11 changed it. |
| 13 | Private music feed | `13-private-music-release-dark.png`, `13-private-music-playing-dark.png` | Pass. The sound needs a person. |
| 14 | Private talk feed | `14-private-talk-show-row-dark.png`, `14-private-talk-show-page-dark.png`, `14-private-talk-episode-playing-dark.png`, `14-library-tracks-no-episodes-dark.png` | Pass. The sound needs a person. |
| 15 | A feed with no `podcast:medium` | `15-no-medium-alert-dark.png` | Pass. The alert shows, and the app adds nothing. |
| 16 | Task 005 pages | `16-playlist-top-dark.png`, `16-release-top-dark.png`, `16-release-top-light.png` | Pass. The gray row and the note "A gray track cannot play." show in the two themes. |
| 17 | Rows 33 and 35 show "Track not indexed" | `17-rows-33-35-dark.png`, `17-rows-33-35-light.png` | Pass |
| 18 | ADR 0122: a track with no track artist, and a release with no image | None | Needs a person. The agent did not find such a row in the mocked data. |
| 19 | ADR 0130 item 1: the labels of the release header in dark | `19-release-header-in-library-dark.png`, `16-release-top-dark.png` | Not complete. **In Library** and **Auto-boost** are easy to read. **More** is not on the screen, and no release showed **Follow**. |
| 20 | ADR 0131: tinted buttons in light, on a red cover, and on the glows | `20-release-header-in-library-light.png`, `16-release-top-light.png` | Not complete. The tint plate is correct on the dark glow and on the light glow. A red cover needs a person. An iPhone has no hover state. |

## Defects And Observations

1. Defect: in the Library Releases tiles, one tap on a tile opens the page of each tile. This occurred in two
   tests. After one tap on the tile TEST Talk Show, the stack was Library, Digital Dust, Bush Storm, TEST Private
   Album and TEST Talk Show. The cause is an inference: `Rainbrook/ListControls.swift:76` puts the `LazyVGrid` of
   tiles in one List row, and each tile is a `NavigationLink` (`Rainbrook/LibraryView.swift:348`). This packet does
   not correct it.
2. After an error on a page request in Search, a scroll does not send the request again. A new search is necessary.
3. The **More** button of the release header is cut or is not on the screen.
4. The scope label **Releases** in Search is cut. The **Follow** button in "Artists and labels" cuts the name.
5. The tracks of the private music feed show "Unknown artist". The mini player then shows a radio icon and no
   artist.
