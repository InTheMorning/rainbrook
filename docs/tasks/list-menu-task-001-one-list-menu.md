# List Menu Task 001: One List Menu On Each List

Each list of Rainbrook gets one list menu, and musicindex-lib gives its content. The owner is musicindex ADR 0181. Read
`/home/citizen/build/musicindex/docs/adr/0181-each-phone-list-has-one-list-menu.md` first. The mockup is
`/home/citizen/build/musicindex-research/research_notes/ui-design/mockups/list-controls/a.png`.

Write prose and comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Do not
commit. Change no file in `docs/adr/`, `docs/runbooks/` or `AGENTS.md`, because the main session changes them. Do not stage or delete `.claude/`.
Put a temporary file of more than 100 MB in `.build/`, and delete your temporary files.

## The Interface Of musicindex-lib c4f0d1b

`scripts/build-musicindex-ffi.sh` already has the new pin. The gate runs that script.

- `ListMenu` is `groups: [ListMenuGroup]`, `filterActive` and `accessibleName`. `ListMenuGroup` is `title: String?` and
  `entries`. `ListMenuEntry` is `choice: ListMenuChoice`, `label` and `checked`.
- `ListMenuChoice` is `.sort(sort:)`, `.show(show:)`, `.view(layout:)`, `.shuffle`, `.clear` or `.select`.
- `ListShow` is `.allReleases`, `.downloadedOnly` or `.privateFeedsOnly`.
- `libraryListMenu(list:state:language:) -> ListMenu?` gets a `LibraryMenuState`: `sort`, `show`, `layout`, `rowCount` (the
  rows after the filter), `selectableCount` and `selecting`.
- `PlaybackQueue.listMenu(selecting:language:) -> ListMenu?`. `canShuffleUpNext` is deleted.
- `SearchListScopeView` and `SearchListAllView` have `menu: ListMenu?`. `SearchListSort` is deleted, and `ListSort` has
  `.relevance`.
- No menu (`nil`) means no control.

## Work

1. `Rainbrook/CrateListMenu.swift` is the one view of the control and has the only use of
   `line.3.horizontal.decrease` for a list. It gets a `ListMenu` and a closure for the `ListMenuChoice`. A second initializer
   with a `PhoneList` stores a sort or a view in `PhoneListPreferences.shared`, as now.
   - Each group is a `Section`, so that the menu has a separator between two groups. A group with a title uses a `Toggle`
     for each entry, as now. A group with no title uses a plain `Button`. An entry has no glyph.
   - The label is only the symbol, with a frame of 44 by 44 points or more. With `filterActive`, a dot of 8 points in
     `ColorTokens.accent` is at the top trailing corner of the symbol and does not cover it. VoiceOver ignores the dot and reads
     `accessibleName`.
   - In a section header, the control has no fill. In the bar, it is a usual bar button.
2. Library (`LibraryView.swift`, `PlaylistsView.swift`): the menu comes from `libraryListMenu`. The bar has the list
   menu at the trailing end. Only in Select mode, **Select all** or **Clear Selection** is immediately before it. `.select`
   starts Select mode. A new **Show** ends the selection, as now. On **Playlists**, `rowCount` is the count of the rows of
   the three sections, and `selectableCount` is 0. Delete `ListControls`.
3. Queue (`QueueView.swift`, `RadioPlayer.swift`): the header of **Queue** has its title and the list menu at the
   trailing end, in one `HStack` at each text size. The header and the menu also show when **Queue** has no row. Delete the
   texts **Shuffle** and **Clear**. The bar has **Cancel** at the leading edge only in Select mode, and no **Select**. Replace
   `canShuffleUpNext` with a function beside `queueSelection` that gives the menu. The actions do not change: `.clear`
   calls the present `remove` with Undo.
4. Search (`SearchView.swift`): the results use `menu` of the shown scope, or of `search.all`, and a choice sends
   `.sort(sort:)`. Delete `SearchSortMenu` and `searchSortTitle`. The browse tabs keep their menus.
5. Pages (`BrowserPages.swift`, `PrivateReleasePage.swift`, `SinglesPageView.swift`): the control stays at its place. In
   `sectionHeading`, use one `HStack` at each text size, because the control is now only a symbol.
