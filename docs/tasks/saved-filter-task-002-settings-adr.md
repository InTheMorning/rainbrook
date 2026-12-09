# Saved filter task 002: ADR 0048 consolidates ADR 0040 and adds the saved filter setting

- Status: done. The main session wrote the code of items 66 to 74 and the tests. ChatGPT Terra wrote the consolidated record and changed the mentions. The main session examined the diff.
- Decision: ADR 0048 (this task writes it). It supersedes ADR 0040 and closes musicindex ADR 0128 "What This Record
  Leaves Open" item 2 for the iPhone app.
- Operator choice, 2026-12-09, relayed by the orchestrator session: the iPhone app puts the saved filter field in the
  same place as Rainbrook for Android (Android ADR 0005, option A). A row **Saved filter** in the Settings root opens a
  page with the field and its help text. The operator can change this at the human check.
- Operator choice, selected by Rainbrook, 2026-12-09: ADR 0040 has three "Changed by" lines (ADR 0044, ADR 0046 and
  ADR 0047). The saved filter row is a fourth change of item 12. Thus ADR 0048 restates each live rule of ADR 0040,
  with the changes of those three records, and ADR 0040 moves to the archive (global `CLAUDE.md` §Consolidate A
  Changed Decision). ADR 0047 is the example of this method.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each document line in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Check each changed document
  with `python3 /home/citizen/.agents/skills/asd-ste100/scripts/ste_lint.py --no-heuristics FILE`.

## Goal

ADR 0048 is the current record of the tabs, Settings, the pages, the player and the boost sheet. It keeps the section
names and the item numbers 1 to 65 of ADR 0040, and it adds §The saved filter with items 66 to 74. Each live
reference to ADR 0040 names ADR 0048.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Consolidated record method | reuse | docs/adr/0047-boosts.md | The header lines and the archive of ADR 0036 show the method. |
| Archive of a superseded ADR | reuse | docs/archive/adr/0036-boosts.md | The status line and the relative links of an archived record. |
| ADR link check | reuse | scripts/check.sh | It runs `check_adr_links.py` with `--bar-from 0024`. |

## Files to read

- `docs/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md`, all.
- The changes of ADR 0040 in `docs/adr/0044-the-library-holds-items-downloads-and-personal-playlists.md` (its
  "Changes: ADR 0040" line, item 35), `docs/adr/0046-design-b-tabs-library-segments-and-one-list-menu.md` (items 1
  to 4: items 1, 3, 12, 13 and 14 and the tab criteria) and `docs/adr/0047-boosts.md` (item 39).
- `docs/adr/0047-boosts.md` lines 1 to 60, and `docs/archive/adr/0036-boosts.md` lines 1 to 15.
- `docs/adr/README.md`.

## Files to change

- Make `docs/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md`.
- `git mv docs/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md docs/archive/adr/`. Then change its status
  line and its relative links, as `docs/archive/adr/0036-boosts.md` shows.
- `docs/adr/README.md`: remove the row of ADR 0040. Add the row of ADR 0048.
- Each current ADR in `docs/adr/` that names ADR 0040: change a "Changes:" line or a "Related:" link to the archive
  path. Change each other mention of "ADR 0040 item N" or "ADR 0040 §Name" to "ADR 0048 item N" or "ADR 0048 §Name".
  The item numbers do not change.
- `docs/architecture/overview.md`, `docs/runbooks/iphone-setup.md` and `docs/plans/mockup-build-phase-plan.md`: the
  same change of each mention.
- The code comments in `Rainbrook/` and `Tests/` that name ADR 0040: the same change. Do not change
  `Rainbrook/Core/SettingsRoot.swift`, `Rainbrook/SettingsView.swift` or
  `Tests/RainbrookCoreTests/SettingsRootTests.swift`. The main session changes those files.
- The task files in `docs/tasks/` and the reviews in `docs/reviews/`: change only each relative link to the ADR 0040
  file, to the archive path. Do not change their text. They are records of the past.
- Do not change `AGENTS.md`. The main session changes it.

## Steps

