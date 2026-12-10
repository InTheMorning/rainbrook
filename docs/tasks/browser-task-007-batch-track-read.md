# Browser Task 007: Page Tracks In Groups With A POST Request

Status: implemented. The mechanical checks passed. The main session examined V2 with mock answers. A person
must examine V1 and V2 after the stophammer deploy.

## Source

- Sender: the orchestrator session, 2026-12-10.
- Brief: `~/build/musicindex-research/research_notes/performance/batch-track-read-app-brief.md`
  (musicindex-research `f47acd3`). Read the common sections and the section "Rainbrook".
- Model: musicindex-lib `13ae5d4` (api task 016).

## Owning Records

- musicindex ADR 0125: the crate owns the list rules, and the app sends the requests.
- musicindex ADR 0121 R-IO-1: the app does the I/O.
- stophammer ADR 0127: the route `POST /v1/track-batch` and the capability `track_batch`.
- Rainbrook ADR 0037 §The data source: the 429 stop and the line for a failed read. This task does not change them.

## Goal

A release page and a public playlist page read their tracks in groups of 100. The crate makes the groups. The app
sends the POST request and gives the node options to the page model. Without the capability `track_batch`, the app
sends the same page requests as before.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Feed page model | reuse | ~/build/musicindex-lib/api/src/feed_page.rs | It owns the groups, the retry and the 429 pause. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` changes to `13ae5d4`. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It runs the effects of all lists. |
| HTTP protocol and client | extend | Rainbrook/Core/MusicIndexAPI.swift | It has only GET now, and it reads the node options again for each caller. |
| HTTP implementation | extend | Rainbrook/FollowsModel.swift | `BrowserHTTP` implements the protocol with `URLSession`. |
| Library page read | extend | Rainbrook/Core/LibraryRequests.swift | It reads a full release for an add. |
| Page screen | extend | Rainbrook/BrowserPages.swift | It opens the page runner, refreshes the page and shows the rows. |

## Steps

1. Set `lib_revision` to `13ae5d4` in `scripts/build-musicindex-ffi.sh`. Start the script.
2. Add `func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data)` to
   `MusicIndexHTTP`, with no default implementation. `BrowserHTTP` sends the text as the body with
   `Content-Type: application/json`. Make the `URLRequest` in a Core function. Then a Core test can examine the
   method, the header and the body. Do not change the relay `post` function or its content type.
3. `ListRunner.run` calls `post` when `body` has a text, and `get` when it is null. The status, `Retry-After`, cancel
   and failure code stays one path for the two calls. The effect from `LibraryEffect` gets `body: nil`.
4. `MusicIndexClient.readNodeOptions` keeps the options of an answer with status 200 and gives them to each
   subsequent caller with no request. Callers at the same time share one open request. An answer with a different
   status, a transport error or the 429 stop is not kept, so the next call reads again. The 429 stop rule stays.
   The cancel of one caller must not stop the read for the other callers.
5. Add one Core function that opens a `FeedPage` runner for a full page: it sends `.open` first, then reads the node
   options and sends `.nodeOptions`. `BrowserPages.load()` uses it and shows the views during the read of the
   options. `resolved()` uses the same rule for a full release. Stop this work when the page closes.
   A read with a track GUID reads no node options.
6. Add a Core function that gives the events of a pull to refresh. In the state "failed", it gives only `.open`. In
   each other state, it gives `.closed` and `.open` as now. `BrowserPages` uses it. Correct the comment there.
7. A pending row shows no loading sign when the page state is "failed". Put the rule in a Core function that takes
   the row and the state. The row stays disabled, and the row data does not change. `hasGrayTrack`
   keeps the pending value of the crate. Library Task 002 owns the rule for a release add.
8. Change the test doubles for the new protocol function. Add the tests of the mechanical criteria.

## Operator Choice

- Open: a failed group stops a release add, and the app shows "musicindex is not available". Before, the add
  continued without the failed track, and the Library then had an incomplete release with no message. The
  orchestrator selected this behavior. The operator did not examine it.

## Mechanical Criteria

Each test is in `Tests/RainbrookCoreTests/`. Use the real `FeedPage` of the binding with a fake `MusicIndexHTTP`.

1. A1: an effect with a body gives one POST with that body, and the Core request has the method `POST` and
   `Content-Type: application/json`. An effect with no body gives a GET.
2. A2: a POST answer 429 with `Retry-After` gives the wake effect with the correct time. After the wake, the same
   body goes out again.
3. A3: with `track_batch`, a page with 2 tracks sends one POST to `/v1/track-batch` with the 2 pairs. Without it, the
   page sends one GET for each track and no POST.
4. A4: the feed request goes out while the node options request is still open.
5. A5: a failed group keeps the rows of the first group. The events of the pull to refresh send the same group again
   and no feed request. No row shows a loading sign in the state "failed". Use a page with more than 100 tracks.
6. A6: two pages cause one successful read of the node options, also when they open at the same time. After a failed
   read, the next page reads them again.
7. A7: a failed group makes `libraryItems(for: .releaseFeed)` throw, so the add gives no Library event.
8. A8: `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual Criteria

