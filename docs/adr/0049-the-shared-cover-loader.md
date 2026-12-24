# ADR 0049: The shared cover loader

- Status: accepted
- Date: 2026-12-10
- Bar: opposite choice by mistake. Without this record, an agent can show a cover with `AsyncImage` again. An
  agent can also put a cover of a private feed on the path of an index cover.
- Operator direction, 2026-12-10 (through the orchestrator session): do the cover work for the phone apps and the
  website. This record is phase 1 for this app.
- Changes: [ADR 0008](0008-relay-display-metadata.md) §Artwork. A URL image also goes into a disk cache.
- Changes: [ADR 0015](../archive/adr/0015-artwork-from-url-and-animated-gif.md) §Decoding and §Cache. A list cover and a page cover
  have their own decode side and their own memory cache.
- Changed by: [ADR 0055](0055-covers-from-memory-and-animated-covers.md) items 5, 7 and 16
- Revised: 2026-12-21. Items 1, 2 and 6 and §The copies apply musicindex ADR 0161 R-COVER-11. The operator approved
  this work on 2026-12-21 (through the orchestrator session).
- Revised: 2026-12-24. §The early load applies musicindex ADR 0161 R-COVER-11 item 11 (operator direction, through
  the orchestrator session).
- Class: situational. Supersede this record when the app gets its covers from a different source.
- Source: `research_notes/performance/cover-images-phase-1-brief.md` of `../musicindex-research`, at commit
  `f6526f3`, and the measurements in the same folder.
- Related: [ADR 0033](0033-early-artwork-download.md) (the relay images, no change),
  [ADR 0045](0045-a-private-feed-in-the-library.md) (private feeds).

## Terms

- The **original** is the image at the cover URL of the feed. It is a project term.
- A **copy** is a small WebP image that the image cache of the node gives for an original (musicindex ADR 0161). It is a
  project term.
- A **cover** is an image at a URL that a list, a page or the player shows. It is a project term.
- The **source** of a cover is **index**, **private feed** or **relay**. It is a project term.
- A **side** is the length in pixels of the decoded square. It is a project term.

## Context

An original cover has a median size of 979 KB, and most originals have 1400 pixels on each side. `AsyncImage`
downloaded the original for each view and decoded it at full size. One decoded original uses approximately 7.5 MB,
and a row shows it at 44 points. The largest host sends no `Cache-Control`.

## Decision

### The source and the address

1. Each view gives the loader a `Cover`: the address and the source. The item makes its own `Cover`, so a view
   cannot forget the source. An item of a private feed always has the source "private feed". The `Cover` keeps the
   exact address text of the item, because `URL` can change that text (musicindex ADR 0161 R-COVER-1 item 3).
2. One function, `CoverRequest.downloadURL`, selects the address of the download: the original or the copy. Only a cover
   with the source "index" has a copy address.

### The decode

3. A list cover and a page cover use the next larger one of these sides: 192, 512, 768 and 1,024 pixels. The glow
   uses 192 pixels.
4. The side applies to the shorter edge of the original, because the view fills a square. The longest edge is a
   maximum of 1,024 pixels. An original is never made larger.
5. Changed by ADR 0055: lists and pages animate an animated image. The player keeps the decode of ADR 0055.
6. Lists and pages accept each format that ImageIO decodes, as `AsyncImage` did. The player keeps the formats of
   ADR 0055. The limit of 40 MiB applies to the two. A copy must be WebP.

### The memory caches

7. Decoded list covers and page covers use one memory cache of 64 MiB. The app empties it when the system has low
   memory. ADR 0055 items 10 to 12 add the cost of the frames and the read before the first frame.
8. The player images keep the cache of ADR 0033: 8 images. A list does not use that cache, so it cannot remove a
   relay image. A low memory warning does not empty it, because the relay can have removed the image.

### The disk cache

9. A downloaded cover goes into the folder `Covers` in the cache folder of the app. The limit is 200 MB. The app
   removes the file with the oldest use first.
10. The app keeps a cover also when the host sends no `Cache-Control`. After 7 days, the next load shows the old
    cover and asks the host again. The request has the `ETag` or the `Last-Modified` value when the host gave it. A
    request that fails keeps the old cover. A new cover shows when the decoded old cover left the memory cache.
    A check also runs to its end when the view goes away. A maximum of 2 checks run at the same time, and the
    downloads that views wait for go first. A check does not replace a cover that a download stored after the check
    started.
11. A cover with `no-store` stays only in memory.
12. A relay image (`sha256`) does not go into the disk cache. ADR 0033 gives its rules.
13. The app keeps only data that ImageIO reads as an image. A file that does not decode leaves the disk cache.
14. A cover of a private feed stays on the phone. The cache folder is not in the backup.

### The downloads

15. Two requests for one address cause one download, also when the player and a list ask together.
16. Changed by ADR 0055 item 14: when the last view that needs a list cover or a page cover goes away, the decode
    stops. A download that started continues to the disk cache. A maximum of 6 of these
    downloads run at the same time.
