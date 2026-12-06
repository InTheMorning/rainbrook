# The accepted mockups: phase plan

- Status: the operator answered the questions on 2026-12-05. Each phase is done, except a part of phase 4. The artist groups of ADR 0044 item
  5 wait for a musicindex-lib function that gives the artist of a release. The curator rows have code
  ([mockup task 022](../tasks/mockup-task-022-curator-rows.md)). The visual checks are open.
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

- musicindex-lib `c6ef74a` or a subsequent commit exports `short_address`. The operator pushed it. Phase 8 needs
  `c03b25a` or a subsequent commit (ADR 0042 §Open Points). The operator pushed it.
- The website session adds the glossary rows before each screen ships (ADR 0040 and ADR 0044 §Open Points).
- The live node serves `GET /v1/node/capabilities` with `search_exclusion_only` and `search_medium`. It lists
  `search_role_filter` after the deploy of Stophammer `dd804fe`. Until then, phase 8 keeps `role:` off (ADR 0042
  §Open Points).

## Phases

Each phase is one task packet in `docs/tasks/`, one gate run and one commit. A phase starts after the commit of the
phase before it, except where the list says that two phases can run at the same time.

1. **The keyboard.** ADR 0043: the shared modifier, its use in each view with a text field and its
   `scripts/check.sh` search.
2. **Settings.** ADR 0040 items 12 to 30, with the edit result of item 18, except **Download what you add** (phase
   6). `StreamSettingsDraft` and **Save** go away. The station rows stay at the top of Settings until phase 3, and
   the **Boost history** row stays on the Boosts screen.
3. **Tabs and Live.** ADR 0040 items 1 to 11: the Live sections, **Stations** with the editor and **Delete
   Station**. The **Playlists** tab comes in phase 4. The message of an action with **Undo** stays in the row until
   the next action (ADR 0040 items 59 to 65). No toast and no timer.
4. **The Library store and lists.** ADR 0044 items 1 to 16 and 35 to 37: the store, the segments, the list controls,
   the Library state, and the **Playlists** tab of ADR 0040 item 1 with the **Public** list. The segmented control
   and the selected look of ADR 0041 items 7 to 9 and 12, because the Library segments are their first use.
5. **Selection and the More sheet.** ADR 0044 items 17 to 24 and 45 to 49, and the change of ADR 0034 for a list.
6. **Downloads.** ADR 0044 items 25 to 34, and the row **Download what you add** of ADR 0040 item 22.
7. **Personal playlists.** ADR 0044 items 38 to 44, and **Personal** with the segmented control of ADR 0044 item 35.
8. **Search.** ADR 0042, with the binding at the minimum commit. It deletes the Swift copy of the order key.
9. **Page header, player and info menu.** ADR 0040 items 31 to 51, with the grain of ADR 0041 items 10 and 11. Core
   computes the grain tile from the token text `grain.svg` with the reference algorithm of SVG 1.1 (task 014).
10. **The boost sheet.** ADR 0040 items 52 to 58: the send group, **Payments** with `short_address`,
    **Auto-boost** and **Boost history**. The **Boost history** row of the Boosts screen opens the same history
    (item 28).
11. **Documents.** The runbook device checks, `docs/architecture/overview.md` and `AGENTS.md`. The archive of each
    record whose rules a test now enforces.

## Checks

- Each phase: the mechanical criteria of its records and `scripts/check.sh`.
- The visual criteria of each record wait for a Mac and an iPhone. Report them as open until a person completes
  them.

## Phase order

- Operator choice, selected by Rainbrook, 2026-12-05: each base part comes in the phase of its first use. A part
  that no screen uses is dead code (global rule "Delete dead things"). So the segmented control moves to phase 4,
  the grain to phase 9 and the edit result to phase 2.
- Operator choice, selected by Rainbrook, 2026-12-05: a part stays in its old place until the phase that gives its
  new place. Thus each feature stays reachable after each phase. The station rows leave Settings in phase 3.
- Open for the operator: the mini player shows the track title and the artist. ADR 0040 item 40 says that it shows
  the source name, and item 2 points to an item that does not exist (task 017 §Operator choices).
- Operator choice, selected by Rainbrook, 2026-12-06: the glow values come from the group `glow` of `tokens.json`
  (musicindex-assets `676b594`, [mockup task 018](../tasks/mockup-task-018-glow-tokens.md)). The height and the
  insets of the glow are layout values of the app and have no token.
- Operator choice, selected by Rainbrook, 2026-12-05: phase 7 starts after the commit of phase 6. Phase 5 gave
  `MoreSheet.swift`, `ActionMessage.swift` and `BrowserPages.swift`, and the two phases change each of them.
- Operator choice, selected by Rainbrook, 2026-12-05: the **Playlists** tab comes in phase 4 with **Public** only.
  Phase 4 removes the follow rows from the Library, so the followed curators and playlists need their tab then.
  Phase 7 adds **Personal**. The other choices of phase 4 are in
  [mockup task 005](../tasks/mockup-task-005-library-views.md) §Operator choices.
