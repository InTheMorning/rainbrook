# ADR 0051: The Live tab has three segments and stations from a feed

- Status: accepted. It applies musicindex ADR 0140, which the operator accepted on 2026-12-11. The orchestrator
  choices and the website session choices of musicindex ADR 0140 are open for the operator. The code comes in the
  Live tab packets. The visual criteria are open.
- Date: 2026-12-11
- Revised: 2026-12-20. Item 10 has no section **New from your artists** (musicindex ADR 0155 R-NEW-9).
- Bar: crosses repositories. The rules come from musicindex ADR 0140, and the crate `musicindex-api` of
  musicindex-lib holds the logic. An agent can also make the opposite choice by mistake: without this record, an
  agent can write a Swift copy of the station rules or keep the stations in the Swift store.
- Owner: musicindex ADR 0140 owns each rule that this record restates. This record owns only the items that name
  Rainbrook in their text.
- Changes: [ADR 0048](0048-the-tabs-settings-pages-player-and-boost-sheet.md) §The Live tab items 5 to 8 and 10.
  The Live tab has three segments, and **Stations** is the station list of **My Stations**.
- Changes: [ADR 0017](../archive/adr/0017-stations-with-alternate-stream.md) §The station list. The station list holds the stations
  from a feed and the typed stations. The crate keeps the station rules and gives the stored text.
- Changed by: [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md), item 17. The candidates of the play
  result go to `SourceTrial` in their sequence.
- Uses:
  - musicindex ADR 0117 R-CORE-1 (the crates own the client logic).
  - musicindex ADR 0121 R-IO-1 and R-IO-2, and musicindex ADR 0125 R-VIEW-1 (the step function and the time event).
  - musicindex ADR 0139 R-NOTICE-2 (the pill of a deleted station).
  - [ADR 0032](0032-curiohoster-socket-io-live-value.md) items 13 to 15 (the live value of a live item).
- Related: [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md) gives the segmented control.
  [ADR 0057](0057-the-musicindex-browser.md) §The Live tab gives the rows of the followed sections.
- Source: musicindex-lib `docs/tasks/api-task-027.md` at commit `1f83f81`, and the section "Handoff: rainbrook" of
  `research_notes/client-apps/live-tab-stations-plan.md` in `../musicindex-research` at commit `bbc1ec3`.
- Orchestrator reading, 2026-12-11, of musicindex ADR 0140 R-STATION-2 items 4 and 5: when the selected live item has
  no stream, the row shows **Off air**. This is also true when a different live item of the feed has a stream.
- Class: situational. Supersede this record when the Live tab gets a different design.

## Terms

- A **segment** is one part of a segmented control. It is an established term.
- A **station from a feed** and a **typed station** have the meanings of musicindex ADR 0140 §Terms. They are
  project terms.
- The **crate station list** is `StationList` of the module `station` of `musicindex-api`. It is a project term.

## Context

- Before this record, the Live tab showed one list: the followed sections, with **Stations** between them (ADR 0048
  item 5). The app kept the stations in `Rainbrook/Core/StationStore.swift`, and Swift checked each typed station.
- musicindex ADR 0140 gives the Live tab the segments **My Stations**, **Music** and **Podcasts**, and gives a station
  that reads its stream from a feed.
- musicindex-lib `1f83f81` gives `LiveTabList` with `LiveSegment` and `LiveSegmentView`, and the crate station list.
  The crate reads the stored Swift value of `rainbrook.stations` with no loss (api task 027, §The station list item
  10).

## Decision

### The segments

1. The Live tab has the segmented control of ADR 0041 with the segments of `LiveTabView.segments`, in that sequence:
   **My Stations**, **Music** and **Podcasts** (musicindex ADR 0140 R-LIVETAB-1 item 1). The control shows
   **Podcasts** only when the crate gives it (R-LIVETAB-1 item 3).
2. The app stores the segment that the person selected last, in the key `rainbrook.live.segment`. When the Live tab
   opens, the app sends `Segment` with the stored segment before `Open`. With no stored segment, the app sends no
   `Segment`, and the crate shows **Music** (R-LIVETAB-1 item 2). The app shows `LiveTabView.segment`, because the
   crate moves a selected **Podcasts** to **Music** (R-LIVETAB-1 item 3).
3. The app gives the time to the crate in each event, and the crate starts each read (R-LIVETAB-2 item 2).

### Music and Podcasts

4. **Music** shows `LiveTabView.music`, and **Podcasts** shows `LiveTabView.podcasts`. Each shows **Live now**, then
   **Starting soon**, in the order of the crate (R-LIVETAB-2 items 1 and 3). A section with no row does not show.
5. With no row in the two sections, the segment shows "Nothing is live or starting soon." (R-LIVETAB-2 item 4). This
   text is a Rainbrook choice of this record, open for the operator. It has no glossary row.
6. The segment shows the filter line of `LiveSegmentView.filter`, and the failure text of its `state`, as the
   followed sections do (R-LIVETAB-2 items 5 and 6).
7. A row has **Play** when `canPlay` is true (R-LIVETAB-3 item 1). A row shows the live dot and **Live now** only when
   `showsLiveDot` is true (R-LIVETAB-3 item 4).