6. Core: delete the struct `ListMenu`, `ReleaseShow` and the sort titles. `ListShow` takes the place of `ReleaseShow`. Give it
   `RawRepresentable` and `CaseIterable`, as `ListSort` has. **Its stored strings stay `all`, `downloadedOnly` and
   `privateOnly`**, so that a saved selection continues to apply. `ListSort.relevance` has the raw value `relevance`. It is not in
   `allCases`, and `ListOrder.sorted` does not change the sequence of the rows for it. Keep the row filter
   in `LibraryPresentation`. In `ListSelection`, the text **Clear** becomes **Clear Selection**.
7. Texts: delete each app text that has no more use, such as "Sort and View". Run `scripts/check-strings.py --update`, add
   the French texts (« Effacer la sélection »), then run `scripts/build-strings.sh`.
8. Tests: change the unit tests for the new types, and delete a test that has no more subject. Keep the filter tests.
   `UITests/`: one shared helper opens the list menu and taps an entry. The control has a label that starts with
   "List Options". Use the helper at each use of "Sort and View", of "View, now", of **Select** in Library and Queue, and of the
   search control "Sort". Then add the checks 6 and 7 below.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| List menu view | extend | Rainbrook/CrateListMenu.swift | It draws a menu of the crate. It gets the groups, the dot and the closure. |
| Saved sort and view of the phone lists | reuse | Rainbrook/Core/ListPreferences.swift | It stores the selection of each list. |
| Selection | extend | Rainbrook/Core/ListSelection.swift | The text **Clear Selection** changes. |
| Row filter of Releases | extend | Rainbrook/Core/LibraryPresentation.swift | It uses `ListShow` of the crate. |
| UI test harness | extend | UITests/RainbrookUITests/QueueUITests.swift | The present tests open the old controls. |

## Acceptance criteria (mechanical)

1. The stored strings of **Show** are `all`, `downloadedOnly` and `privateOnly`. An unknown string gives `.allReleases`.
2. Each list other than **Releases** gives `.allReleases`.
3. `ListOrder.sorted` with `.relevance` keeps the sequence.
4. A search for `SearchSortMenu`, `ListControls(`, `ReleaseShow`, `canShuffleUpNext` and "Sort and View" in `Rainbrook/`,
   `Tests/` and `UITests/` finds nothing. `line.3.horizontal.decrease` is only in `CrateListMenu.swift` and
   in the **Saved filter** row (`Core/SettingsRoot.swift` and its test).
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` has exit code 0.
6. UI test: the bar of Library and the queue screen has no control **Select** outside the list menu (musicindex ADR 0181
   check 7).
7. UI test: **Select** in the list menu of Library and of **Queue** starts Select mode. **Done** in Library and **Cancel** in
   the queue end it (musicindex ADR 0181 check 8).

A delegate writes the UI tests and builds them. The main session runs them on a simulator.

## Acceptance criteria (visual)

These are the visual checks 1 to 4 of musicindex ADR 0181. They are for the operator.

## Results of the agent checks, 2027-01-01

- `scripts/check.sh` has exit code 0. The UI tests gave 33 passed, 1 skipped (`testAPlaylistRowMovesToTheTop`) and 1 failed
  (`testBellAndNotificationsSettings`). That test then passed in two of three runs on the same build, and its two failures
  gave different audit issues. It examines the live reminders and Settings, and no list menu. Its correction is open.
- `testTheListMenuOfReleasesShowsSelectWithNoScroll` is check 9 of ADR 0181. It fails on a build with the flat menu.
- Visual check 2: the dot is clear of the symbol on the simulator, in dark and light.
- Operator choice, 2027-01-01, relayed by the orchestrator session: on the iPhone, **Sort** is one submenu row with the current
  sort (musicindex ADR 0181 R-PHONEMENU-2 item 9). The flat menu of **Releases** was higher than the limit of iOS, and
  **Select** showed only after a scroll.
- Visual check 3: with the default text size, the open menu of **Releases** shows **Select** with no scroll on the simulators
  of the iPhone 17 Pro and the iPhone SE. With the largest text size on the iPhone SE, the menu needs a scroll.
- Orchestrator choice, 2027-01-01, open for the operator: a menu with only the group **Sort** shows its entries with no
  submenu (R-PHONEMENU-2 item 9). The menu of the search results is an example.
  `testTheListMenuOfSearchResultsShowsTheSortsWithNoSubmenu` is check 10 of ADR 0181.
- Visual check 4: the heading of an artist section is not cut with the largest text size. The header of **Queue** was not
  examined with that size.
