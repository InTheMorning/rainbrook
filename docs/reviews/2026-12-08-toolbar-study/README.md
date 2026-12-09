# Toolbar Study, 2026-12-08

This folder holds screenshots of the top bar of each primary Rainbrook screen. It is advisory. It makes no rule and
changes no code.

- Version: commit `62323f9`, Debug, for the iPhone simulator.
- Phone: iPhone 17 Pro simulator, iOS 27.2, portrait, light appearance. File 15 uses the dark appearance.
- Data: the musicindex data of 2026-12-08, through mocks, as given in
  [the simulator record](../2026-12-08-simulator-visual-checks.md). "TEST Toolbar" is a test personal playlist.

## Top Bar Buttons

The column "Top bar" gives the items from left to right. The names are the accessibility labels of the app. A group
in brackets is one glass container.

| File | Screen | Top bar, left to right |
| --- | --- | --- |
| `01-live.png` | Live | [Settings]. The large title "Live" is below the bar. |
| `02-search-no-query.png` | Search, no query | [Settings]. The large title "Search" is below the bar. |
| `03-search-query.png` | Search, query "rain" | [Settings, Sort]. The large title "Search" is below the bar. |
| `04-library-artists.png` | Library › Artists | [Add Feed by URL (`plus`)], title "Library" cut to "L", [Settings, Select, Sort, Rows, Tiles] |
| `05-library-releases.png` | Library › Releases | The same as file 04 |
| `06-library-tracks.png` | Library › Tracks | The same as file 04 |
| `07-library-sort-menu.png` | Library, Sort menu open | The menu shows Newest (selected), Oldest, A to Z, Z to A. It covers the bar group. |
| `08-library-select-two.png` | Library › Tracks, select mode, 2 rows | Title "Library" in full, [Settings, Select all, Sort, Rows, Tiles]. No `plus` button. The bottom bar shows Done, "2 tracks", Download, Remove Download, Remove from Library. |
| `09-playlists-queue.png` | Playlists › Queue | Title "Playlists" at the center, [Settings] |
| `10-playlists-personal.png` | Playlists › Personal | Title "Playlists", [Settings, Sort, Rows, Tiles] |
| `11-playlists-public.png` | Playlists › Public | The same as file 10 |
| `12-release-page-tracks-header.png` | Release page "Burnt Paradise", 10 tracks | [Back], title at the center. The Tracks header shows Select and Reverse. |
| `13-release-page-select-two.png` | Release page, select mode, 2 rows | [Back], title at the center. The Tracks header shows Select all and Reverse. The bottom bar shows Done, "2 tracks", Add to Library, Download, Remove Download, Remove from Library. |
| `14-personal-playlist-page.png` | Personal playlist page "TEST Toolbar", 6 tracks | [Back], title at the center. The Tracks header shows Select. Reverse does not show, because the playlist has 6 tracks. |
| `15-library-dark.png` | Library › Releases, dark | The same as file 04 |

## Notes

- The tab roots use three different title forms: a large title below the bar (Live, Search), an inline title at the
  leading side (Library, Playlists › Personal and Public), and an inline title at the center (Playlists › Queue).
- In Library, the title "Library" shows as "L" when the `plus` button and the five buttons show together (files 04
  to 06 and 15). In select mode, the `plus` button goes away and the full title shows (file 08).
- On the release page and the personal playlist page, the top bar has no button other than Back. The Select and
  Reverse buttons are in the Tracks header.
- On the release page, the row of buttons below the title is wider than the screen. "Auto-boost" is cut at
  the right edge (file 12).