17. A player download is not in that limit, and a caller that stops does not stop it (ADR 0033 rule 7). When the
    player asks for a cover that waits in the limit, the download starts immediately.
18. A failed load is not kept. The logo shape shows, and the next view tries again (musicindex ADR 0021 R-ART-2).

### The copies

musicindex ADR 0161 R-COVER-11 owns the rules of the clients. These items give their form in this app.

19. A list, a page and the glow load the copy first. A decode side of 192 uses the copy of 192 pixels. Each larger
    side uses the copy of 512 pixels.
20. The player shows the copy of 512 pixels, then the original. When the original does not load, the copy stays. When
    the phone has the original in a format of the player, the player does not ask for the copy.
21. The base of the address comes from `NodeSettingsModel.services`. With no image cache, the app loads originals.
22. The 2 seconds of R-COVER-11 item 5 start when the request starts, not when the cover starts to wait in the limit
    of 6. After 2 seconds, the copy leaves its place in that limit and its download continues to the disk cache. Thus
    a slow image cache does not hold the downloads of the originals.
23. A 404 and the connection errors stay in memory only. A new start of the app clears them. An answer of the image
    cache with a status sets the count of connection errors to zero.
24. While the app uses only originals, it still shows a copy that is on the phone. It sends no request to the image
    cache, and also no check of item 10.
25. The memory cache and the disk cache keep a copy and an original as different entries.

### The early load

musicindex ADR 0161 R-COVER-11 item 11 owns the rules. These items give their form in this app.

26. An **early load** gets the copy of a cover before its row is visible. It is a project term. Each list and each
    tile grid with index covers gives the loader its rows in order. A row of a grid has two tiles.
27. The next 10 rows come after the last visible row in the scroll direction. The direction is down until the list
    scrolls up. The direction stays when no row shows for a short time. A list that does not show loads nothing early.
28. An early load uses the side of the row: 192 pixels for a row, and the side of the tile for a tile. It puts the file
    in the disk cache and the decoded image in the memory cache of item 7. This applies also to a copy that arrives
    after the 2 seconds of item 22.
29. In the limit of 6, a visible row goes first, then an early load, then a check of item 10. A visible row that needs
    the copy of a waiting early load moves that copy to the visible rows.
30. When a row is not visible and not in the next 10 rows, its early load stops. A load that waits then sends no
    request. A download that started also stops, and its place in the limit of 6 becomes free. When a view or the
    player asked for that cover, item 16 or item 17 applies and the download continues.
31. A failed early load asks for no original. After a 404 of an early load, the wait of one hour applies. A connection
    error of an early load does not count for the pause of five minutes. This includes the check of item 10 that an
    early load starts, until a visible row uses that copy. The cause is that item 5 of R-COVER-11 applies only to a
    visible row.
32. The app starts an early load only after the system reports a network path without Low Data Mode. A change to Low
    Data Mode stops the early loads as in item 30. The report can come late, so a request that only early loads need does
    not permit a network in Low Data Mode. When a visible row waits for a refused request, the app sends it again.

## Alternatives Considered

- **The cache of `URLSession`.** It obeys the headers of the host. The largest host sends none, so the result is a
  heuristic that the app cannot control. It also has no cache for decoded images.
- **`AsyncImage` with the cache of iOS 27.** The smallest system of the app is iOS 17.
- **One memory cache for the lists and the player.** A long list then removes a relay image that the relay does not
  have any more.

## Consequences

- A cover that the app showed before shows again without a download, also after a new start.
- A cover that changes at the same address can stay old for 7 days and one more load.
- The system can empty the cache folder when the phone has low storage. The app then downloads the covers again.

## Acceptance Criteria

Mechanical:

- `CoverStoreTests` proves rules 9 to 11 and 13 to 18, with a test double for the network.
- `CachedLoadsTests` proves the shared load and the stop of the last caller.
- `CoverTests` proves rules 1 to 4: the source of each item, the selected side and the decoded dimensions.
- `CoverStoreTests` proves items 19 and 21 to 24, and `CoverTests` proves the exact text of item 1.
- A UI test in x86sim proves that an animated copy moves in a row, the page header and the player.
- `CoverStoreTests` proves items 29 to 32 at the network and the late copy of item 28. It also proves that an early
  load of an original sends no request.
- `EarlyCoversTests` proves items 26 to 28, 30 and 32 at the list. It also proves the maximum of 10 rows and the
  source rule of R-COVER-11 item 11.
- `CoverTests` also finds an `AsyncImage` in the app. Use `BrowserArtwork` for a cover.
- `scripts/check.sh` passes.

Manual check, because a Linux test cannot use UIKit: examine `ArtworkLoader` for items 5 to 8, 20, 25 and 28.

Visual. A person must do these checks. Until then, they are open:

- The search list, a release page and the player look as before.
- A fast scroll through a long list is smooth on an iPhone.
- An animated cover moves in the large player as before.
- A usual scroll through a long list on an iPhone shows each cover with no logo shape before it.
