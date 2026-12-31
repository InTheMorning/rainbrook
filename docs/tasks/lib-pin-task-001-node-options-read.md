# Lib Pin Task 001: Read The Node Options With The Crate Model

Status: complete. The visual criterion is open for the operator.

## Source

- Sender: the orchestrator session, 2026-12-31. The musicindex-lib revision is `ced05c6`.
- Rainbrook choice, 2026-12-31, open for the operator: the details in §Design items 6, 8 and 9.

## Owning Records

- musicindex ADR 0125 R-API-4: a read that gets no answer. R-VIEW-3 item 3: no request while the app is paused.
- musicindex ADR 0117 R-CORE-6: the change that moves a subject deletes the Swift copy.
- ADR 0050 item 17: the node can get or lose the list of the newest tracks. ADR 0058 item 129: the error row.

## Goal

The app uses the crate model `NodeOptionsRead`. A failed read of the options does not look like a node with no capability.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Effect runner | reuse | Rainbrook/Core/SearchListRunner.swift | `ListRunner` runs each `ListEffect`. |
| Pause events | extend | Rainbrook/Core/SceneActivity.swift | It gets a subscription and two more lists. |
| Value stream | reuse | Rainbrook/Core/ValueUpdates.swift | It gives each change to many subscribers. |
| Index client | extend | Rainbrook/Core/MusicIndexAPI.swift | It keeps one options runner for each node. |
| Error row | reuse | Rainbrook/SearchBrowseView.swift | `LoadFailureRow` shows the text and **Try Again**. |
| Client tests | extend | Tests/RainbrookCoreTests/BatchTrackReadTests.swift | `BatchHTTP` controls each answer. |

## Design

1. Set `lib_revision` in `scripts/build-musicindex-ffi.sh` to the full hash of `ced05c6`. Correct each `case .failed(let text)` of
   `ListState` and `StationState`. The shown texts do not change.
2. `NodeOptionsRead` conforms to `CrateList` and `PausableList`. `MusicIndexClient` owns one `ListRunner<NodeOptionsRead>`
   for each node. `setBase` stops the old runner, and a late answer of the old node changes nothing.
3. The client gives these functions. They replace `readNodeOptions`, `refreshNodeOptions`, `cachedNodeOptions`,
   `nodeOptionsTask`, `isReadingNodeOptions` and `fetchNodeOptions`. Delete those.
   - The known options, or nil.
   - A stream of `NodeOptionsView` for many subscribers. It starts with the current view.
   - A function that sends `Open` and waits until the state is `Known` or `Failed`. It returns the view. A canceled caller
     stops its wait, but not the shared read. A base change ends the wait.
   - A function that sends `Refresh`. It does not wait.
4. The 429 pause `stoppedUntil` stays only for `trackValue` and `playFeed`. The options do not use it.
5. When the state is `Known`, the saved filter gets the filter fields. When it is `Failed` with no known options, the filter
   gets the default fields, as before. This is also necessary after a base change.
6. A list that can open with default options opens with them after `Failed`, as before. When the options become `Known`
   later, `SearchView` sets `browse.recentTracks` from the stream. `Failed` never sets it to false.
7. The artist name page (`BrowserPages.swift`, `load()`) follows the stream:
   - `Known` with `artistNewest`: open the list.
   - `Known` without it: show the text of today, with no **Try Again**.
   - `Failed`: show the text of the state with **Try Again**, which sends `Open`. The page then shows the loading sign.
   - `Failed` and then `Known`, for example after "app resumed": the page opens its list with no tap.
   The crate text of `Failed` is also "musicindex is not available". Thus **Try Again** is the visible difference.
   A failed read of the list itself keeps its **Try Again**.
8. `SceneActivity` gives its changes to subscribers. These runners follow it, because no view sends them the events: the
   options runner, the short reads (`resolved`, `singlesCount`, `artistReleaseGuids`) and the songs of an episode. Do not
   change the runners that already get the events from a view. `ListRunner` ends the subscription at `stop`, at `closed`
   and in `deinit`, with no reference cycle.
9. The songs of an episode get only "app resumed" and not "app paused". The app operates in the background during playback, and an
   automatic boost needs the song reads. For the same reason, `EpisodePlaySongs.start` does not wait for the options while
   the scene is not active. It opens the songs with the known options or the defaults.
10. `SearchFieldPanel` opens the host names only when the known options permit it. After `Failed`, it sends `Open` at the
    next request.
11. `ListRunner` gives `networkFailed` only when `http` throws, and not for a canceled task. Find each repeat that the app
    itself makes of a read of a crate model, and remove it. Report each location that you examined.
12. Confirm that each GET and POST of `MusicIndexHTTP` uses the 15 s of `musicIndexGETRequest`. Report the locations.

Do not change `NodeSettingsModel.swift`, `LibraryView.swift` or an ADR. Do not add a text.

## Mechanical Criteria

Host tests in `Tests/RainbrookCoreTests/`. A failure message names musicindex ADR 0125 R-API-4.

1. C1: after a transport error, the options request goes out one more time. A second error gives `Failed` with `Transport`.
2. C2: after a status 500, there is no second request, and the state is `Failed` with `Answer`.
3. C3: a failed refresh keeps the known options.
4. C4: two callers share one read, and a canceled caller does not stop it.
5. C5: a late answer of the old node changes nothing after `setBase`, and the filter fields of the old node are gone. The
   views of the old node end, and new views follow the new node.
6. C6: a read that failed from a transport error goes out again at "app resumed", and the stream gives `Known`.
7. C7: while the scene is not active, no second read goes out. It goes out after the scene is active.
8. C8: the start of an episode with an inactive scene does not wait for the options.
9. C9: a canceled read sends no `networkFailed`.
10. C10: `grep` finds none of the deleted names, and `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

Update or delete each existing test that asserts the deleted Swift rule. Do not make a test weaker for a different reason.

## Visual Criteria

1. On an artist name page, a failed read of the options shows the error with **Try Again**. After a good answer,
   **Try Again** opens the list.
