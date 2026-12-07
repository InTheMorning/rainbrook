# Release Rows And Track Rows, 2026-12-07

This report is for finding 4 of the operator findings of 2026-12-07 in musicindex-research. It lists each screen
that shows a release row or a track row. It makes no rule and changes no code. It is advisory.

The source is the code at commit `bf8bb1b`. No person examined these rows on an iPhone for this report.

## Words

- **State icon**: `InLibraryIcon` (the Library mark) or `DownloadStateIcon` (the download state). This is a project
  term.
- **Height**: the frame rule in the code. Each row has `minHeight: 44`. The text lines can make a row taller. This
  report gives no measured height in points, because no device measurement was possible in the Linux sandbox.
- **Artwork**: `BrowserArtwork`, 44 by 44 points in a row. A tile uses the full width of its column.

## Rows

| Screen | Row view | Height | State icon | Artwork | Duration |
| --- | --- | --- | --- | --- | --- |
| Library › Releases, rows | `LibraryReleaseRow` with `LibraryItemLabel` (`Rainbrook/LibraryView.swift`) | min 44, two text lines | Yes: Library mark and download state | Yes, 44 | No |
| Library › Releases, tiles | `LibraryReleaseRow` with `LibraryItemLabel` | Square artwork and a maximum of six text lines | Yes | Yes, full width | No |
| Library › Tracks, rows | `LibraryTrackRow` with `LibraryItemLabel` | min 44, two text lines | Yes: Library mark and download state | Yes, 44 | Yes |
| Library › Tracks, tiles | `LibraryTrackRow` with `LibraryItemLabel` | Square artwork and a maximum of seven text lines | Yes | Yes, full width | Yes |
| Search › Releases and Tracks, also in the scope **All** | `BrowserResultRow` (`Rainbrook/SearchView.swift`) | min 44, three text lines: title, credit, type word with dot | No | Yes, 44 | No |
| Search, recent releases with no query | `RecentSearchReleaseRow` (`Rainbrook/SearchView.swift`) | min 44, two text lines | No | Yes, 44 | No |
| Release page and public playlist page, the track list | `BrowserTrackRow` (`Rainbrook/BrowserPages.swift`) | min 44, one or two text lines, with the track number | Yes: Library mark and download state | No | Yes |
| Artist page, **Releases** | Inline `HStack` in `BrowserPage` (`Rainbrook/BrowserPages.swift`) | min 44, one text line | No | Yes, 44 | No |
| Curator page, **Playlists** | Inline `HStack` in `BrowserPage` | min 44, one text line | No | Yes, 44 | No |
| Playlists › Personal, a personal playlist page | `PersonalTrackRow` (`Rainbrook/PersonalPlaylistPage.swift`) | min 44, two text lines, with the position number | Yes: Library mark and download state | No | Yes |
| Playlists › Queue, and the queue sheet: current item, **Up Next**, **Playing from**, **History** | `QueueItemRow` (`Rainbrook/QueueView.swift`) | min 44, two text lines | No | No | Yes |
| Live › **New from your artists** | Inline `HStack` in `NewArtistReleases` (`Rainbrook/LiveView.swift`) | min 44, two text lines | No | Yes, 44 | No |
| Live, and the **Live** part of an artist page: live items | `LiveItemLabel` (`Rainbrook/LiveView.swift`) | min 44, two or three text lines | No. It shows a play mark | Yes, 44 | No |

## Differences

- The track rows use four different views: `LibraryItemLabel`, `BrowserTrackRow`, `PersonalTrackRow` and
  `QueueItemRow`.
- Only the Library track rows show the artwork of a track. The release page, the personal playlist page and the queue
  show no artwork.
- Search shows no state icon and no duration on a track. The Library, the release page and the personal playlist page
  show the two items.
- The queue shows the duration but no state icon.
- The release rows use five different views. Only the Library release rows show a state icon.
- The second text line uses `.caption` in the Library and in the personal playlist page. It uses `.subheadline` in
  Search, in the queue and in Live.
- The duration uses the primary color in the Library, on the release page and on the personal playlist page. It uses
  the secondary color in the queue.

## Open

- No person examined the heights on an iPhone. A decision on one row view for all screens is not in this report.