1. Write ADR 0048 with these header lines, in this sequence:
   - `# ADR 0048: The tabs, Settings, the pages, the player and the boost sheet`
   - Status: accepted. Copy the rest of the status of ADR 0040. Add: §The saved filter has code from saved filter
     task 002. Its visual criteria are open.
   - Date: 2026-12-09.
   - `- Supersedes: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md), The tabs,
     Settings, the pages, the player and the boost sheet. ADR 0040 had three "Changed by" lines (ADR 0044, ADR 0046
     and ADR 0047). The saved filter row is a fourth change of item 12. This record restates each live rule of ADR
     0040, with the changes of those three records, and keeps its section names and its item numbers.`
   - Each "Revised:" line, each "Operator choice" line and each "Changes:" line of ADR 0040, with the same text.
     A "Changes:" line of ADR 0040 to ADR 0036 points to the archive path of ADR 0036.
   - The three operator choice lines and the "Closes:" line of the section "Text of the saved filter" below.
   - "Class", "Related" and "Evidence" of ADR 0040. In "Related", add Rainbrook for Android ADR 0005 as text with no
     link: `~/build/rainbrook-android/docs/adr/0005-the-saved-filter-setting.md`. Add musicindex ADR 0128.
2. Copy §Context of ADR 0040. Add the paragraph "Context of the saved filter" below at its end.
3. Copy §Decision of ADR 0040, items 1 to 65, with the section names. Apply these changes:
   - Items 1, 3, 12, 13 and 14: write the text that ADR 0046 items 1 to 3 give. The tabs are **Live**,
     **Library**, **Settings** and **Search**. No tab root has a **Settings** button. Settings is a tab with no
     **Done**. Item 14 keeps the **Done** of the Auto-boost sheet that opens from the boost sheet (ADR 0046 item 4).
   - Item 12: five rows, in this sequence: **Playback**, **Wallet**, **Boosts**, **Saved filter** and
     **Diagnostics**. Add the value line "**Saved filter**: the saved text, or "Off" (item 66)."
   - Item 17: add the sentence "The saved filter field is not such a field. Items 70 and 71 give its save moment."
   - Item 35: write the change of ADR 0044.
   - Item 39: write the change of ADR 0047. The player shows the auto-boost heart of ADR 0047 §The signals, not the
     auto-boost line.
4. Add the section "### The saved filter" with the items 66 to 74 of "Text of the saved filter" below, after
   §The message of an action and before "## Alternatives Considered".
5. Copy "## Alternatives Considered", "## Consequences" and "## Open Points" of ADR 0040. Add the alternative, the
   consequence and the open points of "Text of the saved filter".
6. Copy "## Acceptance Criteria". Apply the changes of ADR 0046 to the tab and Settings criteria. Add the mechanical
   and the visual criteria of "Text of the saved filter".
7. Archive ADR 0040, and change the index, the ADRs, the documents and the comments that "Files to change" names.
8. Run the checks.

## Text of the saved filter

Use this text without a change, except to correct a confirmed STE defect.

Header lines:

```markdown
- Operator choice, 2026-12-09, relayed by the orchestrator session: the saved filter field is in the Settings root,
  in the same place as Rainbrook for Android ADR 0005 (option A). A row **Saved filter** opens a page with the field
  and its help text. The operator can change this choice at the human check.
- Operator choice, selected by Rainbrook, 2026-12-09: the saved filter field stores its text when the listener
  presses **Done** on the keyboard and when the page closes, not at each change (item 70). Each part of a query is
  a different filter. A store at each change sends a new catalog request at each key.
- Operator choice, selected by Rainbrook, 2026-12-09: a warning shows in the `warning` color token, and an error in
  the `danger` color token of musicindex-assets.
- Closes: musicindex ADR 0128 "What This Record Leaves Open" item 2, for the iPhone app.
```

Context of the saved filter:

```markdown
musicindex ADR 0128 gives one saved filter text that the app sends with each catalog request. The crate makes the
check of the text, and the app stores the text. Before this record, the iPhone app stored the text in
`UserDefaults` (`SavedCatalogFilter`) and had no field to change it. A launch argument set the text.
```

The section:

