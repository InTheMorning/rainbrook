# Artwork Task 001: The Mosaic Of An Artist And A Personal Playlist

Owner: musicindex ADR 0021 R-ART-3 item 2 (an artist), musicindex ADR 0040 R-ART-7 item 2 (a playlist) and musicindex
ADR 0132 item 21 (the mosaic). The crate part is musicindex-lib 14cc4a2, `entity_artwork`. Its rules are in
`~/build/musicindex-lib/docs/tasks/api-task-069.md`. Read that file first.

Source: the orchestrator session, 2026-12-20.

Status: done. The x86sim test data has no artist facts, so the Library artist tile was not seen on a phone.

## Goal

An artist with no own image and a personal playlist show a mosaic of the covers of their releases or tracks. The app
calls `entityArtwork(ownImage:covers:)` and draws its result:

- `.image(url:)`: one cover, as now.
- `.mosaic(cells:)`: four cells in the sequence top left, top right, bottom left, bottom right. Each cell is a cover
  that fills its quadrant. ADR 0132 item 21: the shape of the Music Index logo (`MarkShape` in
  `Rainbrook/BrowserPages.swift`) frames the mosaic. Clip the 2 by 2 grid with `MarkShape`, in a box with the aspect
  ratio of `MarkShape`, centered in the square of the artwork.
- `.placeholder`: the logo shape with the entity color, as `BrowserArtwork(cover: nil, ...)` does now.

The main session already changed `scripts/build-musicindex-ffi.sh` to `lib_revision=14cc4a2` and built
`Vendor/musicindex-ffi`. Do not change the pin.

## Changes

1. `Rainbrook/Core/`: add one function for each call place that collects the covers in the sequence of api-task-069
   decision 6, and returns the input of `entityArtwork`. The function names and the file are your choice. Use the
   types that the views already have:
   - An artist page with a publisher feed: `FeedPageView.works`, first `listed`, then `claims`, `imageUrl`.
   - An artist page with a name only: the rows of its list (`links` in `BrowserPage`), `imageURL`, in row sequence.
   - A Library artist row and tile: the `artworkUrl` of each Library release of that artist.
   - A personal playlist (page, row and tile): its entries, the `artworkUrl` of each track, in entry sequence.
2. A new view, for example `EntityArtworkView(artwork:color:size:)`, near `BrowserArtwork`. For `.image` and
   `.placeholder` it uses `BrowserArtwork`. For `.mosaic` it draws the four cells. Each cell loads its cover through
   `ArtworkLoader.shared` with the `CoverSide` of the cell size (the quadrant), not of the full size. Keep the cover
   source of each cell: a cover of a private feed keeps `source: .privateFeed`. Map each cell URL back to the `Cover`
   that the app gave. The crate gives the URL after `url::Url::parse`, so compare the parsed forms.
3. Use the new view at these places. Each keeps its current frame and size:
   - The artist page header and the name-only artist page header (`PageHeaderView`, `BrowserPages.swift`). The artist
     header keeps its circle for `.image`. A mosaic shows in the logo shape, with no circle.
   - The Library artist row and tile (`LibraryArtistRowView` in `Rainbrook/LibraryView.swift`, and the tile code
     that it uses in `Rainbrook/ListControls.swift`).
   - The personal playlist page header (`Rainbrook/PersonalPlaylistPage.swift`) and the personal playlist row and
     tile (`Rainbrook/PlaylistsView.swift`). A personal playlist has no own image, so `ownImage` is nil.
   - The page header glow (`PageHeaderGlow`, `covers:`) does not change.
4. Do not change the artist rows of Browse and Search (`ArtistBrowseRowView` in `Rainbrook/SearchBrowseView.swift`,
   and the search result rows). They have no cover URLs (api-task-069 decision 8).

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Artwork view | extend | Rainbrook/BrowserPages.swift | `BrowserArtwork` draws one cover or the logo placeholder. The mosaic view uses it. |
| Logo shape | reuse | Rainbrook/BrowserPages.swift | `MarkShape` is the logo shape that frames the mosaic. |
| Cover loader | reuse | Rainbrook/URLSessionCoverHTTP.swift | `ArtworkLoader.shared` loads and caches each cover. |
| Art corners | reuse | Rainbrook/ArtCorners.swift | `artCorners()` clips a single cover. |

## Acceptance Criteria

Mechanical:

1. A test in `Tests/RainbrookCoreTests/` for each function of change 1: the cover sequence, and the result of
   `entityArtwork` for 0, 1 and 3 covers.
2. A test that maps the mosaic cells back to the covers, with one private cover.
3. `scripts/check.sh` passes.

Visual (the main session does these on x86sim):

1. A Library artist tile of an artist with a name only and two or more release covers shows the mosaic.
2. A personal playlist with no image shows the mosaic in its page header.

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md`, the pin or this task file. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- If a call place needs a decision that this file does not give, stop and report it. Do not decide it.
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.
