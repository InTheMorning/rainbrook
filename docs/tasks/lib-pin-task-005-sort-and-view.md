# Library Pin Task 005: Sort And View Of Each Phone List

- Owners: musicindex ADR 0122 R-CLIENT-6, R-CLIENT-7 and "The Phone Lists". Also musicindex ADR 0169 R-SINGLES-4 to
  R-SINGLES-6, ADR 0054 R-LIST-13, ADR 0053 R-LIST-8 and R-LIST-12, and ADR 0098 R-LIST-15.
- Source: Block C of `research_notes/client-apps/lib-2874c51-app-packet.md` in `../musicindex-research` (advisory).
- Start only after the commit of [task 004](lib-pin-task-004-download-settings.md).

## Goal

Each phone list with a sort or a view has one menu from the crate. The app stores the selection and draws the menu.
The crate sorts the rows.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Selections of the lists | reuse | `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift` | `ListSelections`, `readListSelections`, `ListMenu` and `ListArrangement` come from the crate. |
| Store of the selections | extend | `Rainbrook/Core/ListPreferences.swift` | It keeps the list preferences on the phone. Add one key for the bytes. |
| List of a runner | reuse | `Rainbrook/Core/SearchListRunner.swift` | `ListRunner` sends the events of each list. |
| Artist browse lists | extend | `Rainbrook/Core/SearchBrowse.swift` | `ArtistBrowseRunners` opens the lists. Send the selections at the start. |
| Tiles in two columns | extend | `Rainbrook/ListControls.swift` | The Library and the browse tabs use these tiles. Use them for a section of an artist page. |
| Menu of a crate list | new | `Rainbrook/CrateListMenu.swift` | Searched `ListControls.swift` and `SearchView.swift`. `ListControls`, `ViewMenu` and `SearchSortMenu` make their own entries. This menu replaces `ViewMenu` and the browse use of `SearchSortMenu`. |
| Track sequence of a page | extend | `Rainbrook/Core/TrackSection.swift` | It calls `pageTrackOrder`. Use it for the reverse of a personal playlist. |

## Read first

- `AGENTS.md` and `docs/adr/0050-the-browse-tabs-of-search.md`.
- The owner records in `../../musicindex/docs/adr`.
- `../../musicindex-lib/api/README.md` §Phone list controls.
- `/home/citizen/.agents/skills/asd-ste100/SKILL.md` before you write a comment or a text.

## Work

1. Store the bytes of `ListSelections.write()` under the one new key `rainbrook.lists.selections`. Read them with
   `readListSelections`. No other code reads the bytes. Give the present default view of the browse tab **Releases** as
   `browseLayout`. Do not change the keys or the behavior of the Library lists.
2. Make one main-actor owner of the selections. A change writes the bytes and tells each open list. Two open pages of the
   same kind of list then show the same selection.
3. Send `.lists(selections:)` to each `RecentFeedsList`, `ArtistBrowseList` and interactive `FeedPage` before its
   `.open` event, and again after each change. A list that only reads data in the background needs no selections.
4. Send `.nodeOptions(options:)` to each `RecentFeedsList` that a screen shows, when the options are known. Send it again
   when the options change. Give no event when a read of the options failed.
5. Draw one menu from `ListMenu` of the crate: the group of the sorts, then the group of the layouts. Omit a group with
   no entry. Use the labels, the check marks and `accessibleName` of the crate. The trigger shows `sortName` and the glyph
   of `layout`. Its touch area is 44 points or more.
6. The browse tabs **Releases**, **Podcasts**, **Artists** and **Backstage** have this menu in the title row, from the
   `menu` of the view. No `menu` means no control. With a search text, the present sort menu of the search stays.
7. The browse tabs **Releases** and **Podcasts** use their own `layout` of the crate. They do not read the view of the
   Library **Releases** from this change on. **Artists** and **Backstage** also show tiles. A tile of an artist with no
   image has the logo shape.
8. Remove the interim code in `SearchView.swift` that calls `readListSelections(json: nil, …)`. Delete
   `SearchBrowse.sortMenu`, `SearchBrowse.viewList` and `ViewMenu` with their tests when nothing uses them.
9. The letter rail and its jumps use the direction of the name sort. Do this for `RecentFeedsList` too if its view has
   letters.
10. Each section of an artist page, an artist name page, a label page and each other Backstage page has the menu at the
    right of its heading, from `ReleaseSection.menu`. Show the rows in the sequence of `ReleaseSection.rows` and in
    `ReleaseSection.layout`. Do not put the button in the heading element. VoiceOver finds the heading and the button
    separately.
11. Play, Shuffle and the downloads of an artist page keep the sequence of `works.listed` and `artistPlayItems`. A sort
    does not change them.
12. The page of a group of singles calls `singlesPageList(page:selections:language:)`. Its `order` gives the sequence of
    the rows, and of **Play N Singles**. Its `menu` has the place of item 6.
13. On a public show page, show the rows in the sequence of `FeedPageView.episodes`. On a page of a Library show, call
    `libraryEpisodesList(tracks:selections:language:)` with the tracks of `showEpisodes`. The queue keeps the source rows.
    The menu has the place of item 6, before ⋯.
14. A personal playlist page has **Reverse order** in ⋯ from `reverseItem`. It changes only the shown sequence. The move
    control and the move actions show only when `canMoveRows(kind:reversed:)` is true. A tap on a row plays the correct
    track, and Play keeps the stored order.
15. `ListSort.title` for the two page order values must not show a raw value. When a crate label replaces each use of
    a title, delete that title.
16. Give each new app text to `Rainbrook/Localizable.xcstrings` with its `fr` text. Run `scripts/check-strings.py`.

## Do not

- Do not sort rows in the app for a list of this task.
- Do not add a menu to the browse tab **Tracks**, the Live tab, the queue, the history, the section "Playlists" of a
  curator page, or the Library views "Shows" and "Episodes". ADR 0122 open point 6 waits for the operator.
- Do not change an ADR, `AGENTS.md` or a runbook. The main session writes that text. Report each sentence there that your
  change makes incorrect.
- Do not commit. Do not start a simulator. Do not delete files with a wildcard. Put no file of more than 100 MB in `/tmp`.

## Acceptance criteria

Mechanical, with a test in `Tests/RainbrookCoreTests`:

1. The stored bytes come back after a new start. Bytes that the crate cannot read give the defaults.
2. A change of "Singles" does not change "Albums and EPs".
3. A runner sends the selections before the first request of its list. A browse list with a stored sort sends one first
   request, not two.
4. The browse tab **Releases** with the sort A to Z asks `feeds/by-name` when the node options permit it.
5. A change of the view sends no request.
6. The queue of a show page has the same tracks in each sort.
7. A reversed personal playlist permits no move, and the stored order does not change.
8. The browse view and the Library view are independent.
9. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

Visual, for the main session or the operator:

1. The trigger is not cut at the largest text size, and the heading stays readable.
2. A section of an artist page changes between Rows and Tiles, and only that section changes.
3. A browse artist with no image has the logo shape in its tile.

## Report

Give the changed files, the test result, each decision that this file does not give, and each document sentence that is
now incorrect. Say what you did not check.
