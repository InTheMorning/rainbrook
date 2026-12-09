# Mockup task 015: The page header, the funding links, the Tracks section and the info menu in Core

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 31 to 37 and 49 to
  51, and its mechanical criteria for the page header, the funding links and the info menu. musicindex ADR 0054
  R-LIST-14, musicindex ADR 0110 R-ROWS-1 and musicindex ADR 0085 R-LINK-1 in `~/build/musicindex/docs/adr/`.
  stophammer ADR 0082 and `~/build/stophammer/docs/API.md` §GET /v1/feeds/{guid}.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 9, second of four task packets. Task 014
  gives the grain and the glow. Task 016 uses these models in the page views, and task 017 in the player screen.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The feed read adds `source_links` and `source_ids` to its `include`. The curator page and the publisher artist
  page read the publisher feed with the same route, so they have funding links (ADR 0040 §Open Points). An artist
  page from a `name` row has no feed and no **Support links** (item 36).
- The subtitle link of a release opens `.artistPublisher` when the feed has `publisher_feed_guid`. The subtitle of
  a public playlist opens `.curator` with the same field. With no `publisher_feed_guid`, the subtitle is text with
  no link. The feed read gives no artist key for a name page.
- The Reverse toggle of R-LIST-14 is on a release page and a public playlist page from 8 tracks (item 35). A
  personal playlist has no Reverse toggle, because the listener edits its order (R-LIST-14 applies only to a list
  that the user does not edit).
- The info menu model takes its values as input. Task 017 gives the reads. With no value for a link, the menu has no
  entry for it.

## Goal

Core gives these parts:

- The header of each page kind: the type word, the subtitle link and the actions of item 32 in their sequence.
- The funding links of a feed (item 36).
- The rows of a Tracks section: the limit of 25, "Show all N", the Reverse toggle and the footer of a gray track.
- The groups and the entries of the info menu (items 49 to 51).

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Feed read | extend | Rainbrook/Core/MusicIndexAPI.swift | Add `source_links` and `source_ids` to the `include` of `.feed`. `FeedResponse` decodes the two lists. |
| Support link | reuse | Rainbrook/Core/TrackDisplay.swift | `TrackDisplay.SupportLink` is the link of the ADR 0031 sheet. The funding read gives this type. |
| Release type word | reuse | Rainbrook/Core/BrowserSearch.swift | `ReleaseTypeWord.word(releaseKind:)`. |
| Page routes | reuse | Rainbrook/Core/BrowserRoute.swift | The subtitle link is a `BrowserRoute`. |
| Page header model | new | Rainbrook/Core/PageHeader.swift | Searched Rainbrook/Core on 2026-12-05. `BrowserPage` in the app target puts each action itself. No Core type gives the sequence. |
| Tracks section model | new | Rainbrook/Core/TrackSection.swift | Searched Rainbrook/Core on 2026-12-05. `BrowserContext` gives the rows. No code limits or reverses them. |
| Info menu model | new | Rainbrook/Core/InfoMenu.swift | Searched Rainbrook/Core on 2026-12-05. The player has no info menu. |

## Files to read

- ADR 0040 items 31 to 37 and 49 to 51, §Open Points and §Acceptance Criteria.
- musicindex ADR 0054 R-LIST-14, ADR 0110 R-ROWS-1 and ADR 0085 R-LINK-1. musicindex ADR 0067 item 115 (the Nostr
  link).
- `~/build/stophammer/docs/API.md` lines 860 to 900 and 915 to 1090 (`source_links`, `source_ids`).
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/BrowserContext.swift`, `Rainbrook/Core/BrowserRoute.swift`,
  `Rainbrook/Core/TrackDisplay.swift` (`SupportLink`), `Rainbrook/Core/Station.swift`.
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift` and its fixtures.

## Files to change

- New: `Rainbrook/Core/PageHeader.swift`, `Rainbrook/Core/TrackSection.swift`, `Rainbrook/Core/InfoMenu.swift`,
  `Tests/RainbrookCoreTests/PageHeaderTests.swift`, `Tests/RainbrookCoreTests/TrackSectionTests.swift`,
  `Tests/RainbrookCoreTests/InfoMenuTests.swift`
- Changed: `Rainbrook/Core/MusicIndexAPI.swift`, `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`

## Do not touch

- All documents, `project.pbxproj`, each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- The files of task 014: `GrainTile.swift`, `HeaderGlow.swift`, `ColorTokens.swift` and their tests.

## Constraints

### The page header (items 31 and 32)

- `PageHeader.Kind` has `artist`, `release`, `publicPlaylist`, `curator` and `personalPlaylist`.
- `PageHeader.actions(kind:canPlay:hasFunding:)` gives the actions of item 32 in its sequence: `play`, `library`,
  `follow`, `autoBoost`, `supportLinks` and `more`. Each action shows only on the kinds that item 32 names. `play`
  needs `canPlay`. `supportLinks` needs `hasFunding`.
