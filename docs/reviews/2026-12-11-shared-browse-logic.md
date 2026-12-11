# Shared Browse Logic Checks, 2026-12-11

This report is for the change to musicindex-lib `c1b23fd` (musicindex ADR 0117 R-CORE-1 and
[ADR 0050](../adr/0050-the-browse-tabs-of-search.md) items 18 to 29). It makes no rule. It is advisory.

A result in this report is an agent result. It is not the check of a person, and each visual criterion stays open
for a person.

## The Deleted Copies

The crate `musicindex-api` now gives the letter groups, the letters of the rail and the automatic loads. The app has
no second copy of these parts:

- `ArtistBrowseSection`, `ArtistBrowseView.sections` and `SearchBrowse.showsRail`.
- `LetterRail.letters`, `shown(limit:)`, `marked(_:in:)`, `letter(at:)` and `step(from:by:)`.
- `continuation(of:at:)`, `continued()` and the comparison of row arrays in `ListPosition`.

The touch position, the scroll position, the timers and the selected letter stay in the app.

## Mechanical Criteria

`SearchListRunnerTests` checks the automatic loads at the two edges of the artist list and at the end of the tracks
list. It also checks a repeated page and a new sort. The case files of musicindex-lib check the letter groups and the
rail. `scripts/check.sh` gives the result of the full gate.

## Visual Checks On The Simulator

Phone `p3` (iPhone 17 Pro, iOS 27.2) cannot reach the live node. It used recorded answers for the artists and
made answers for the tracks and for "X".

| Check | Agent result |
| --- | --- |
| The headings and the rail | Passed ([screen](2026-12-11-shared-browse-logic/headings.png)). |
| A drag along the rail to "M" | Passed ([screen](2026-12-11-shared-browse-logic/rail-drag.png)). |
| A letter with no artist | Passed. "X" goes to the artists of "Y", and the rail marks "Y" ([screen](2026-12-11-shared-browse-logic/letter-with-no-artist.png)). |
| Earlier rows after a jump | Passed after the jump to "X": the rows of "W" show above "Y" ([screen](2026-12-11-shared-browse-logic/earlier-rows.png)). |
| No flash during a load of earlier rows | **Failed** after the jump to "K". See the next section. |
| The end of **Artists** | Passed. The list stops at "Zz Tower" ([screen](2026-12-11-shared-browse-logic/list-end.png)). |
| The end of **Tracks**, past a page with only repeated rows | Passed. The list stops at track 60, after three requests ([screen](2026-12-11-shared-browse-logic/tracks-end.png)). |
| **Newest** | Passed. The list has no heading and no rail ([screen](2026-12-11-shared-browse-logic/newest.png)). |
| **Releases** | Passed. The list scrolls and shows its rows ([screen](2026-12-11-shared-browse-logic/releases.png)). |
| A jump that fails | The rail stays, and the list shows "musicindex is not available". |

## The Flash After A Letter Jump

After the jump to "K", the list loads the rows before "K". For a moment, it shows the first rows of the new page
([flash](2026-12-11-shared-browse-logic/flash-after-jump-to-k.png)). Then it goes back to "K"
([end](2026-12-11-shared-browse-logic/jump-to-k-settled.png)). Two screenshot or snapshot series showed "H", and one of
them also showed "G". The simulator is slow, so the time on an iPhone is not known.

The first rows of the new page are on the screen during the flash. Thus the app asks for the next earlier page also.
The jump to "K" made three requests for earlier rows, and one request is sufficient. The third request had no recorded
answer, so the number with the live node can be higher.

The cause is in the view code. `ArtistBrowseListView` puts the new rows in the list first, and
`BrowseRowPositions.place` corrects the scroll position after that. This sequence is the same in commit `442ee73`, so
the flash is probably older than this change. A comparison with the old build did not run, because the simulator
server disconnected.

## Independent Review

A ChatGPT run (`gpt-6-astra`) examined the diff. The main session examined each point in the code.

| Point | Result |
| --- | --- |
| The edge rows stayed after a list started again, so a new list could load pages that nobody asked for. | Corrected. A list with no row forgets its edge rows. |
| The callbacks of the rows used a newer view than the rows in the list. | Corrected. |
| A test waited with no limit when the crate sent no request. | Corrected. The wait stops after approximately 3 seconds and fails the test. |

The corrections had no second independent review.

## Open Points

- The flash after a letter jump, and the additional requests.
- The checks of a person on an iPhone, the app with the live node, and the VoiceOver focus on the rail.
