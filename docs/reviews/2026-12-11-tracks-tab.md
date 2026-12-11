# Tracks Tab Checks, 2026-12-11

This report is for [ADR 0050](../adr/0050-the-browse-tabs-of-search.md) items 16 and 17 and
[browse task 003](../tasks/browse-task-003-tracks-tab.md). It makes no rule. It is advisory.

A result in this report is an agent result. It is not the check of a person, and each visual criterion stays open
for a person.

## Mechanical Criteria

`SearchBrowseTests` checks the tabs with and without the capability. `SearchListRunnerTests` checks two pages of the
list with the saved filter. `BatchTrackReadTests` checks the new read of the node options. `scripts/check.sh` gives
the result of the full gate.

## The Source Of The Answers

Phone `p3` (iPhone 17 Pro, iOS 27.2) cannot reach the live node. Each request with no rule in the network mock fails
with NSURLError -1009. The main session recorded the answers of the live node on 2026-12-11 and gave them to `p3`.
The recording has the capabilities, four pages of the newest tracks (800 tracks), one release and its tracks. `p3`
had rules for the first three pages. A check of the app with the live node on a device is open.

## Visual Checks On The Simulator

| Check | Agent result |
| --- | --- |
| The tab does not show without the capability | Passed. Search has two tabs ([screen](2026-12-11-tracks-tab/two-tabs.png)). |
| The capability appears while the app runs | Passed. The tab shows after the app comes back to the foreground. |
| The capability goes away while **Tracks** shows | Passed. **Releases** shows, and Search has two tabs. |
| **Tracks** agrees with the mockup in Light and in Dark | Passed: [Light](2026-12-11-tracks-tab/tracks-light.png), [Dark](2026-12-11-tracks-tab/tracks-dark.png). Some covers show the placeholder, because `p3` has no internet. |
| The list loads past its first page | Passed. The list shows rows on the two sides of row 200 ([screen](2026-12-11-tracks-tab/past-first-page.png)). |
| The scroll position stays | Passed after a page opens and closes, after a change of the tab, and after a search. |
| A tap on a row | Passed. "Veronika" opens the page of its release "Latency". |
| The plus sign and **Undo** | Passed. The plus sign adds "Veronika" ([screen](2026-12-11-tracks-tab/added-with-undo.png)), and **Undo** removes it. |
| The labels of the three tabs at the largest text size | Passed after a correction: [before](2026-12-11-tracks-tab/largest-text-before.png), [after](2026-12-11-tracks-tab/largest-text.png). |
| A long press on a tab at the largest text size | Passed. The label shows in large text ([screen](2026-12-11-tracks-tab/large-content-viewer.png)). |

## Correction Of The Segmented Control

At the largest text size, the label "Releases" was cut to "Relea…". The segments have equal widths, so a segment
cannot become wider. The text of the control now stops at the size `accessibility1`, and a long press shows the label
in large text. The Library and the search results use the same control. The labels of the Library are also readable
([screen](2026-12-11-tracks-tab/library-largest-text.png)).

## Independent Review

A ChatGPT run (`gpt-6-astra`) examined the diff. The main session examined each point in the code.

| Point | Result |
| --- | --- |
| An answer with status 200 and a body that is not JSON removed the known options. | Corrected. The app keeps the known options. |
| New filter fields of the node started each list again, also with no saved filter. The list lost its scroll position. | Corrected. The lists get an event only when the filter changes. |
| The test of the two pages did not examine the cursor. | Corrected. |
| The first read of the options can write its result after a newer read. | Not corrected. This needs a delay of the main actor that is longer than a network request. The next return to the foreground corrects the tabs. |

The main session made these corrections after the simulator checks above. The next section has the checks of the
corrected build.

## Checks Of The Corrected Build

The checks are from 2026-12-11, with the build of commit `442ee73` on `p3` and the recorded answers.

| Check | Agent result |
| --- | --- |
| The three tabs show, and each list loads | Passed. |
| The app goes to the background and opens again, with no saved filter | Passed. The three lists kept their rows and their positions. |
| The same, and the node gives different filter fields | Passed. The three lists kept their positions, and the app sent no request for a list. |
| The read of the capabilities gives status 200 and a body that is not JSON | Passed. **Tracks** stayed, with its position ([screen](2026-12-11-tracks-tab/unreadable-capabilities.png)). |
| A tap on the search field after a page closes, 13 tries | The field got the focus in 12 tries. See the open points. |

## Open Points

- At the largest text size, the title and the second line of a track row are cut, for example "Bo…" and "Tra…". The
  duration uses two lines. The shared label `LibraryItemLabel` causes this, and ADR 0044 item 51 gives one line to
  each text. A change needs a decision of the operator. This task does not change the rows.
- After a fast scroll, the app also loads the page after the next page. The probable cause is that a row uses the old
  list of rows when it appears. The effect is one early request.
- A tap on the search field can give no focus while a page closes. In eight tries after the page closed, the field got
  the focus each time. In five tries while the page closed, it got no focus one time. That tap came less than 0.1 seconds after the tap on the back button. The probable cause is that the closing page still
  covered the field. An earlier check had one such tap, and its cause is not proved.
