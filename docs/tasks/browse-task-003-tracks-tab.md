# Browse task 003: The Tracks tab of Search

- Decision: [ADR 0050](../adr/0050-the-browse-tabs-of-search.md) items 1, 3 to 6, 8, 9 and 16 to 20.
- Mockup: the third screen of
  `/home/citizen/build/musicindex-research/research_notes/client-apps/screenshots/browse-tabs/2-iphone.png`.
- Crate: musicindex-lib `65e63df`, `docs/tasks/api-task-022.md`.
- Previous packet: [browse task 002](browse-task-002-browse-tabs-of-search.md).

## Goal

Search has the browse tab **Tracks** when the node states the capability `recent_tracks`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Browse model | extend | Rainbrook/Core/SearchBrowse.swift | It gets the tab and the rule for the capability. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | `RecentTracksList` conforms to `CrateList`. |
| Node options | extend | Rainbrook/Core/MusicIndexAPI.swift | A new read finds a capability that changes while the app runs. |
| Browse list | extend | Rainbrook/SearchBrowseView.swift | The list of **Releases** becomes generic, and the two tabs use it. |
| Track row | reuse | Rainbrook/ListControls.swift | `TrackRowLabel` shows the dot, the second line, the Library state and the duration. |
| Segmented control | extend | Rainbrook/SegmentedControl.swift | Three labels must be readable at the largest text size. |

## What to build

1. Set the pin in `scripts/build-musicindex-ffi.sh` to `65e63df`.
2. `SearchBrowse.recentTracks` has the capability. `SearchBrowse.tabs` gives **Tracks** only with it. When the
   capability goes away and the tab is **Tracks**, the tab becomes **Releases**.
3. `MusicIndexClient.refreshNodeOptions(now:)` reads the options again. A failed read keeps the known options. Search
   calls it when the app comes to the foreground.
4. **Tracks** makes its runner and its first request when the person selects it the first time. Then it stays, as
   **Artists** does.
5. A row opens its `target`. The second line is the `subtitle` of the crate, and the app adds no text to it. The plus
   sign adds the track.
6. When one of the last 20 rows appears, the list sends `.loadMore`. The crate continues past a page with no new row.
7. At the largest text size, the three labels of the control are readable.

## Acceptance criteria

Mechanical:

1. With `recentTracks`, the model gives **Releases**, **Artists** and **Tracks**. Without it, the model gives
   **Releases** and **Artists**.
2. The tab **Tracks** changes to **Releases** when `recentTracks` becomes false. The tab **Artists** does not change.
3. **Tracks** has no sort menu and no letter rail.
4. `RecentTracksList` in the runner reads two pages with the saved filter in each request.
5. A second read of the options finds a new capability and a removed capability. A failed read keeps the known options.
6. `scripts/check.sh` passes.

Visual, by the main session on the simulator first, then by the operator:

1. **Tracks** agrees with the mockup in Light and in Dark.
2. **Tracks** shows with the capability and does not show without it.
3. The list loads past its first page.
4. The scroll position stays after a page opens and closes, and after a search.
5. The three labels are readable at the largest text size.

## Operator choices

The operator can change these choices of the main session:

- Search reads the capabilities again each time the app comes to the foreground. This is one small request.
- The crate marks the complete second line as a fallback for "Unknown artist". Thus the type word also has the muted
  color. In the search results, only the credit has that color.
- The text of the segmented control stops at the size `accessibility1`. A long press shows the label of a segment in
  large text. The Library and the search results use the same control.

The results are in the [review](../reviews/2026-12-11-tracks-tab.md).
