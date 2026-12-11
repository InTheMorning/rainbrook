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
| No flash during a load of earlier rows | Passed after the correction. See the next section. |
| The end of **Artists** | Passed. The list stops at "Zz Tower" ([screen](2026-12-11-shared-browse-logic/list-end.png)). |
| The end of **Tracks**, past a page with only repeated rows | Passed. The list stops at track 60, after three requests ([screen](2026-12-11-shared-browse-logic/tracks-end.png)). |
| **Newest** | Passed. The list has no heading and no rail ([screen](2026-12-11-shared-browse-logic/newest.png)). |
| **Releases** | Passed. The list scrolls and shows its rows ([screen](2026-12-11-shared-browse-logic/releases.png)). |
| A jump that fails | The rail stays, and the list shows "musicindex is not available". |

## The Flash After A Letter Jump

The build of `98882c8` showed the first rows of the new page for a moment after the jump to "K"
([flash](2026-12-11-shared-browse-logic/flash-after-jump-to-k.png),
[end](2026-12-11-shared-browse-logic/jump-to-k-settled.png)). It also made three requests for earlier rows. A subsequent
change corrects the causes:

| Cause | Correction |
| --- | --- |
| The List keeps its content offset when rows come in above, and the correction came after the first frame. | The offset moves in the layout pass that adds the rows. |
| The first layout uses estimated heights. The rows could be 22 points from their position for approximately 0.1 seconds. | The first frame of the kept row corrects the difference. |
| The first rows of the new page appeared while the list settled, and each one started a load. | A row that appears while the list settles starts no load (`SearchBrowseTests`). |
| A call for earlier rows with the view before the load arrived after the load. It started the next page. | The runner ignores a call from an old view (`SearchListRunnerTests`). |
| After the finger went up, the rail marked the letter of the list before the jump. | The rail marks the selected letter until the list arrives (`SearchBrowseTests`). |

The last cause was also in the code of `98882c8`.

Agent results with the corrected build on `p3`:

| Check | Result |
| --- | --- |
| Screenshot series of three jumps to "K" from a new list | Only the loading row and rows of "K" show, and the rail keeps "K" ([series](2026-12-11-shared-browse-logic/jump-to-k-corrected.png)). |
| Screenshot series of a scroll up with no jump | The rows stay in sequence during the load ([series](2026-12-11-shared-browse-logic/scroll-up-corrected.png)). |
| Requests for each jump | One for the rows from the letter and one for earlier rows, in each of 13 jumps to "K". The jumps to "X" and "Z" have the same result. |
| Requests for each scroll to the start of the rows | One, in each of six scrolls with different speeds. |
| The jump to "X" | It goes to "Y", and the rail marks "Y". |
| A VoiceOver step on the rail | An increase goes from "K" to "L", and a decrease goes back to "K". |
| The end of **Artists**, **Newest**, and **A to Z** again | Passed. |

## Independent Review

A ChatGPT run (`gpt-6-astra`) examined the diff. The main session examined each point in the code.

| Point | Result |
| --- | --- |
| The edge rows stayed after a list started again, so a new list could load pages that nobody asked for. | Corrected. A list with no row forgets its edge rows. |
| The callbacks of the rows used a newer view than the rows in the list. | Corrected. |
| A test waited with no limit when the crate sent no request. | Corrected. The wait stops after approximately 3 seconds and fails the test. |

These corrections had no second independent review.

A second run (`gpt-6-astra`) examined the correction of the flash:

| Point | Result |
| --- | --- |
| The list could correct the same frame difference two times. | Corrected. The app keeps the corrected frame. |
| A jump that stopped before its request left the wrong letter on the rail. | Corrected. The rail forgets the letter (`SearchBrowseTests`). No simulator check did this sequence. |

After these two corrections, five jumps to "K" and two scrolls up gave the same results on `p3`. The other checks ran
before these two corrections.

## Open Points

- After a jump, the first rows of the letter can show below the loading row for a moment. Then they move to the top.
- A call for later rows with an old view has the same weakness as the call for earlier rows. No check showed an
  additional request at the end of a list.
- The checks of a person on an iPhone, the app with the live node, and the VoiceOver focus on the rail.
