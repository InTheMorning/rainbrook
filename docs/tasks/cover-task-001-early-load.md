# Cover task 001: The early load of list covers

- Decision: musicindex ADR 0161 R-COVER-11 item 11 and check 16. [ADR 0049](../adr/0049-the-shared-cover-loader.md)
  §The early load gives the form in this app.
- Status: done on 2026-12-24. The visual check for the operator is open.

## Goal

A list or a grid loads the copies of its next 10 rows, so a row shows its cover in its first frame.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Cover store | extend | Rainbrook/Core/CoverStore.swift | It gets the use `early` and its place in the limit of 6. |
| Cover loader | extend | Rainbrook/ArtworkLoader.swift | It gets the early load into the memory cache. |
| Shared load | reuse | Rainbrook/Core/CachedLoads.swift | |
| Network path | extend | Rainbrook/NetworkPathMonitor.swift | The summary also gives Low Data Mode. |
| Next rows and early tasks | new | Rainbrook/Core/EarlyCovers.swift | Searched Rainbrook/ and ~/build/musicindex-lib for prefetch, preload and early. No code selects the next rows of a list. |

## Read first

- `AGENTS.md`, ADR 0049 and ADR 0055.
- `Rainbrook/ArtworkLoader.swift`, `Rainbrook/Artwork.swift`, `Rainbrook/ListControls.swift`.
- `Rainbrook/Core/`: `CoverStore.swift`, `CachedLoads.swift`, `Cover.swift`, `EntityArtworkInput` and
  `NetworkPathSummary.swift`.
- `Tests/RainbrookCoreTests/CoverStoreTests.swift`.
- The skills `~/.agents/skills/asd-ste100/SKILL.md` (comments) and `swiftui-specialist` (`references/dataflow.md`,
  `environment.md` and `foreach.md`).

## Design

### CoverStore

1. `Use` gets the case `early`. An early use of an original gives nil and sends no request.
2. Count the view callers of each resource, as `playbackCallers` does. A waiting load with a view caller goes first,
   then a waiting early load, then a check. Read the count when a place becomes free, so a view that joins an early
   load moves it forward. The sequence of the views stays first in, first out.
3. A canceled early use behaves as a canceled view: it does not start when it waits, and it continues when it started.
4. A connection error does not count for the pause when the load had only early callers at its start and at its end. A
   404 has the same effect as for a view. The time limit of 2 seconds stays.

### ArtworkLoader

5. `earlyCover(_:)` returns when the copy is in the memory cache or when there is no copy key. Else it gets the file
   with `store.copy(for:use: .early)`, outside `viewLoads`. Then it puts the decoded image in `viewLoads` with a load
   that decodes that file. A visible row that asks during the download must start its own `viewLoads` load, because
   that load tells the store that a view waits. Share the decode and the remove of a bad file with `viewImage`.

### EarlyCovers (Core)

6. A value type selects the next rows. It has the row IDs in order, and it gets each appear and disappear. It gives the
   IDs of a maximum of 10 rows after the last visible row in the scroll direction, nearest first. The direction
   comes from the range of visible rows after each group of changes, not from one appear. SwiftUI can report the first
   rows from the bottom to the top. With no visible row, it gives nothing. A change of the rows keeps the visible IDs that are still in the list.
7. A main actor type runs one task for each early `CoverRequest`, through an injected `load` closure. It starts the
   nearest row first. It cancels each task that is not in the new set. It does not start a request again while that
   request stays in the set. It drops each cover with a source that is not index, and equal requests become one.
8. Low Data Mode is `Bool?`. The type starts requests only with `false`. A change to `true` or `nil` cancels all tasks. A
   change to `false` starts the present set.

### Views

9. `NetworkPathSummary` gets `isConstrained`. `shouldReconnect` does not use it. One object with the lifetime of the app
   reads the path and gives the value to each list.
10. One list modifier takes the ordered rows, their IDs, a closure that gives the covers of one row, and if the list
    shows. The closure runs only for the selected rows, because the artwork of an artist row is slow to resolve. Put
    the object into the environment as a stable reference. A change of the visible rows must not evaluate the list
    body again.
11. One row modifier reports the appear and the disappear with the row ID. IDs are unique in one list. Add the
    section to the ID when two sections can show the same item.
12. The side of a request must be the side that `ArtworkImage` calculates, so that `cachedCover` finds the image. A
    row artwork has 44 or 48 points. For a tile, measure the width of the tile. A cell of a mosaic has half of the width.
13. Apply the two modifiers to each scrolling list or grid that shows index covers: the browse lists and the results of
    Search, the Library lists with their letter sections, **New**, **Podcasts**, **Playlists**, the pages, the episodes
    of a library show, the personal playlist, the queue, and the Live tab. Put shared work in `LibraryListSections` and `TileRows`, not in each caller.
    For a grid, one row is one `TilePair`. A hidden browse list (`isShown` false) loads nothing early.
14. Change no layout, no text and no accessibility element.

## Rules

- `Rainbrook/Core/` imports no SwiftUI, UIKit or Network.
- Do not commit. Do not change files in `docs/` or `AGENTS.md`. Do not touch the changes that are already in the
  working tree. Do not change `CoverDiskCache` or `CachedLoads` without a reason in the report.
- Put temporary files in `.build/`, not in `/tmp`.
- If a rule needs a different design, stop and report it.

## Acceptance criteria

Mechanical:

1. `CoverStoreTests`: an early load that fails with 404, with a connection error and with bad bytes sends one request
   to the copy address and none to the original. An early use of an original sends no request.
2. `CoverStoreTests`: with all places in use, a view that came later starts before a waiting early load, and an early
   load starts before a waiting check. A view that joins a waiting early load moves it before other early loads. The
   two callers cause one request.
3. `CoverStoreTests`: a canceled waiting early load sends no request. Three connection errors of early loads do not
   pause the copies. After a failed early load, a view can load the original.
4. `EarlyCoversTests`: a maximum of 10 rows, the two directions, the end of the list, a jump, changed rows, and no
   visible row.
5. `EarlyCoversTests`: no load in Low Data Mode or before the first path report, a stop on a change to it, a start
   after it, no load of a private feed or a relay cover, a cancel of rows that are no longer near, and no second start.
6. The existing tests pass without changed assertions. `swift test` and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`
   pass.

By an agent on x86sim, with mock answers: a scroll sends the copy requests before the rows show, and a mock that fails
the copies causes no request for an original of a row that did not show.

Visual, for the operator: the last visual item of ADR 0049.

## Result

The check on x86sim used the test release list of 100 rows and mock answers on 2026-12-24:

- The first display had 7 visible rows and sent 10 early copy requests of 192 pixels.
- With a 404 for each copy, the early rows sent no request for an original. Two rows asked for their originals when
  they came into view.
- After a fast scroll with slow answers, 19 rows between the two positions sent no request.
- The tile view asked for copies of 512 pixels.

Low Data Mode has only unit tests. The check on x86sim did not use it.
