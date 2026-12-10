# Library Task 002: Add A Release Only From A Complete Page

Status: implemented. The mechanical checks passed. A person must examine the visual criterion. The operator choice is open.

## Source

- Sender: the orchestrator session, 2026-12-10.
- Model: musicindex-lib `434cd84` (`docs/tasks/api-task-017.md` and `docs/tasks/api-task-018.md` in that repository).

## Owning Records

- musicindex ADR 0125: the crate owns the list rules.
- musicindex ADR 0117 R-CORE-1 and R-CORE-7: the client logic is in musicindex-lib, and a script builds the binding.
- Rainbrook ADR 0044 items 15 and 45: the state icon and the actions of **More**.

## Goal

The crate tells if the Library can add the release of a page. The app does not calculate this rule again.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Release add rule | reuse | ~/build/musicindex-lib/api/src/library/add.rs | `can_add_release` owns the rule. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | `lib_revision` changes to `434cd84`. |
| Library release from a page | extend | Rainbrook/Core/LibraryPlatform.swift | It gives the full page view to the crate. |
| Page screen | extend | Rainbrook/BrowserPages.swift | It uses `canAddRelease` and deletes `isResolved`. |
| Page action names | extend | Rainbrook/Core/LibraryPlatform.swift | `MoreAction` moves here from `MoreSheet.swift`, so that a test can use it. |
| Page test helpers | reuse | Tests/RainbrookCoreTests/BatchTrackReadTests.swift | They control each request of a real `FeedPage`. |

## Operator Choice

- Open: **Add to Playlist…** of a page header is available only for a complete page. Before, it added only the loaded
  tracks and gave no message. A release in the Library keeps the action, because its stored tracks are complete.
  On a public playlist page, a row that ended without a track does not stop the action.

  The orchestrator selected this behavior. The operator did not examine it.
- Open: the retry of a failed page. A person can pull the page down, or go back and open the page again. The page
  shows no text and no button for the retry.
  - On an iPhone, the pull sends the failed request again and keeps the loaded rows. The simulator check proved this.
  - On an iPad, the app runs as an iPhone app, because `UIDeviceFamily` contains only 1. The same code applies.
    No test used an iPad.
  - The project has no Mac target (`SUPPORTS_MACCATALYST = NO`). On a Mac with Apple silicon, macOS can run an iPhone
    app. The Apple documentation does not tell if a pull with a trackpad or a mouse starts the refresh. No test
    used a Mac.
  - The app has no keyboard shortcut for the refresh. Command-R sent no request in the simulator.

  Options: no change, a hint in the failure text, or a **Try Again** button in the failure row. No control was added.
- Orchestrator choice, 2026-12-10: on a public playlist page that is not complete, **More** of the header has no
  **Add to Library** and no **Download**. They use the rule of **Add to Playlist…**. The operator did not examine it.

## Mechanical Criteria

1. C1: a Loading, Paused, Failed or pending page gives no release for an add or a download. A complete page gives one.
2. C2: the crate refuses a page with pending rows also when a caller gives the idle state.
3. C3: a release in the Library keeps its full track list for its actions while its page is not complete.
4. C4: a single track add stays possible when its row is loaded.
5. C5: **Add to Playlist…**, **Add to Library** and **Download** of the header are not available for a Loading, Paused,
   Failed or pending page. They are available for a complete page. The other actions, such as
   **Remove from Library**, do not change. The rule is `FeedPageView.headerAllows`.
6. C6: without `track_batch`, status 503 for one track gives a Failed page. The page gives no release for an add, and
   **Add to Playlist…** of the header is not available. A second open sends the failed request again and loads the
   other tracks.
7. C7: `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual Criterion

1. While the page of a release in the Library loads, **More** of the header shows the Library actions of that release.

## Result

- `LibraryRelease.forActions` gives the page release when the crate accepts the page. If not, it gives the stored
  release.
- **More** of the header uses the tracks of that release for **Download**, **Remove Download** and
  **Add to Playlist…**. Before, these actions were missing while the page of a stored release loaded.
- The page can change while **More** of the header is open. Then **Add to Library**, **Download** and
  **Add to Playlist…** do nothing without a complete page or a stored release. No test proves this, because the check is in the screen.
- With musicindex-lib `434cd84`, a failed single track request stops the page. Before, the page became Idle, and a
  person could add a part of a release. The add of a single track then gives `UnplayableRelease`
  (`testFailedReadsThrow`). The other tests have no failed single track request, or they use status 404. Status 404
  still ends only the row.
- No Swift test reads `library-read-add-cases.json`. The keys `end_state` and `replace_state_with_idle` need no
  change here.

| Criterion | Result | Proof |
| --- | --- | --- |
| C1 to C4 | passed | `testReleaseActionsNeedACompletePage` |
| C5 | passed | `testHeaderSaveActionsNeedACompletePage` |
| C6 | passed | `testFailedSingleTrackRequestStopsThePage` |
| C7 | passed | `scripts/check.sh`: 858 tests, 0 failures. |

The main session wrote the code. `gpt-6-astra` reviewed it and found one defect: the new test could wait with no end
after a failed read. The main session corrected it. The review did not include C5 and C6.

Visual check of the main session: iPhone 17 Pro with iOS 27.2 in the simulator, light and dark, mock answers, build of
`aa6c6aa`. The agent check passed:

- While the page of a stored release loaded, **More** showed **Add to Playlist…**, **Download** and
  **Remove from Library**.
- After a failed group, **Add to Library** of the header was disabled. **More** had no **Add to Library** and no
  **Download**. **Add to Library** of a loaded track worked.
- After a pull to refresh completed the page, the release add worked.

This check did not include the change for C5.

Second visual check of the main session: the same simulator, light and dark, build of `7366b63`. The mock answers had no
`track_batch`, and one single track request had status 503. The mock rules of x86sim replaced a local test server. The
agent check passed:

- A release page and a public playlist page showed "musicindex is not available". The pending rows of the release page
  had no loading sign.
- On the release page, **Add to Library** of the header was disabled. **More** had only **Play Next** and
  **Add to Queue**.
- On the playlist page, **More** had no **Add to Playlist…**.
- The pull to refresh sent the failed request again and did not read a loaded track again. A second failure, at a
  different track, stopped the page again. The next pull completed the page.
- On the complete pages, the actions that were missing before were available.

Third visual check of the main session: the same simulator and the same mock answers, build of `8aff1c2`. It examined
**More** of the header on a public playlist page. The agent check passed:

- On the Failed page, **More** had no **Add to Playlist…**, no **Add to Library** and no **Download**. In light, no
  track was in the Library, and **More** had only **Play Next** and **Add to Queue**. In dark, track 1 was in the
  Library, and **More** also had **Remove from Library**.
- **More** of track 1 on the Failed page had all its actions, and **Add to Library** of that track worked.
- A pull to refresh completed the page. Then **More** had the three actions again, in light and dark.
