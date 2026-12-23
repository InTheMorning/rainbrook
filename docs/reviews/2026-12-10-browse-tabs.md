# Browse Tabs Checks, 2026-12-10

This report is for [ADR 0050](../adr/0050-the-browse-tabs-of-search.md) and the tasks
browse task 001 (`docs/tasks/browse-task-001-core-and-artist-name-page.md` in commit `4873cdc`) and
browse task 002 (`docs/tasks/browse-task-002-browse-tabs-of-search.md` in commit `4873cdc`). It makes no rule. It is advisory.

A result in this report is an agent result. It is not the check of a person, and each visual criterion stays open
for a person.

## Mechanical Criteria

`SearchBrowseTests` and `SearchListRunnerTests` check the tabs, the sort menu, the rail letters, the target of an
artist name and the page of that name. `scripts/check.sh` gives the result of the full gate.

## Corrections Of The Main Session

Before the simulator checks:

- After a jump near the end of the list, the row cannot go to the top. The rail kept no letter then, and VoiceOver
  could not go past it. The rail now takes the letter that the list shows after the jump.
- A progress row above the list moved the rows at each load of earlier rows. The row now stays while the list has
  earlier rows.

From the simulator checks:

| Defect | Cause | Correction |
| --- | --- | --- |
| After a jump, the heading was far below the top, and the rail marked the letter before it. | `scrollTo` of a `List` was not exact for an anchor other than the top, the center and the bottom. The row frames were global, but the code read them as frames in the list. | The row goes to the top first. Then the measured position corrects the content offset. |
| At the largest text size, the rail marked no letter for some rows. | The rail shows fewer letters there, and the letter of the row was not one of them. | The rail marks the shown letter before it. |
| The accessibility tree contained the rows of the hidden list. | `accessibilityHidden` on the `List` did not hide its rows. | Each row, heading and text has the modifier. |
| The space above the first row of **Releases**, and of **Artists** with the sort **Newest**, was 35 points. The mockup has 12 points. | The default top margin of the grouped `List`. | The two lists have a top margin of 12 points. |
| The column of the rail was white beside the gray list in Light. | The column had no background. | It has the background of the grouped list. |
| After a failed jump, a progress indicator showed above the error text. | The row for earlier rows did not examine if the list has rows. | The row shows only when the list has rows. |

## Visual Checks On The Simulator

The checks are from 2026-12-11, on phone `p3` (iPhone 17 Pro, iOS 27.2).

The rules of the network mock on `p3` give recorded answers for the capabilities, the two lists, some letters and the
page of "abi muir". The checks do not prove a load from the live node. A jump to a letter with no rule, for example
"Y", shows "musicindex is not available".

| Check of ADR 0050 | Agent result |
| --- | --- |
| **Releases** and **Artists** in Light and in Dark, compared with the mockup | Passed: [Releases, Light](2026-12-10-browse-tabs/releases-light.png), [Releases, Dark](2026-12-10-browse-tabs/releases-dark.png), [Artists, Light](2026-12-10-browse-tabs/artists-light.png), [Artists, Dark](2026-12-10-browse-tabs/artists-dark.png). |
| No live item in a browse tab | None seen in the rows on the screen during the checks. The agent did not examine each row. |
| **Releases** scrolls past 200 rows | Passed. The list showed rows 240 to 247 in the sequence of the recorded pages. |
| A tap and a drag on the rail, and the scroll back after a jump | Passed for a tap on "K" and a drag to "Q" ([jump](2026-12-10-browse-tabs/artists-jump-light.png)). The 14 rows before "K" agree with the recorded page, with no double and no absent row. |
| The sort **Newest** of **Artists** | Passed. It shows no heading and no letter rail. |
| The mini player and the largest text size | Passed. The rail and the rows do not cover each other ([largest text](2026-12-10-browse-tabs/artists-largest-text.png)). |
| VoiceOver steps of the rail | Passed for the name, the value and the steps from "A" to "B" and from "Y" to "Z". The focus of VoiceOver during a step is open, because the tools do not show it. |
| The scroll position after a page opens and closes, and after a search | Passed for the two tabs after a page. Passed for **Artists** after a search, and for the change between the tabs. |
| The page of an artist name with no feed | Passed. The page of "Abi Muir" shows its releases ([page](2026-12-10-browse-tabs/artist-name-page-light.png)). |

Open points:

- During a load of earlier rows, one accessibility snapshot contained rows from a different position. The next
  snapshot was correct. A person must look for a flash on an iPhone.
- One time, the home screen process of `p3` stopped during a drag. The app has no crash report, and the same steps
  passed after that. The cause is not known.
- The first request for the node capabilities after the first start failed with NSURLError -1009, although `p3` has a
  rule for it. The cause is not known.

## The Connection Failure Of The Simulator Tools

On 2026-12-11, the x86sim server closed the connection at the call `net_mock` with the action `list`. `p3` has 105 mock
rules, and their file is 57 MB. The orchestrator session found that the answer is larger than the 16 MB limit of the
connection. Do not use the action `list` on `p3`. Read the `id` and the `url` of each rule from `mocks.json` in the
data folder of the phone.