```markdown
### The saved filter

66. The **Saved filter** row of the Settings root (item 12) shows the saved text at its end on one line. When the
    text is long, the row cuts it at the end and shows an ellipsis. When no text is saved, the row shows "Off". The
    row opens the page **Saved filter** in the navigation stack of Settings.
67. The page has the title **Saved filter** and a back button. It has one text field on one line, with no automatic
    correction and no automatic capital letter. The empty field shows the example `-host:wavlake.com`.
68. The help text below the field is: "Search hides each result that this filter removes. Use a minus sign before
    each term. Example: -host:wavlake.com hides the releases from wavlake.com. Clear the field to show all
    results."
69. The page has no **Save** button and no **Done** button.
70. The app checks and stores the text when the listener presses **Done** on the keyboard, and when the page
    closes. Before the check, the app removes the spaces at the start and at the end. The check is
    `savedFilterCheck` of musicindex-lib (musicindex ADR 0128 R-QUERY-24 items 3 to 5).
71. When the check gives an error, the app keeps the previous saved text (musicindex ADR 0128 R-QUERY-24 item 4).
    The page shows each error below the field in the `danger` color. When the listener closes the page with an
    error, the row shows the previous saved text.
72. When the check gives a warning, the app stores the text. The page shows each warning below the field in the
    `warning` color (musicindex ADR 0128 R-QUERY-24 item 5).
73. A change of the text in the field removes the errors and the warnings that the page shows.
74. The app keeps the saved text in `UserDefaults.standard` with the key `rainbrook.catalogFilter.text`. A launch
    argument `-rainbrook.catalogFilter.text TEXT` sets it for a simulator check. The key does not change without a
    new record.
```

Alternative:

```markdown
### The saved filter field in Search

The field can be in the Search tab, adjacent to the search field. The listener then sees the filter where it
applies. But two fields with query text on one screen are easy to mix up, and Rainbrook for Android has the field in
Settings. The two apps keep one place.
```

Consequence:

```markdown
- The Settings root has five rows. The launch argument stays for the simulator checks.
```

Open points:

```markdown
- The glossary row for **Saved filter** and "Off" (musicindex ADR 0087 R-WORD-13). The glossary is in the
  musicindex repository.
- Android ADR 0005 shows the error state on the field. The iPhone page shows the error text only, because a SwiftUI
  `TextField` in a `Form` has no error state. A musicindex ADR can give one layout to the two apps.
```

Mechanical criteria:

```markdown
- `SettingsRootTests`: the Settings root model gives **Playback**, **Wallet**, **Boosts**, **Saved filter** and
  **Diagnostics**, in that sequence. The **Saved filter** value is "Off" for an empty text and for a text with only
  spaces, and the trimmed text for other text (items 12 and 66).
- `SavedFilterEditorTests`: the editor model stores a text with no error, keeps the previous text for a text with
  an error and shows the error, stores a text with a warning and shows the warning, removes the spaces at the ends,
  and removes the shown errors and warnings after a change of the text (items 70 to 73).
```

Visual criteria:

```markdown
- The **Saved filter** row shows "Off" with no saved text, and `-host:wavlake.com` after a save.
- The page shows the field, the example and the help text.
- The page shows an error for the text `rain`, and a warning for the text `-host:wavlake`.
- After a save of `-host:wavlake.com`, the Search root shows the note of musicindex ADR 0128 R-QUERY-26 item 5.
```

## Checks

- `python3 /home/citizen/.agents/skills/project-baseline/scripts/check_adr_links.py --bar-from 0024 .` passes.
- `grep -rn "ADR 0040" docs/adr Rainbrook Tests docs/architecture docs/runbooks docs/plans` gives only "Changes:"
  lines, "Supersedes:" lines and links to the archive path, and the three files that the main session changes.
- The STE checker gives no error on the lines that you wrote in ADR 0048.

## Acceptance criteria

Mechanical:

1. ADR 0048 has items 1 to 74. Items 1 to 65 have the numbers of ADR 0040. A diff of each item of ADR 0040 to the
   same item of ADR 0048 shows only the changes that step 3 names.
2. The link check of "Checks" passes.

Visual: none.
