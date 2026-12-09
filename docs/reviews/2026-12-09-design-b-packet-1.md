# Design B Packet 1: Agent Visual Checks

- Task: [design B task 001](../tasks/design-b-task-001-tabs-and-library-segments.md).
- Rules: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 1 to 9 and 17 to 23.
- Boards: `research_notes/ui-design/design-b/boards/` of musicindex-research, commit `a185f5b`.
- Device: x86sim iPhone 17 Pro, iOS 27.2, phone `s1`, dark and light.
- Screenshots: [the screenshot folder](2026-12-09-design-b-packet-1/).

This file records agent checks. The human visual checks are open.

## Results

| Board | Screen | Result |
| --- | --- | --- |
| B1, N4 | Tab bar and Live | The tabs are Live, Library, Settings and Search. Live has no gear. |
| B4 | Settings tab | Settings is a tab root with no **Done**. It opens at its root after the listener leaves it on a subpage. |
| P1 | Library, Playlists segment | The sections are **Your playlists** with **+ New**, **Curators you follow** and **Public playlists**. A personal row shows the lock and "on this iPhone". |
| P2 | Personal playlist page | The header shows the lock and "Your playlist · on this iPhone". The rows have a drag handle. |
| P4 | Add to Playlist sheet | The sheet shows only personal playlists, with art, and the footer text of the board. |

## Defects Found And Corrected

1. Board P4: the title of a playlist row in the Add to Playlist sheet had the tint color. The title has the
   primary color (`PlaylistSheets.swift`).
2. Astra inspection: the Settings tab kept the values of its subpages, so a page could show a value from before a
   change on a different screen. The tab starts at its root each time it opens (`RootView.swift`).
3. Astra inspection: the test of the sections had no fixture with curators and no public playlists. The test has
   that fixture. The code does not use the flag `FollowReadID.isActive`, so it is removed.

## Differences For Packet 2

- The Library toolbar has the leading **+** button and **Select**, and shows the sort and view buttons as separate
  icons. Packet 2 gives the **Sort and View** menu and the **Add Private Feed…** row (ADR 0046 items 9 to 16).
- Board P1 shows a large title "Library". The app shows an inline title.
- Board P4 shows a **+** tile in front of **New Playlist**. The app shows text only.
