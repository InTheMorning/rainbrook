# Design B Packet 3: Agent Visual Checks

- Task: [design B task 003](../tasks/design-b-task-003-library-matches-in-search.md).
- Rules: [ADR 0046](../adr/0046-design-b-tabs-library-segments-and-one-list-menu.md) items 24 to 29.
- Device: x86sim iPhone 17 Pro, iOS 27.2, new phone `p3`, dark and light.
- Build: commit `bd966af`. The Settings tab shows the stamp "bd966af" with no "-dirty"
  (`settings-build-stamp-light.png`).
- Screenshots: [the screenshot folder](2026-12-09-design-b-packet-3/).
- Index answers: recorded, not live. See [Network](#network).

This file records agent checks. The human visual checks are open.

## Results

| Board | Screen | Result |
| --- | --- | --- |
| Q2 | Search, **All**, "dataman" | **In your Library** is the first section. The Index section **Tracks** comes after it (`q2-all-light.png`, `q2-all-dark.png`). |
| Q2 | Library row | The release "Digital Dust" matches only through its track "Dataman". Its second line is `Album · Angels Junk · track "Dataman"`, and the row shows the In Library mark. |
| Q2 | Scopes | **Releases**, **Tracks**, **Artists** and **Labels** do not show the section. The screenshots show **Tracks** (`scope-tracks-light.png`, `scope-tracks-dark.png`). The other three were examined in the accessibility snapshot. |
| Q2 | No Library match | "burnt paradise" has no Library match. The list starts with the Index section **Releases** (`no-library-match-light.png`, `no-library-match-dark.png`). |

To make a Library match, the agent added "Digital Dust" to the Library from its release page in the app.

## Network

The simulator has no network route. Each request of the app fails with NSURLError -1009, and a system service
of the phone gets the path `unsatisfied (No network route)`. A new phone gives the same result. At the same time,
`curl` on the host gets HTTP 200 from the Index. This fault is open, and it goes to the operator as a separate
finding.

For these checks, the agent recorded the Index answers with `curl` on the host. Then x86sim `net_mock` gave
each answer for its URL only. No answer is changed or written by hand.
[The record list](../tasks/design-b-task-003-recorded/recorded.tsv) gives the file, the time, the HTTP status and
the command of each answer:

- The capabilities and the recent releases.
- The three searches for "dataman" and the three searches for "burnt paradise".
- The release "Digital Dust" and its six tracks, which the release page needs before **Add to Library** works.

The images had no mock, so each cover shows the placeholder art. After the checks, the agent removed each mock rule
from `p3`.

The check with a live network is open.

## Known Differences

- The scope bar shows "Releases 0" on two lines. The Index scope bar comes from an earlier packet, and this packet
  does not change it.
