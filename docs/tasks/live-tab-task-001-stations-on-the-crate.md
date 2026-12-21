# Live tab task 001: The stations come from the crate station list

- Decision: [ADR 0051](../archive/adr/0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md) items 10 to 21. It
  applies musicindex ADR 0140 (`~/build/musicindex/docs/adr/0140-the-live-tab-has-three-segments-and-stations-from-a-feed.md`).
- Crate: musicindex-lib `0889329`, the pin of `scripts/build-musicindex-ffi.sh`. The binding is built. Read lib files
  only with `git -C ~/build/musicindex-lib show 0889329:PATH`, because the lib working tree has changes of a
  different session. The design is in `docs/tasks/api-task-027.md`, §The station list.
- Task 002 gives the segments, **Add** and **Added**. This task does not change the segments.
- Orchestrator choice, 2026-12-11, after the first run stopped at step 9: the crate refuses a stream URL with an IPv6
  zone identifier (`https://[fe80::1%25en0]/`) in `AddTyped` and `UpdateTyped`. Swift accepted it. The crate result is
  the shared rule, and musicindex-lib does not change.
- A stored station with such a URL reads with no loss. The first run did steps 1 and 2, and the second run did
  steps 3 to 8.

## Goal

The app keeps its stations in the crate station list (`StationList` of the binding). The list has the two kinds:
the stations from a feed and the typed stations. Swift keeps only the storage in UserDefaults, the player and the
words. The Swift station rules go out: `Station.swift`, `StreamAddress.swift` and the rules of `StationStore.swift`
and `StationList.swift`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Station list | reuse | /home/citizen/build/musicindex-lib/api/src/station.rs | The crate owns the station rules (musicindex ADR 0140 R-STATION-4). |
| Station storage | extend | Rainbrook/Core/StationStore.swift | It keeps the UserDefaults keys. It reads and writes the text of the crate list. |
| List request runner | extend | Rainbrook/Core/SearchListRunner.swift | `ListRunner` sends the `Send` effects of a crate list. The station list gives its effects in `StationResult.effects`. |
| Live value of a live item | reuse | Rainbrook/TrackInfoModel.swift | `LiveItemEvent.plan(values:)` gives the event of a live item. A station from a feed uses it. |
| Station rows | extend | Rainbrook/StationsSection.swift | The section shows the rows of `StationListView`. |
| Undo pill | reuse | Rainbrook/UndoCenter.swift | The pill of a deleted station stays. |

## Files to read

