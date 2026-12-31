# Lib Pin Task 006: The Artists Of An Old Library File

This is Block D of the app steps for musicindex-lib `2874c51`. The app already uses that revision.

In an old Library file, a release has no artist inputs. The crate before `2874c51` then gave an empty **Artists** list. Now
the list has a row for each such release. The app code is already correct, so this task adds only a host test.
The owners are Rainbrook ADR 0044 items 5 and 9 and musicindex ADR 0057 R-ARTIST-2.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Old Library file | reuse | Tests/RainbrookCoreTests/LibraryMigrationFixtureTests.swift | It loads old files. |
| Test helpers | reuse | Tests/RainbrookCoreTests/LibraryTestSupport.swift | They make a Library model and its items. |

## Work

1. Add one test to `Tests/RainbrookCoreTests/LibraryPresentationTests.swift`, or to the file that fits better. The test loads
   a Library with one saved release and no artist inputs.
   - Before an answer of the network, the **Artists** list has a row for the artist of the release.
   - `missingFeedGuids` has the feed GUID of the release.
   - After `.setArtistInputs` for that GUID, the list still has a row, and `missingFeedGuids` is empty.
2. The failure messages name Rainbrook ADR 0044 item 5 and say what to correct.
3. If a value is different, stop and report it. Do not change the test to agree with a wrong value.

## Acceptance criteria (mechanical)

1. `swift test --filter NAME_OF_THE_TEST_CLASS` passes.

## Constraints

- Change only files in `Tests/RainbrookCoreTests/`. Do not commit.
- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not delete files with a wildcard. Put temporary files of more than 100 MB in `.build/`.
