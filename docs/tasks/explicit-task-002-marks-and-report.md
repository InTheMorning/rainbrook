# Explicit Task 002: The Marks And The Report

This task adds the explicit mark to the rows and the page header, and **Report This Content** to the ⋯ menus. The owner
is musicindex ADR 0164 (`/home/citizen/build/musicindex/docs/adr/0164-the-phone-apps-hide-explicit-items-by-default.md`).
Read R-EXPLICIT-5 and R-EXPLICIT-6 first. Task 001 is done and committed.

The binding is built. Do not build it again. Read
`/home/citizen/build/musicindex-lib/docs/tasks/explicit-task-003.md` for the menu items and the report functions.

## Work: the mark

All paths are in `Rainbrook/` when no folder is given.

1. One small view `ExplicitMark`: the letter "E" in a small box with rounded corners, in the secondary text color. It
   increases with the text size. Its accessibility label is "Explicit". The letter itself is not a translated text.
2. `LibraryItemLabel`, `TrackRowLabel` and `ReleaseRowLabel` in `ListControls.swift` take `isExplicit` and show the mark
   after the title, in list rows and in tiles. The mark always stays in view: a long title gets shorter, not the mark.
   With an accessibility text size, the title wraps and the mark stays after it.
3. Each caller sends the `isExplicit` of its crate row. The parameter has no default, so that the compiler finds each
   caller. A personal playlist, a station and a private playlist have no flag and send `false`.
4. The mark also shows in the Library, personal playlists, Up Next, the history and the Live tab.
5. The page header in `PageHeaderView.swift` shows the mark after the title when `header.isExplicit` is true.
6. Do not calculate the state in the app. A row with an unknown state has no mark.

## Work: the report

7. Remove the place with the text `Explicit task 002`, so the report of the crate shows in the menus.
8. `Core/AboutScreen.swift`: `AboutLinks.reportAddress` is `privacy@musicindex.org`. No other file has this address.
9. A Core function makes the `mailto:` URL from the address and a `ReportMessage`. It keeps only the
   unreserved characters of RFC 3986, and uses percent encoding for all others. A line break is `%0D%0A`.
10. The app gets the message from `reportMessage(subject:appVersion:language:)` with `appLanguage` and the version of
    `AppBuildValues.swift`. When the result is nil, the app does nothing.
11. The app opens the URL with the `openURL` action and its completion. When the result is false, a sheet shows the
    address and the full text with the button **Copy**. **Copy** puts the address, the subject and the text in the
    clipboard. The sheet also works above the player screen and above other sheets.
12. The report is the last item of the menu, after a destructive item and before **Cancel**. The label comes from
    `reportLabel(language:)`. The symbol is `exclamationmark.bubble`. The item is not a slide action.
13. The track rows and the page header have it. `MoreSheet` has it for each item of the index:
    a release, a podcast, an artist, a public playlist or a live item.
14. These menus do not have it: the player state menu (musicindex ADR 0126 R-LIBRARY-6), a private feed, a typed
    station, a personal playlist, a curator page, and a menu for
    more than one selected item. The address of a private feed must never be in a message.
15. `ReportSubject` gets the kind, the title and the GUIDs of the item. A Core function selects the kind from the crate
    values, so that a test can reach it. An artist without a feed GUID sends the values that it has.
16. The report closes a pending undo in the same way as **Add to Playlist…**.
17. If a row of the index has no ⋯ menu now, do not add one. Name each such row in the report.

## Work: the text

18. New texts are "Explicit" (French "Explicite") and the title of the sheet, which is the label of the crate. Use the
    existing "Copy". Procedure: `python3 scripts/check-strings.py --update`, the French text in
    `Rainbrook/Localizable.xcstrings`, `--update` again, then `scripts/build-strings.sh`. `fr-CA` has no difference.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Row labels | extend | Rainbrook/ListControls.swift | All rows use three labels. |
| Page header | extend | Rainbrook/PageHeaderView.swift | It shows the mark, and its menu shows the report. |
| Track row menu | extend | Rainbrook/TrackRowActions.swift | It shows the items of the crate. |
| More sheet | extend | Rainbrook/MoreSheet.swift | It gets one item. |
| Address constants | extend | Rainbrook/Core/AboutScreen.swift | ADR 0145 R-ABOUT-2 item 4 is the owner. |
| App version | reuse | Rainbrook/AppBuildValues.swift | It reads the version. |

## Acceptance criteria (mechanical)

Each one is a Core test in `Tests/RainbrookCoreTests/`.

1. The `mailto:` URL of a message with `&`, `+`, `?`, `#`, "é" and a line break gives the same subject and text after
   the decode.
2. The message of a track has its two GUIDs, and the message of a release has its feed GUID.
3. A private feed and a typed station give no report subject. Neither does a curator page or a personal playlist.
4. The kind is correct for a release, a podcast, an artist, a playlist, a track, an episode and a live item.

## Visual checks

The main session does these checks:

- The mark shows in a row, a tile and a header, also with a long title and a large text size.
- The report is the last item of each menu.
- The sheet with **Copy** shows on a simulator that has no email app.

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