- ADR 0051, and musicindex ADR 0140 §R-STATION-1 to §R-STATION-4.
- `docs/tasks/api-task-027.md` at `0889329`, §The station list.
- The binding names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`: `StationList` (with
  `StationList.read(baseUrl:json:selected:)`, `toJson()`, `update(event:)` and `view()`), `StationEvent`,
  `StationResult`, `StationPlay`, `StationRow`, `StationKind`, `StationState`, `StationListView`,
  `StationDeletion`, `StationError`, `StationReadError` and `stationErrorText(error:appName:)`.
- `Rainbrook/Core/Station.swift`, `StationStore.swift`, `StationList.swift`, `StreamAddress.swift`.
- `Rainbrook/StationsSection.swift`, `StationEditorView.swift`, `LiveView.swift`, `PlayerView.swift`,
  `RootView.swift`, `UndoCenter.swift`, `BoostModel.swift` (lines near 238 and 529).
- `Rainbrook/RadioPlayer.swift` (`playStationFromControls` near line 715, the stream selection near lines 731 to 800).
- `Rainbrook/TrackInfoModel.swift` (the event near lines 131 and 249 to 270, `resolveLiveValue`).
- `Rainbrook/Core/SearchListRunner.swift` (`CrateList`, `ListRunner`).
- `Tests/RainbrookCoreTests/StationTests.swift`, `StationStoreTests.swift`, `StationListTests.swift`,
  `StreamAddressTests.swift`.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- The files above in `Rainbrook/` and `Tests/` that the work needs, and each other file that the compiler names.
- New: `Tests/RainbrookCoreTests/Vectors/stations/iphone-stations.json` (step 1) and one test file for the move.
- This file: write only the result section.

## Do not touch

- `Vendor/`, `scripts/`, `Package.swift` (only when a new test resource needs it), musicindex-lib, `AGENTS.md` and
  each document except this file.
- The segments of the Live tab, `LiveTabList` and `FollowsModel` (task 002).
- The relay display session in `TrackInfoModel` (`session`, `waits`, `updateLines`).

## What to build

1. **The stored value of an iPhone, before each other step.** Write a small test or script. It makes three stations
   with the current `StationStore`. It writes the bytes of `rainbrook.stations` and the selected id to
   `Tests/RainbrookCoreTests/Vectors/stations/iphone-stations.json`. Use these stations:
   - A station with a name, a stream with a `/` in its path, an alternate stream and a live value address.
   - A station with an empty name (the host shows), one stream, no alternate and no address.
   - A station with a name of 40 characters with an emoji, and an `https` stream with a port.

   The file holds the exact bytes of the `JSONEncoder` value, with the escaped `/`. Select the second station. Then
   delete the generator, because step 6 deletes `StationStore` in its current form.
2. **The move test (ADR 0051 mechanical criterion 1).** A Core test reads the vector with
   `StationList.read(baseUrl:json:selected:)` and asserts each row: the same order, id, name, `streams` (stream,
   then alternate), `trackInfo`, kind `.typed`, and the same selected id. The test fails when a station is lost.
3. **The storage.** `StationStore` keeps the keys `rainbrook.stations` and `rainbrook.selectedStationID`. It reads
   the stored text into the crate list with `StationList.read`. A value that the crate refuses gives an empty list,
   as now, and the app records the error with `PlaybackDiagnostics.record`. After each result with `changed` true,
   it writes `toJson()` and `view().selected`. The UserDefaults value stays `Data` of the UTF-8 text, so an older
   app version can read a list of typed stations.
4. **One model for the app.** Give the app one `@MainActor` observable model of the crate station list, for example
   `StationsModel`. It holds the `StationList`, publishes `StationListView` and sends the `Send` effects through
   the HTTP client of the app. It gives each `Response`, `NetworkFailed` and `Clock` back to the list. Extend
   `ListRunner` or add a thin adapter for `StationResult`, but do not copy the runner. The model gives a `StationPlay`
   to its caller.
5. **The rows (ADR 0051 items 11 to 16).** `StationsSection` shows the rows of `StationListView`:
   - A typed station: the name and the host of its first stream.
   - A station from a feed: the image, the name, the live dot when `showsLiveDot`, **Off air** for `.offAir`, and the
     text of `.failed`.
   - The mark of the selected station.
   - A tap on a row with `canPlay` sends `Select` and `Play`. A row with `.offAir` is not active.
   - The more button of a typed station opens the editor. The more button of a station from a feed shows only
     **Delete Station**.
   - **Add Station** opens an empty editor. The editor sends `AddTyped` or `UpdateTyped`. It shows the text of
     `stationErrorText(error:appName: "Rainbrook")` for a `StationError`.
   - A delete sends `Delete` and gives the `StationDeletion` to the undo pill. **Undo** sends `Restore`.
   - When the station list shows, the model sends `Open`.
6. **Playback (ADR 0051 items 17 to 19).** The player gets the `StationPlay` of the crate in place of the Swift
   `Station`. `streams[0]` is the primary stream and `streams[1]` is the alternate stream. For a typed station,
   `trackInfo` gives the relay event with the crate parser that the binding gives (search the binding for
   `parseRelayEvent`). For a station from a feed, `TrackInfoModel` gets the event from `liveValues` with
   `LiveItemEvent.plan(values:)`, as for a live item.

   `playStationFromControls`, the App Intents and the play URL
   play the selected station. A station from a feed sends `Play`. It plays when the result gives `play`.
7. **Delete the Swift rules.** Delete `Rainbrook/Core/Station.swift`, `StreamAddress.swift`, `StationList.swift`
   and the rules of `StationStore.swift`. Delete `StationTests.swift`, `StationStoreTests.swift`,
   `StationListTests.swift` and `StreamAddressTests.swift`, because the crate cases of api task 027 port each of their
   tests. The result names the crate case of each deleted test, or says "no case".
8. **Other uses.** `PlayerView`, `RootView`, `BoostModel` and `UndoCenter` use the crate row or the model in place of
   the Swift `Station`. Then `RainbrookCore.Station` goes out.
9. If a rule cannot move as this file says, or a choice changes the behavior, stop and report it. Write no Swift copy
   of a crate rule (musicindex ADR 0117 R-CORE-1).

## Rules for the implementer

- Do not commit. Leave the change in the working tree. The main session reads the diff, runs the gate and commits.

## Acceptance criteria

Mechanical:

1. `swift test` passes on Linux, with the move test of step 2.
2. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes, with the iPhone build in Swift 6 language mode.
3. `git grep -nE "struct StreamAddress|maximumCount = 20|struct Station\b" Rainbrook` gives no line.
4. The result gives the table of the deleted Swift tests and their crate cases.

Visual (open, for a person on an iPhone):

1. A typed station and a station from a feed in **My Stations**. Task 002 gives **Add**, so this check waits for it.
2. A station from a feed that is off air.
3. A typed station that an earlier version saved plays after the update.

## Result

Completed steps 3 to 8. Steps 1 and 2 were complete before this run.
The change remains in the working tree. No commit was made.

- `StationStore` reads and writes the crate text through the existing UserDefaults keys.
  The stored value remains UTF-8 `Data`. Read failures give an empty list and a playback diagnostic.
- `StationsModel` holds one station list for the app.
  `StationIO` adapts `StationResult` to the existing `ListRunner` transport and timers.
  The adapter saves only results with `changed == true`.
- `StationsSection` shows the crate rows, selection, feed images, live dots, off-air states and error text.
  The editor sends the typed events and shows the crate error text.
  `Delete` and `Restore` use the crate deletion record.
- The player receives `StationPlay` and keeps the stream sequence.
  Feed stations resolve their live values through `LiveItemEvent.plan(values:)`.
  Typed stations use `parseRelayEvent`.
  App Intents wait for the selected station read. The play URL starts the selected station.
- The app configures the station model with the existing Index client during initialization.
  Thus a background App Intent can use the client before the root view opens.
- Deleted the Swift station models, validation rules and their tests.
  The row guard permits station artwork, because a station row is not a release or track row.

### Components

Extended `StationStore`, `ListRunner`, `StationsSection`, `StationEditorView`, the player and the existing Undo path.
Reused `StationList`, `LiveItemEvent`, `BrowserArtwork` and the app HTTP client.
Added `StationsModel` and the thin `StationIO` adapter. No new transport or station rule was added.

### Accepted difference

The task permits the pinned crate to reject an IPv6 zone identifier during an add or edit.
The crate reads a stored station with that address without loss.
The crate result is the shared rule of the two apps (orchestrator choice above).

### Checks

- `StationAdapterTests`: five tests passed.
  These tests cover storage, read errors, unchanged results, feed responses, retry clocks and network errors.
- The existing migration vector and migration test remain unchanged.
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passed.
  All 823 Linux tests passed. The Swift 6 iPhone build and App Intents symbol checks passed.
- The search for the deleted Swift station rules returned no matches.
- `git diff --check` and the task component guard passed.
- Human visual checks remain open.

### Deleted Swift tests

The cases below are in `api/cases/station-cases.json` at musicindex-lib `0889329`.
The new adapter tests test the storage fallback and transport behavior in Swift.

| Deleted test | Crate case |
| --- | --- |
| `StationTests.testEmptyNameGivesTheHostOfTheStream` | `Empty name gives the stream host` |
| `StationTests.testA41CharacterNameKeeps40Characters` | `A 41 character name keeps 40 characters` |
| `StationTests.testEmptyAlternateGivesNil` | `An empty alternate gives no alternate` |
| `StationTests.testAlternateEqualToTheStreamThrowsSameStreams` | `Equal alternate throws SameStreams` |
| `StationTests.testABadStreamThrowsStreamInvalidURL` | `Invalid stream` |
| `StationTests.testABadTrackInfoThrowsTrackInfo` | `Invalid track info throws TrackInfo` |
| `StationTests.testStreamsGivesOneURLWithNoAlternate` | `An empty alternate gives no alternate` |
| `StationTests.testStreamsGivesTheStreamThenTheAlternate` | `The streams give the primary before the alternate` |
| `StationTests.testEventGivesTheParsedRelayEvent` | `The event gives the parsed relay event text` |
| `StationTests.testEventGivesNilWithNoTrackInfo` | `An empty event gives no relay event` |
| `StationStoreTests.testNoStoredListGivesAnEmptyListAndNoSelection` | `No stored list gives empty rows and no selection` |
| `StationStoreTests.testAStoredListThatDoesNotDecodeGivesAnEmptyList` | `An unreadable stored value gives StationReadError` |
| `StationStoreTests.testAddOfA21stStationThrowsListFull` | `Check 14: Twenty typed stations refuse each kind of add` |
| `StationStoreTests.testDeleteOfTheSelectedStationClearsTheSelection` | `Delete selected station clears selection and restores position` |
| `StationStoreTests.testDeleteOfAnotherStationKeepsTheSelection` | `Delete another station keeps selection and restore appends after shortening` |
| `StationStoreTests.testDeleteForUndoRestoresPositionAndSelection` | `Delete selected station clears selection and restores position` |
| `StationStoreTests.testDuplicateRestoreAndUnknownDeleteChangeNothing` | `Delete selected station clears selection and restores position` |
| `StationStoreTests.testRestoreAfterListShortensAppendsAndKeepsOtherSelection` | `Delete another station keeps selection and restore appends after shortening` |
| `StationStoreTests.testUpdateReplacesByIdAndKeepsPosition` | `Update keeps position and unknown identities change nothing` |
| `StationStoreTests.testUpdateOfAnUnknownIdChangesNothing` | `Update keeps position and unknown identities change nothing` |
| `StationStoreTests.testSelectOfAnUnknownIdChangesNothing` | `Update keeps position and unknown identities change nothing` |
| `StationListTests.testRowsWithoutDeletionKeepStationOrder` | `Rows keep station order` |
| `StreamAddressTests.testAcceptsDirectStreamsAndPreservesQuery` | `Texts are trimmed without URL normalization` |
| `StreamAddressTests.testAcceptsIPv6Stream` | `An IPv6 host gives the empty name` |
| `StreamAddressTests.testRejectsIncompleteOrUnsupportedAddresses` | `Invalid stream`, `Stream whitespace`, `Missing host`, `Wrong scheme`, `Zero port`, `Large port` |
| `StreamAddressTests.testRejectsCredentialsAndFragments` | `Credentials`, `Fragment` |

`StationStoreTests.testAStoredListThatDoesNotDecodeGivesAnEmptyList` maps to a crate read error.
The new adapter test tests the empty-list fallback in Swift.
The relay cases test the stored relay text. `parseRelayEvent` supplies the parsed event in the app.