8. A row has **Add** when `added` is false, and **Added** when it is true (R-LIVETAB-3 items 2 and 3). **Add** sends
   `AddFeed` to the crate station list with the feed GUID, the group, the live item GUID, the title and the image of
   the row. **Added** is not active.
9. After each change of the station list, the app sends `Stations` with `StationListView.feedGuids` to `LiveTabList`
   (api task 027, §The Live tab item 8).

### My Stations

10. **My Stations** shows the station list first. Under it, it shows **Live now**, **Starting soon** and **Recently
    live** of the followed feeds (R-STATION-1 items 1 and 3, musicindex ADR 0155 R-NEW-9). ADR 0057 §The Live tab
    gives the rows of these sections. A section with no row does not show, except the station list.
11. The station list shows the rows of `StationListView` in its order, with the two kinds in one list (R-STATION-1
    item 1). A row shows the name. A typed station also shows the host of its stream. A station from a feed also
    shows its image, the live dot when `showsLiveDot` is true, **Off air** for the state `OffAir`, and the text of
    the state `Failed`.
12. A tap on a row with `canPlay` selects the station and sends `Play`. The app plays the streams of the play result
    (§Playback). A row with the state `OffAir` has no **Play**, and its tap does nothing (R-STATION-2 item 5).
13. After the rows, **Add Station** opens an empty editor for a typed station (R-STATION-1 item 4, ADR 0048 item 7).
    The editor keeps its fields and its **Save** (ADR 0048 item 9). The crate checks the fields, and
    `stationErrorText` with the app name "Rainbrook" gives the error text.
14. The more button of a typed station opens its editor. The more button of a station from a feed shows only
    **Delete Station**, because the person types no field of it. This is a Rainbrook choice of this record.
15. A delete of a station of each kind shows the undo pill of ADR 0048 item 10 (R-STATION-1 item 5). **Undo** sends
    `Restore` with the `StationDeletion` of the crate.
16. When **My Stations** opens, the app sends `Open` to the crate station list, so each station from a feed reads its
    feed (R-STATION-2 item 2). The crate refuses a 21st station of any kind (R-STATION-1 item 2). The app shows the
    error text of the crate.

### Playback

17. The play result of the crate gives the streams, the live values and the `trackInfo` of the station. The first
    stream is the primary stream, and the second stream is the alternate stream of ADR 0017 §The fallback.
18. For a typed station, `trackInfo` gives the relay event, as before. For a station from a feed, the live values
    give the event by ADR 0032 items 13 to 15, as for a live item (R-STATION-2 item 3).
19. The App Intents and the play URL play the selected station. A station from a feed then sends `Play`, and it plays
    when the answer of the feed route gives a stream. With no connection to the index, it does not play
    (musicindex ADR 0140 §Consequences).

### Storage

20. The app keeps the stored text of the crate station list (`toJson`) in the key `rainbrook.stations`, and the
    selected id in the key `rainbrook.selectedStationID`. The app writes them when a result has `changed` true. Swift
    keeps no station rule (musicindex ADR 0117 R-CORE-1, R-STATION-4 item 2).
21. The crate reads the stations that an earlier version of the app saved, with no loss (R-STATION-3 item 2). The app
    does no separate move step.

## Alternatives Considered

### Keep the Swift station store, and add the stations from a feed in Swift

The app then needs no change of the stored value. But musicindex ADR 0140 R-STATION-4 puts the station rules in the
crate, and Rainbrook for Android uses the same rules.

### Change ADR 0037 §The Live tab

ADR 0037 §The Live tab gives the rows of the followed sections, and those rows do not change. ADR 0048 already gives
the place of each section. ADR 0037 also has three "Changed by" lines. Thus this record changes ADR 0048, and ADR 0037
does not change.

## Consequences

- The Live tab opens on **Music** the first time. A person who follows artists selects **My Stations** to see the
  followed sections.
- Each play of a station from a feed needs a read of the index.
- The Swift files `Station.swift`, `StreamAddress.swift` and `StationList.swift` and their rules go out of the app.

## Open Points

- The words **Added** and **Off air**, and the eight orchestrator choices of musicindex ADR 0140, are open for the
  operator.
- The empty text of item 5 and the more button of item 14 are open for the operator.

## Acceptance Criteria

### Mechanical

The case files of `musicindex-api` check the 15 mechanical checks of musicindex ADR 0140. Rainbrook adds these tests:

1. A Core test: the stored value of `rainbrook.stations` that the earlier `StationStore` wrote reads into the crate
   station list with each station, in the same order, with the same name, stream, alternate stream and live value
   address, and with the same selected id (item 21).
2. A Core test: `Segment` with **My Stations** before `Open` gives the followed sections (item 10).
3. A Core test: the stored segment gives a `Segment` event before `Open`, and no stored segment gives no `Segment`
   event (item 2).
4. A Core test: **Add** on a row gives a station from a feed in the station list, and the row then has `added` true
   (items 8 and 9).
5. A search for the Swift station rules gives no line: `git grep -nE "struct StreamAddress|maximumCount = 20" Rainbrook`
   (item 20).

### Visual

These checks need a person with an iPhone:

1. The segmented control with three segments on a small phone, and with two segments on a node with no group
   `podcast`.
2. A row with **Add**, and the same row with **Added** after the tap.
3. A station from a feed that is off air.
4. A typed station and a station from a feed in **My Stations**.
5. The followed sections under the stations.