- `PageHeader.typeWord(kind:releaseKind:)` gives the type word of musicindex ADR 0067: the release word of
  `ReleaseTypeWord`, **Artist**, **Playlist**, **Curator** and **Personal playlist**.
- `PageHeader.subtitle(kind:feed:)` gives the text and the route of §Operator choices, or `nil`.
- `PageHeader.artIsRound(kind:)` is `true` for an artist and a curator (item 31).

### The funding links (item 36)

- `FeedResponse` decodes `source_links` and `source_ids`. A `source_links` row gives `position`, `link_type`, `url`
  and `label`. A `source_ids` row gives `position`, `scheme` and `value`. The decoder ignores the other fields of a
  row.
- `FeedResponse.fundingLinks` keeps the rows with `link_type` `funding`, in the sequence of `position`, at most
  three, as `TrackDisplay.SupportLink`. A URL that is not `http` or `https`, or has no host, gives no link.
- `FeedResponse.websiteURL` is the first `website` row in the sequence of `position`. `FeedResponse.npub` is the
  first `nostr_npub` value.

### The Tracks section (item 35)

- `TrackSection(count:reversible:)` gives the indexes to show for `showsAll` and `reversed`. The first 25 rows show
  until `showsAll`. `showAllTitle` is "Show all N" with N the row count, and `nil` with 25 rows or fewer.
- `TrackSection.hasReverse` is `true` from 8 rows when `reversible`. A reverse gives the reversed sequence of all
  rows, then the limit.
- `TrackSection.reverseName(kind:reversed:)` gives the accessible name of R-LIST-14 item 3: "Reverse, now Track
  Order" or "Reverse, now Track Order, Reversed". A playlist uses "Playlist Order".
- `TrackSection.footer(hasGrayTrack:)` gives "A gray track cannot play." or `nil`.

### The info menu (items 49 to 51)

- `InfoMenu.groups(nowPlaying:station:)` takes two optional inputs:
  - `NowPlaying`: the title, the feed GUID, the website URL, the npub, the RSS URL and the live page URL. Each value
    except the title is optional.
  - `StationInfo`: the name, the website URL and the stream URL.
- The group **Now playing: TITLE** has, in this sequence: **Open Live Page** for a live item, **Listing on
  musicindex.org** (`https://musicindex.org/#feed=GUID`), **Website: HOST**, **Nostr**
  (`https://njump.me/NPUB`), **RSS feed** and **Copy RSS URL**. An entry shows only when its value is known.
- The group **Station: NAME** has **Website: HOST** when the station has a website, **Copy Stream URL** and
  **Edit Station**.
- An entry is an `open(URL)`, a `copy(String)` or `editStation`. No entry holds API JSON or shows a GUID.
- A group with no entry is not in the result. `InfoMenu.isActive` is `false` when the result is empty (item 51).

### All code

- `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PageHeaderTests`: the actions of each kind, with and without a track that can play, and with and without
   funding links. The artist page has no `autoBoost` (ADR 0040 §Acceptance Criteria).
2. `PageHeaderTests`: the type word and the subtitle of each kind, with and without `publisher_feed_guid`.
3. `MusicIndexAPITests`: the `.feed` route has `include=tracks,remote_items,publisher,source_links,source_ids`.
4. `MusicIndexAPITests`: a feed with five `source_links` rows out of sequence (a `website`, four `funding`, one with
   a `ftp` URL) gives three funding links in the sequence of `position` and the website URL (ADR 0040
   §Acceptance Criteria).
5. `TrackSectionTests`: 30 rows give 25 indexes and "Show all 30". `showsAll` gives 30. 25 rows give no title. 7
   rows have no reverse and 8 rows have one. A reverse of 30 rows gives the indexes 29 to 5.
6. `TrackSectionTests`: the accessible names of R-LIST-14 item 3 for a release and a playlist.
7. `InfoMenuTests`: the groups and the entries for a release track, a live item and a station. No entry text
   contains the feed GUID. With no input, the result is empty and `isActive` is `false` (ADR 0040 §Acceptance
   Criteria).
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

Task 016 and task 017 have the visual criteria of these models.

## Escalation

Stop and report, with no further change, in these conditions:

- The fixture of `GET /v1/feeds/{guid}` or `API.md` gives a `source_links` row or a `source_ids` row with no field
  of §The funding links, or with a different name for it. The rows have more fields, for example `entity_type`,
  `source` and `observed_at`. The decoder ignores them. This is not a cause to stop.
- A name of this task is the same as a name in `Rainbrook/Core/` or in `MusicIndexFFI`.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
