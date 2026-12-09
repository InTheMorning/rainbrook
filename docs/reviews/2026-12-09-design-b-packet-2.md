# Design B Packet 2: Agent Visual Checks

- Task: [design B task 002](../tasks/design-b-task-002-sort-and-view-menu.md).
- Rules: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 6 to 16.
- Boards: `research_notes/ui-design/design-b/boards/` of musicindex-research, commit `a185f5b`.
- Device: x86sim iPhone 17 Pro, iOS 27.2, phone `s1`, dark and light.
- Build: commit `8ce5eba`. The Settings tab shows the stamp "8ce5eba" with no "-dirty"
  (`settings-build-stamp-dark.png`).
- Screenshots: [the screenshot folder](2026-12-09-design-b-packet-2/).

This file records agent checks. The human visual checks are open.

## Results

| Board | Screen | Result |
| --- | --- | --- |
| B2 | Library, Releases | The title row has only **Select** and the **Sort and View** button. **Add Private Feed…** is the last row of the release card, in the accent color. |
| B3 | Sort and View menu | The groups are **Sort**, **Show** and **View**, each with its heading. A check mark shows the current entry of each group. |
| B2 | Downloaded only | With no downloaded release, the list shows "No release matches this filter.", **Show All Releases** and **Add Private Feed…**. **Show All Releases** shows each release again. |
| B2 | Releases after a new start | The app opened with **Downloaded only**, the entry from before the new start. |
| B2 | Selection | During a selection, **Add Private Feed…** does not show. |
| B2 | Add Private Feed… | The row opens the sheet **Add Feed by URL** of ADR 0045 items 12 to 14. |
| P1 | Playlists menu | The menu has only **Sort** and **View**. **Playlists** has no **Select**. |
| P3 | Personal playlist page | Taken again with no snapshot labels. The header shows the lock and "Your playlist · on this iPhone". |

The tiles, the selection and the sheet were examined on a build of the same code before the commit. That build had
the stamp "b847027-dirty", so this folder has no screenshot of them.

## Defects Found And Corrected

1. Astra inspection: with **Downloaded only**, a new private feed did not show, so its message and **Undo** did not
   show. When a filter hides a release that the listener adds, the filter changes to **All releases**
   (`LibraryLists.show(_:keeping:shownIDs:)`, `ListMenuTests`).
2. Board B3: the menu showed no group headings, because each group was an inline picker with a hidden label. Each
   group is a titled section, and each entry is a toggle with a check mark (`ListControls.swift`).
3. Board B2: **Add Private Feed…** was in a card of its own below the releases. It is the last row of the last
   release section (`LibraryListSections.lastRowTitle`).

## Known Differences

- Board B2 shows a large title "Library". The app shows an inline title. Packet 1 records the same difference.
- Board B3 shows the **View** symbols at the trailing side of the entry. The system menu shows them at the leading
  side, after the check mark.
- The tile view shows the tiles in a card. Board B3 shows the tiles with no card. ADR 0044 item 13 gives the tile,
  and this packet does not change it.
- The row word is **Add Private Feed…**, and the sheet title is **Add Feed by URL** (ADR 0045 item 12). The
  glossary rows are open (ADR 0046 §Open Points).
