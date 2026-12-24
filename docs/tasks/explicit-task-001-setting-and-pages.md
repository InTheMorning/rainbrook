# Explicit Task 001: The Setting, The Lists And The Pages

This task adds the setting **Show explicit content** and sends it to each list and page of the crate. The owner is
musicindex ADR 0164 (`/home/citizen/build/musicindex/docs/adr/0164-the-phone-apps-hide-explicit-items-by-default.md`).
Read R-EXPLICIT-2, R-EXPLICIT-3 and R-EXPLICIT-4 first. Task 002 adds the marks and the report. Do not do its work here.

The pin in `scripts/build-musicindex-ffi.sh` is changed and the binding is built. Do not build the binding again.
The crate tasks are `/home/citizen/build/musicindex-lib/docs/tasks/explicit-task-001.md`, `-002.md` and `-003.md`.

## Work: the filter

All paths are in `Rainbrook/` when no folder is given.

1. `Core/SavedCatalogFilter.swift` gets `showExplicit: Bool`. The key is `rainbrook.showExplicit`, and the default is
   `false`. The value reads again in `reload()`, as the text does.
2. `filter` becomes a stored `ListFilter` that is not optional. Its `text` is an empty string when no text is saved.
   `subscription()`, `bindFilter` and `CrateList.filter` use the type that is not optional. Remove the old comment
   about the explicit items.
3. The crate opens a search again after each filter event. Thus a change of `fields` with no saved text must not change
   `filter` and must not publish. The one exception: `showExplicit` is `false`, and the set of routes or row types that
   name `not_explicit` in `FilterFields` changes. An observer of `filter`, such as `LoadID` in `BrowserPages.swift`,
   then also sees no change.
4. `showsPublicPlaylistsToggle` is true when the text is not empty.
5. A change of `showExplicit` publishes the filter, so each open list starts again. Find each place that keeps its own
   key of the filter, such as `Request` in `PlaylistsView.swift`, `LoadID` in `BrowserPages.swift`,
   `LiveView.swift` and `lastReadFilter` in `FollowsModel.swift`. Each one must react to the change.

## Work: the pages

6. A small `Sendable` type in `Core/` holds the value of the setting and the `SavedItems` of the crate.
   `openPage` and `resolved` of `ListRunner where List == FeedPage` take it as a parameter with no default, and send
   `FeedPageEvent.explicitItems` before the open event.
7. `BrowserPages.swift` sends the value of the setting and `savedItems()` of the Library model. This is also true for
   the pages that Play of an artist reads.
8. `Core/LibraryRequests.swift`: an add of one track, and `libraryTracks(for:)`, send `show: true`, because the track
   already shows. An add of a full release sends the value of the setting and the saved items. Examine each caller of
   `libraryPage` and select the value by the same rule. The page read of an Up Next item or of a followed item uses
   `show: true`.
9. A page with `isWithheld` shows the title, the note and the actions of `header.actions`. It shows no cover, no list
   section and no loading sign, and the app makes no other call of `pageActions` for it. The app also gives no cover
   from the route or from the Library.
10. `explicitNote` of a page shows as secondary text under its list: under the track rows, or under the works.
    A withheld page shows it as its content. Use the text of the crate, and do not make a second one.
11. `explicitUnknown` has no shown text in the record. Do not show it.

## Work: the setting

12. `Core/SettingsRoot.swift`: a row `explicitContent` directly after `savedFilter`, title "Show explicit content", no
    value, symbol `eye`, tile dark `#BF5AF2` and light `#AF52DE` (the system purple), accessibility ID
    `settingsRow-Show explicit content`.
13. `SettingsView.swift`: this row is a `Toggle` with the same icon tile and the same text style as the other rows. It
    has no page.
14. Text: `python3 scripts/check-strings.py --update`, then the French text "Afficher le contenu explicite" in
    `Rainbrook/Localizable.xcstrings`, then `--update` again and `scripts/build-strings.sh`. `fr-CA` has no difference.

## Work: the other changes of the binding

15. Correct each compile error. A new field `isExplicit` or `explicitUnknown` in a test constructor gets `false`, when
    the test is not about it. `pageActions` has a new parameter `privateFeed`. It is `true` only for a private feed.
16. A `switch` on `PageMenuItem` or `TrackRowAction` gets the case `report`. In this task, the case does nothing, and
    the app removes the report from the shown menus in one place. Mark that place with the text `Explicit task 002`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Saved filter store | extend | Rainbrook/Core/SavedCatalogFilter.swift | One `ListFilter` holds the two settings. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It sends the new page event. |
| Library page reads | extend | Rainbrook/Core/LibraryRequests.swift | They select the value of `show`. |
| Settings root rows | extend | Rainbrook/Core/SettingsRoot.swift | It gets one row. |
| Browser page | extend | Rainbrook/BrowserPages.swift | It shows the note and the withheld page. |

## Acceptance criteria (mechanical)

Each one is a Core test in `Tests/RainbrookCoreTests/`.

1. A new store has `showExplicit` off, and its filter has an empty text and `showExplicit` false.
2. A change of the setting survives a new store with the same defaults, and gives one value to each subscriber.
3. With no saved text, fields without `not_explicit` give no value to a subscriber. Fields that add `not_explicit` give
   one value when the setting is off, and no value when it is on.
4. The public playlists toggle does not show with an empty text.
5. The Settings root has the row directly after **Saved filter**.
6. A runner with the setting off gives a withheld page for an explicit feed. With the setting on, or with the feed in
   the saved items, it gives the rows. A release with one explicit track gives the note and a queue with no such track.
7. An add of one explicit track with the setting off gives the track.

## Visual checks

The main session does these checks: the toggle row, a page with the note, and a withheld page.

## Rules

- Read `AGENTS.md` first. Write comments and text in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Use few comments.
- `docs/adr/0042-search-reads-the-shared-query-text.md` and `docs/runbooks/iphone-setup.md` have changes of a different
  session. Do not change them. Do not change an ADR.
- Do not commit. Put temporary files of more than 100 MB in `.build/`.
- Checks: `swift build --build-tests`, `swift test`, `python3 scripts/check-strings.py`, and
  `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` for the app target. If the last command cannot run in your sandbox, say
  so in the report. The main session then runs it.
- Report each choice that this packet did not make, and each check with its result.
