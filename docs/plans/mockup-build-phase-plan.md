# The accepted mockups: phase plan

- Status: waits for the answers of the operator to the questions in ADR 0040 and ADR 0044 §Open Points. No phase
  started.
- Decision: this plan does not make rules. These records own them:
  - [ADR 0040](../adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md): the tabs, Settings, the pages, the
    player and the boost sheet.
  - [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md): the colors, the segmented
    control and the grain.
  - [ADR 0042](../adr/0042-search-reads-the-shared-query-text.md): Search.
  - [ADR 0043](../adr/0043-the-on-screen-keyboard-closes-as-in-system-apps.md): the keyboard.
  - [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md): the Library, the
    downloads and the personal playlists.
- Before: the [browser and queue plan](browser-and-queue-phase-plan.md).

## Goal

The app has the screens of the mockups that the operator accepted on 2026-12-05. These are the four tabs, Settings
in four screens, the page header and the Library of items with downloads. They also include the personal
playlists, the search of musicindex.org and the boost sheet with the splits and the history.

## Non-goals

- No episode, no show target and no song list of an episode (the browser and queue plan §Non-goals).
- No account and no sync. The Library and the personal playlists stay on the phone (ADR 0044).
- No Library field in Search (ADR 0042 item 2).
- No storage screen for downloads (ADR 0044 §Consequences).

## Assumptions

- musicindex-lib `3f16698` or a subsequent commit is the minimum binding (ADR 0042 §Open Points). The operator
  pushes it before a Mac build.
- The lib session exports `short_address` from musicindex-ffi before phase 9. Until then, a split row shows the full
  address (ADR 0040 §Open Points).
- The website session adds the glossary rows before each screen ships (ADR 0040 and ADR 0044 §Open Points).
- The live node serves `GET /v1/node/capabilities` with `search_exclusion_only` and `search_medium`. It lists
  `search_role_filter` after the deploy of Stophammer `dd804fe`. Until then, phase 8 keeps `role:` off (ADR 0042
  §Open Points).

## Phases

Each phase is one task packet in `docs/tasks/`, one gate run and one commit. A phase starts after the commit of the
phase before it, except where the list says that two phases can run at the same time.

1. **Base parts.** The segmented control, the selected look and the grain values of ADR 0041 items 7 to 12. The
   keyboard modifier and its `scripts/check.sh` search of ADR 0043. The edit result of ADR 0040 item 18.
2. **Settings.** ADR 0040 items 12 to 30. `StreamSettingsDraft` and **Save** go away. The station rows leave
   Settings.
3. **Tabs and Live.** ADR 0040 items 1 to 11: four tabs, the Live sections, **Stations** with the editor and
   **Delete Station**. The message of an action with **Undo**, from the answer of the operator.
4. **The Library store and lists.** ADR 0044 items 1 to 16 and 35 to 37: the store, the segments, the list controls,
   the Library state and the **Public** list.
5. **Selection and the More sheet.** ADR 0044 items 17 to 24 and 45 to 49, and the change of ADR 0034 for a list.
6. **Downloads.** ADR 0044 items 25 to 34. Phases 6 and 7 can run at the same time in separate worktrees, because
   they change different files.
7. **Personal playlists.** ADR 0044 items 38 to 44.
8. **Search.** ADR 0042, with the binding at the minimum commit. It deletes the Swift copy of the order key.
9. **Page header, player and info menu.** ADR 0040 items 31 to 51.
10. **The boost sheet.** ADR 0040 items 52 to 58, with `short_address`.
11. **Documents.** The runbook device checks, `docs/architecture/overview.md` and `AGENTS.md`. The archive of each
    record whose rules a test now enforces.

## Checks

- Each phase: the mechanical criteria of its records and `scripts/check.sh`.
- The visual criteria of each record wait for a Mac and an iPhone. Report them as open until a person completes
  them.
