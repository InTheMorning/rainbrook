# Library Pin 110a0a3 Task 001: A Library View Only After A Change

musicindex ADR 0117 R-CORE-1 owns the boundary between the crate and the app. musicindex-lib `110a0a3` gives
`LibraryModel.viewRevision()`. The number changes only when the contents of `view(language:)` can change.
The app makes a Library view only when this number or the language is different from that of its last view.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Library model | extend | Rainbrook/LibraryModel.swift | It makes each Library view of the app. |
| Library adapter | extend | Rainbrook/Core/LibraryPlatform.swift | It holds the small Core code around the crate model. |
| Library runner tests | extend | Tests/RainbrookCoreTests/LibraryRunnerTests.swift | They make a crate Library model on the host. |

## Files

- Change: the three files of the table. Change no other file.
- Read: `Rainbrook/Core/SearchListRunner.swift` (`LibraryIO`, `ListRunner.changes`), `docs/tasks/launch-cpu-task-001-library-views.md`.

## Work

1. In `Rainbrook/Core/LibraryPlatform.swift`, add a small public value type, for example `LibraryViewReader`. It keeps the
   revision and the language of the last view. Its mutating function takes a `MusicIndexFFI.LibraryModel` and a language.
   It returns a `LibraryView`, or nil when the revision and the language are the same as before.
2. Read `viewRevision()` **before** `view(language:)`. The runner can change the model on a different thread between the
   two calls. With this sequence, the next call sees a new revision and no change is lost. Write this reason in a short comment.
3. In `Rainbrook/LibraryModel.swift`, use this type at each place that calls `model.view(language:)`: `init`,
   `changeBase`, `observeRunner`, `send` and the error path of `send`. Set `contents` only when the function gives a view.
4. `changeBase` has a new crate model. Its revision can have the same number as that of the old model. Use a new reader there.
5. Delete `onlyPlayTime`, `isPlayTime`, the private extension and the comment about the play time.
6. `contents` has a `didSet` that sends `model.savedItems()`. The saved items come from the same contents, so they change only
   with the revision. Do not add a second path.

## Acceptance criteria (mechanical)

1. A test shows that the first call gives a view, and the second call with no change gives nil.
2. A test shows that `.played` of a track that is not in **New** gives nil.
3. A test shows that an added release gives a view that has the release, and that a different language gives a view.
4. A test shows that a new reader gives a view of a new model.
5. `isPlayTime` and `onlyPlayTime` are in no Swift file.
6. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

The main session counts the views of one cold start with breakpoints. The count before this task is 13 with 1022 tracks.

## Rules for the delegate

- Read `/home/citizen/.agents/skills/asd-ste100/SKILL.md` first. Write comments in Simplified Technical English.
- Do not commit, push or stage. Leave the change in the working tree and report it.
- Put no file larger than 100 MB in `/tmp`. Delete your temporary files at the end.