A person examines these after the stophammer deploy. The main session examines criterion 2 first with mock answers.

1. V1: a long playlist shows its titles in groups, and the list does not move under the finger.
2. V2: after a failed group, the loaded rows stay, one failure text is visible and no row shows a loading sign.

## Rules For The Delegate

- Read `/home/citizen/.agents/skills/asd-ste100/SKILL.md`. Write the code comments and §Result in STE.
- Do not commit and do not push. Keep the change in the working tree. The main session reads the diff, runs the gate
  and commits.
- Change no file outside this repository. If the lib API cannot do a step, stop and write the problem in §Result.
- Do not make an architecture decision. If a step needs one, stop and write the question in §Result.
- Tests must have no fixed sleep and no dependence on the sequence of two requests that run at the same time.

## Result

- The binding uses musicindex-lib `13ae5d4`.
- The runner sends a POST for an effect with a body, and a GET for an effect with no body.
- The client keeps the node options of an answer with status 200. Callers at the same time share one request.
- A page opens before an options read ends. When the app knows the options, the page gets them before the open.
- A close during the open of a page wins. The page then sends no request. No test proves this, because a test cannot
  control the sequence of the two calls.
- A pull to refresh in the state "failed" sends only the failed request again.
- **More** of a release page with pending rows has no **Add to Library** and no **Download**. Before, the two actions
  saved the loaded tracks as single tracks. The review found this.
- `LibraryModel.loadArtists` also reads a full release. After a failed group, the artist data of that release stays
  missing until the next load.

Checks of the main session:

| Criterion | Result | Proof |
| --- | --- | --- |
| A1 | passed | `testJSONRequestAndBatchCapability` |
| A2 | passed | `testPOST429WaitsAndRepeatsBody` |
| A3 | passed | `testJSONRequestAndBatchCapability` |
| A4 | passed | `testPagesOpenWhileOptionsArePendingAndShareSuccessfulRead` |
| A5 | passed | `testFailedGroupKeepsRowsAndRefreshRetriesOnlyGroup` |
| A6 | passed | `testPagesOpenWhileOptionsArePendingAndShareSuccessfulRead`, `testPageAfterFailedOptionsReadsThemAgain` |
| A7 | passed | `testFailedBatchStopsLibraryAdd`: the read throws, and `addToLibrary` then makes no Library event. |
| A8 | passed | `scripts/check.sh`: 855 tests, 0 failures. |

`gpt-6.1-sol` wrote the code. `gpt-6-astra` reviewed it and found two defects. The main session corrected the two.

Visual check of the main session: iPhone 17 Pro with iOS 27.2 in the simulator, light and dark, mock answers, build of
`aa6c6aa`. The first group had the status 200, and the second group had the status 503.

| Criterion | Result |
| --- | --- |
| V1 | open: it needs the real node. |
| V2, release page | agent check passed. The 100 loaded rows stayed, and one line "musicindex is not available" was visible. No gray row had a loading sign. |
| V2, playlist page | agent check passed, with the same result. |

The check of V2 found an older defect. After a long scroll and back, the glow of the page header covered the failure
line. Commit `be35077` corrects it. The line stayed readable in the last check.

Observation: on a release page that is not complete, **Add to Playlist…** of the header adds only the loaded tracks.
No criterion covers this.
