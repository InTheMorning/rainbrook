# Design B task 001: The tabs and the Library segments

- Decision: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 1 to 8, 17 to 23.
- Source: `~/build/musicindex-research/research_notes/ui-design/design-b/README.md` items P-1 to P-5 and P-10. The
  boards B1, B2, B4, P1, P2, P3, P4 and N4 are in `.../design-b/boards/`. The yellow labels on a board are change
  marks. Do not draw them.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).

## Operator choices

Each choice is selected by Rainbrook on 2026-12-09 (ADR 0046 §Open Points).

- The Auto-boost row of the boost sheet keeps its sheet: `SettingsView(opensAutoBoost: true)` with **Done**.
- **Playlists** has no **Select** and no selection bar.
- The **Sort and View** menu is task 002. In this task, **Playlists** uses the present `ListControls` with the new
  list `ListID.playlists`.

## Goal

The app has the tabs **Live**, **Library**, **Settings** and **Search**. The Library has the segments **Releases**,
**Artists**, **Tracks** and **Playlists** and opens on **Releases**. **Playlists** holds the personal playlists, the
followed curators and the public playlists. The queue is only in the **Up Next** sheet of the player.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Tab model | extend | Rainbrook/Core/BrowserTabs.swift | `Tab` gets `settings` in the place of `playlists`. |
| Tab roots | extend | Rainbrook/RootView.swift | The Settings tab root, and no gear button. |
| Settings screens | extend | Rainbrook/SettingsView.swift | One flag hides **Done** when the view is a tab root. |
| Segmented control | reuse | Rainbrook/SegmentedControl.swift | Four segments. |
| List IDs and sorts | extend | Rainbrook/Core/ListSort.swift | `ListID.playlists` replaces `publicPlaylists` and `personalPlaylists`. |
| List preferences | reuse | Rainbrook/Core/ListPreferences.swift | The sort and view of each list. |
| Library view | extend | Rainbrook/LibraryView.swift | Four segments, and **Playlists** shows the playlists view. |
| Playlists content | extend | Rainbrook/PlaylistsView.swift | It becomes the body of the **Playlists** segment, with three sections. |
| Public rows | reuse | Rainbrook/Core/LibraryLists.swift | `publicRows` and `PublicData`. |
| Queue sheet | reuse | Rainbrook/QueueView.swift | **Up Next** of the player stays. |
| Page header | extend | Rainbrook/PageHeaderView.swift | The lock and "Your playlist · on this iPhone" on a personal playlist page. |
| Add to Playlist sheet | extend | Rainbrook/PlaylistSheets.swift | Artwork, "N tracks" and the footer of ADR 0046 item 22. |
| Segment model | new | Rainbrook/Core/LibrarySegment.swift | Searched Rainbrook/Core and musicindex-lib. `PlaylistsSegment` is the only segment model, and this task deletes it. |
| Playlists sections model | new | Rainbrook/Core/PlaylistsSections.swift | Searched Rainbrook/Core/LibraryLists.swift and PlaylistsSegment.swift. No model gives the three sections. |

## Files to read

- ADR 0046 §Decision. ADR 0040 items 1 to 4 and 12 to 14. ADR 0044 items 35 to 44.
- `Rainbrook/RootView.swift`, `Rainbrook/SettingsView.swift`, `Rainbrook/LibraryView.swift`,
  `Rainbrook/PlaylistsView.swift`, `Rainbrook/PageHeaderView.swift`, `Rainbrook/PlaylistSheets.swift`,
  `Rainbrook/BoostSheetSections.swift` lines 195 to 240.
- `Rainbrook/Core/BrowserTabs.swift`, `Rainbrook/Core/PlaylistsSegment.swift`, `Rainbrook/Core/ListSort.swift`,
  `Rainbrook/Core/PageHeader.swift`.
- The tests in `Tests/RainbrookCoreTests/` that name `BrowserTabs`, `PlaylistsSegment`, `ListID` or
  `publicPlaylists`.

## Steps

1. `BrowserTabs.Tab`: the cases `live`, `library`, `settings`, `search`, in that sequence.
2. `RootView`: four tabs in that sequence. The Settings tab shows `SettingsView` as its root, with no **Done** at
   the root and on its pushed screens. Delete the gear `ToolbarItem`, the `showingSettings` state and the
   `RainbrookSettingsSheet` modifier. Keep each action of its `onDismiss` (for example `trackInfo.reloadSettings()`
   and the station reload): run them when a setting changes or when the Settings tab goes away. Use the symbol
   `gearshape` for the Settings tab. The tab reset to the root (`BrowserTabs.select`) works for each tab.
3. `SettingsView`: an `init` flag `isTabRoot`. When it is true, the view shows no **Done**. The boost sheet call
   stays as it is.
4. New `LibrarySegment` enum in Core: `releases`, `artists`, `tracks`, `playlists`, with `ordered`, `initial =
   .releases`, `title` and `list: ListID`. Delete `PlaylistsSegment.swift` and its tests.
5. `ListID`: replace `publicPlaylists` and `personalPlaylists` with `playlists`. Sorts Newest, Oldest, A to Z, Z to A.
   Default view `rows`.
6. `LibraryView`: the segmented control shows the four segments of `LibrarySegment.ordered`. **Playlists** shows the
   playlists content. Keep the present `LibrarySegment` view of the three item lists (rename the private view if the
   name collides).
7. Playlists content: three sections from the new `PlaylistsSections` model:
   - **Your playlists**, with the button **+ New** at the end of the section heading. It opens `NewPlaylistSheet`.
     A row shows the name and "N tracks · on this iPhone" with the SF Symbol `lock.fill`. With no personal playlist,
     the section shows "Make a playlist with + New."
   - **Curators you follow**: the curator rows of `publicRows`.
   - **Public playlists**: the followed playlists with no confirmed curator, then the public playlists that the
     listener does not follow (the sequence of the present **Other playlists**).
   - A section with no row does not show, except **Your playlists**. No footer.
   - The Library title row on **Playlists** shows only `ListControls`, and no **Select**.
8. Delete the **Queue** segment and the `QueueList` use from the playlists content. Keep `QueueList` if the
   **Up Next** sheet uses it. Else delete it.
9. Personal playlist page: the header shows `lock.fill` and "Your playlist · on this iPhone" in the place of the type
   word "Personal playlist". The actions stay **Play** and **More**.
10. **Add to Playlist…** sheet: each personal playlist row shows the artwork (or the missing art of musicindex
    ADR 0122 R-CLIENT-5), the name and "N tracks". The footer is "Your playlists stay on this iPhone. A public
    playlist is a feed. You follow it, and you cannot change it here."
11. Update each test and each code comment that names the Playlists tab, **Queue**, **Public** or **Personal** as a
    segment.

## Acceptance criteria

### Mechanical

- `BrowserTabsTests`: `BrowserTabs.Tab.allCases` is `[.live, .library, .settings, .search]`, and a new
  `BrowserTabs` has `selected == .live`.
- `LibrarySegmentTests`: `LibrarySegment.ordered` is `[.releases, .artists, .tracks, .playlists]`, the titles are
  "Releases", "Artists", "Tracks" and "Playlists", and `initial` is `.releases`.
- `PlaylistsSectionsTests`: with personal playlists, curators and public playlists, the model gives
  **Your playlists**, **Curators you follow** and **Public playlists** in that sequence. With no curator and no
  public playlist, it gives only **Your playlists**. With nothing, it gives **Your playlists** with no row.
- `grep -rn "PlaylistsSegment\|publicPlaylists\|personalPlaylists\|settingsButton" Rainbrook Tests` finds nothing.
- `swift test` passes. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

The main session examines these on the simulator. The delegate does not report them as met.

- The tab bar agrees with board B1. Each tab root has no gear.
- The Library opens on **Releases** (board B2). **Playlists** agrees with board P1.
- A personal playlist page agrees with board P3, except **Shuffle**. **Add to Playlist…** agrees with board P4.

## Checks

Run `swift test`, then `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` in `~/build/xcode/rainbrook`. Report each
result with its last lines of output. Report each file that you changed, added or deleted.
