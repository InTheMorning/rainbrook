# Parity step 2 task 002: The relay display session comes from musicindex-lib

- Decision: musicindex ADR 0117 R-CORE-1 and R-CORE-6, in `~/build/musicindex/docs/adr/0117-*.md`.
  Rainbrook ADR 0008, ADR 0011, ADR 0018, ADR 0028 rule 13, ADR 0017 §The fallback and ADR 0036 give the behavior.
  The crate now holds each rule.
- Source: the brief `~/build/musicindex-research/research_notes/client-apps/queue-and-player-rainbrook-brief.md`
  at research commit `92ee270`, Work item 2, "the relay part of `TrackInfoModel.swift`". Task 001 (commit `b105258`)
  did the other parts.
- Crate: musicindex-lib `0889329` (on top of `1f83f81`, api task 027, which this step does not use). Read `docs/tasks/api-task-026.md` in
  `~/build/musicindex-lib` with `git -C ~/build/musicindex-lib show 0889329:docs/tasks/api-task-026.md`. The lib
  working tree has changes of a different session. Read each lib file only with `git show 0889329:PATH`.
- The pin of `scripts/build-musicindex-ffi.sh` is `0889329` in the working tree. The binding is built. Do not change
  that script.
- Operator choice (orchestrator, 2026-12-11): an empty ICY text after a snapshot shows the live item lines
  (ADR 0028 §The station identity). The Swift rule showed the default title, which is a defect.
  `Tests/RainbrookCoreTests/LiveItemLinesRuleTests.swift` records this choice.

## Goal

`TrackInfoModel` gives each relay input to one binding `DisplaySession` for each playback, and reads its
`DisplayView`. The change deletes the Swift copy of the session rules: the `IcySync` property, the timed track, the
timed applies and the held value ends (R-CORE-6). Swift keeps only the parts of the brief, Work item 3: the
Socket.IO source path, the audio clock timer with `liveDueAt`, the overlays, the artwork, Now Playing and the payment
pairing.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Relay display session | reuse | /home/citizen/build/musicindex-lib/stream/src/display_session.rs | The crate owns the session rules (api task 026). |
| Audio clock timer | extend | Rainbrook/TrackInfoModel.swift | `armTimer` and `fireDueItems` keep the timer. Each entry is a session wait or a relay payload. |
| Live item lines rule | extend | Rainbrook/TrackInfoModel.swift | `updateLines` keeps the live item overlay. It reads the session view. |

## Files to read

- The brief, and the lib task file above.
- `stream/src/display_session.rs` and `ffi/src/stream.rs` at `0889329`.
- The generated Swift names in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Search for
  `DisplaySession`, `DisplayEvent`, `DisplayWait`, `DisplayResult`, `DisplayView` and `ShownTrack`.
- `Rainbrook/TrackInfoModel.swift`, the complete file.
- `Tests/RainbrookCoreTests/LiveItemLinesRuleTests.swift`, `BoostBeforeIcyTests.swift` and `JingleReplayTests.swift`.
- `~/.agents/skills/asd-ste100/SKILL.md`. Write each comment and the result text in that language.

## Files to change

- `Rainbrook/TrackInfoModel.swift`.
- `Tests/RainbrookCoreTests/BoostBeforeIcyTests.swift` and `Tests/RainbrookCoreTests/JingleReplayTests.swift`
  (item 7).
- `Tests/RainbrookCoreTests/LiveItemLinesRuleTests.swift` (item 8).
- Each other file that the compiler names.
- This file: write only the result section.

## Do not touch

- The Socket.IO source path: `handleSocket`, `newSocketSession`, `isSameState`, `lastSocketTrack` and `socketKeys`.
  Change it only where it read `relayTrack` or `sync` (item 5).
- The live value client: `startValueClient`, `stopValueClient`, `handleValue` and `updateValueClient`.
- The artwork, the station identity, Now Playing and the playback log lines (`recordRelayTrack`).
- Each document except this file, `Package.swift`, `Vendor/`, `scripts/`, `AGENTS.md` and musicindex-lib.

## What to build

1. **One session for each playback.** Replace `sync`, the non-Socket.IO use of `relayTrack`, `pending`,
   `PendingApply`, `valueEnds`, `nextApplyID`, `schedule`, `firePendingApply`, `scheduleValueEnd` and
   `releaseValueEnd` with one property `session: DisplaySession` and one list of waits.
   - Each wait has the session wait ID, `dueAt` (the audio time) and `liveDueAt` (the monotonic time), as now.
     A wait gets `dueAt = player.audioTime + milliseconds / 1000` and `liveDueAt = Self.uptime + milliseconds / 1000`.
   - Each `session.update(event:)` gives `DisplayResult.waits`. Add each wait to the list and call `armTimer()`.
     Then call `updateLines()`.
   - Where the code makes `IcySync()` now (Stop, the track source), make a new session with
     `DisplaySession(event: event)` and clear the list of waits. The event can be nil: a station with no relay event
     still gets its ICY lines from the session. Write no Swift rule for the lines of a session with no event.
     `icyLogLine` stays.
2. **The relay updates.** `handle(_:)` keeps the decode of nothing: it sends
   `.relay(update:bufferedAheadSeconds: player.bufferedAheadSeconds())` for each update. It keeps the platform steps:
   `prefetchArtwork` of the decoded track (decode with `decodeTrackDisplay` only for the prefetch), the status log
   line, `relayStatus`, and for `.stopped(.notFound)` and `.stopped(.notReserved)` the steps `pathTask`,
   `relayStopped`, `stopValueClient()` and `boost.sessionEnded()`. The session clears its own states and waits.
   Remove from the list each wait that the session no longer has: clear the list where the session clears its waits
   (a stop status, the `.waiting` status without ICY, and the first ICY text).
3. **The ICY text.** `icyTextChanged` sends `.icyText(value:)`. Then `boost.icyText(text, track:)` gets
   `session.view().relayTrack`. `probeSource` does the same in place of `sync.relayTrack()`. Keep the order of the
   other steps.
4. **The alternate stream.** `alternateStreamStarted` sends `.alternateStream`. It keeps `newSocketSession()` and
   `boost.streamChanged()`.
5. **The event change.** `applyEvent` sends `.eventChanged(event: newEvent)` in place of `sync.clearStates()` and
   `setRelayTrack(nil)`, and clears the list of waits. It does not make a new session, because the session keeps its
   ICY state (Orchestrator choice 2026-12-11, option A). Write no Swift copy of the event change rule. It keeps the
   other steps.
6. **The timer.** `fireDueItems` sends `.fire(id:)` for each due wait, newest first, and removes it from the list.
   A newer track wait removes the older track waits in the session, so their `.fire` changes nothing.
   `audioClockChanged` moves each `dueAt` to its `liveDueAt`, as now. `armTimer` uses the list of waits and
   `boost.nextAudioTime`.
7. **The lines.** `updateLines` reads `let view = session.view()`.
   - Not Socket.IO: `selected = view.relayTrack`, `valueEnded = view.valueEnded`,
     `baseLines = view.lines ?? trackLinesSelect(relay: nil, icy: nil)`.
   - Socket.IO: keep a Swift property `socketTrack` (the old `relayTrack`, set only by `handleSocket`).
     `selected = socketTrack` with a value identity, as now. `valueEnded = view.valueEnded`.
     `baseLines = trackLinesSelect(relay: socketTrack, icy: icyTrack)`, where `icyTrack` is
     `view.hasIcy ? icyTitleParse(text:)` of the last ICY text : `nil`.
   - The live item: `valueEnded || (relayTrack == nil && icyTrack == nil)`, where `relayTrack` is `view.relayTrack`
     (not Socket.IO) or `socketTrack` (Socket.IO). This is the rule of `LiveItemLinesRuleTests`.
   - The station overlay, the artwork and Now Playing stay as now.
8. **The tests.**
   - `BoostBeforeIcyTests` and `JingleReplayTests`: the table "Swift test map" of lib task 026 gives each test.
     Delete each test that the table maps to a lib case only. Keep each test that the table keeps in Swift, and change
     it to the binding types where necessary. The result gives a table with each kept test and its reason.
   - `LiveItemLinesRuleTests`: delete `swiftRule` and the `swift:` argument, because this task deletes the Swift
     rule. Keep each case with its session result. If the app gets a function for the live item rule, the test calls
     that function.
9. If a rule cannot move as this file says, or a choice changes the behavior, stop and report it.

## Rules for the implementer

- No Swift file keeps a rule of the session (brief mechanical criterion 2). A Swift wrapper only passes values.
- Do not commit. The main session reads the diff, runs the gate and commits.

## Acceptance criteria

Mechanical:

1. `swift test` passes on Linux.
2. `xtool dev build` passes (the iPhone build in Swift 6 language mode).
3. `git grep -nE "IcySync\(|firePendingApply|scheduleValueEnd|PendingApply|valueEnds" Rainbrook` gives no line.
4. `LiveItemLinesRuleTests` passes with the session rule only.
5. The result gives the test table of item 8.

Visual (open, for a person on an iPhone):

1. The relay track lines change at the same time as before.
2. A live item stream with an empty StreamTitle after a song shows the live item title and the feed title, not
   "Rainbrook".

## Result

`TrackInfoModel` uses one `DisplaySession` for each playback.
The binding receives the relay updates, ICY texts, event changes, alternate stream changes and wait fires.
The app reads `DisplayView` for its selected track, value end and base lines.
The Swift session rules and held value ends are removed.

The change reuses the binding session at musicindex-lib `0889329`.
It extends the audio clock timer and the live item overlay in `TrackInfoModel`.
No new base component was needed.

The timer keeps `dueAt` and `liveDueAt`, and fires due waits in newest arrival first.
An event change keeps the session and its ICY state.
An empty ICY text after a snapshot selects the live item lines.
The Socket.IO source, live value client, artwork, station identity and Now Playing code keep their platform roles.

The iPhone compiler also required the full type name `RainbrookCore.Station` in `PlayerView.swift` and `StationsSection.swift`.
The binding exports a different `Station` type.
These corrections change only the type references.

### Checks

| Check | Result |
| --- | --- |
| Changed test suites | Pass: 14 tests, 0 failures. These suites had 17 tests before this change. |
| `LiveItemLinesRuleTests` | Pass: all 6 cases use the session rule only. |
| `swift test` (main session, `scripts/check.sh`) | Pass: 842 tests, 0 failures, after the fixture change below. |
| `xtool dev build` | Pass: Swift 6 iPhone build (main session, `scripts/check.sh`). |
| Removed session symbols in `Rainbrook/` | Pass: the required search gives no line. |
| ADR links and design tokens | Pass. |
| Base component guard and `git diff --check` | Pass. |

The delegate run crashed in `SearchListRunnerTests.testLiveTab*` at line 132. The pin alone causes this crash: musicindex-lib
`1f83f81` (api task 027) opens the Music segment first and probes `/podcast/v1/live-items`, and the fixture map had no
body for that route.

- Operator choice (orchestrator, 2026-12-11, option A): the fixture map answers `/podcast/v1/live-items`, and
  `checkLive` asserts the Music rows that the crate gives. It waits for the Music state too. The Live tab screen does
  not change in this task.
- Open, owner the Live tab handoff: `LiveView` reads the My Stations fields `liveNow`, `startingSoon`,
  `recentlyLive` and `newReleases`. The app sends no `Segment` event, so these fields stay empty, and the Live tab
  shows no followed live item and no new release.

The iPhone visual checks remain open.

### Kept Swift Tests

| Test | Reason |
| --- | --- |
| `BoostBeforeIcyTests.testWithoutIcyThePayableRelayTrackIsTheBoostTarget` | Checks payment pairing with the session selection. |
| `BoostBeforeIcyTests.testWithoutIcyTheDeadBlockIsNoBoostTarget` | Checks dead block payment pairing. |
| `BoostBeforeIcyTests.testRelayTracksBeforeTheFirstIcyTextStartNoAutoBoost` | Checks the automatic boost trigger. |
| `JingleReplayTests.testTheJingleOf20261125ShowsTheStationLinesAndNoManualTarget` | Checks the station overlay and payment pairing. |
| `JingleReplayTests.testTheDisplayStateBeforeTheDeadBlockGivesTheSameResult` | Checks the station overlay and payment pairing in the other arrival sequence. |
| `JingleReplayTests.testTheDeadBlockWithAReservedHostGivesTheSameResult` | Checks the station overlay and payment pairing with the reserved host. |
| `JingleReplayTests.testOnHlsTheStationLinesWaitForThePlayTime` | Checks the station overlay and payment pairing at the audio play time. |
| `JingleReplayTests.testTheDeadBlockAloneStopsTheManualBoostWhenItsAudioPlays` | Checks payment pairing without a display state. |
| `LiveItemLinesRuleTests.testIcyTextThatMatchesTheRelayStateGivesTheSameResult` | Checks the live item overlay with a matched relay track. |
| `LiveItemLinesRuleTests.testIcyTextWithNoMatchGivesTheSameResult` | Checks the live item overlay with an unmatched ICY track. |
| `LiveItemLinesRuleTests.testEmptyIcyTextWithNoRelayStateGivesTheSameResult` | Checks the live item overlay without a relay track. |
| `LiveItemLinesRuleTests.testAlternateStreamAfterIcyGivesTheSameResult` | Checks the live item overlay after the alternate stream starts. |
| `LiveItemLinesRuleTests.testFirstIcyTextEmptyAfterASnapshotShowsTheLiveItemLines` | Checks the operator choice for the first empty ICY text. |
| `LiveItemLinesRuleTests.testEmptyIcyTextBetweenSongsAfterASnapshotShowsTheLiveItemLines` | Checks the operator choice for an empty ICY text between songs. |

These tests were removed because lib task 026 maps them to session cases:

| Removed test | Lib case |
| --- | --- |
| `BoostBeforeIcyTests.testWithIcyTheTrackThatTheIcyTextSelectsWins` | `afterTheFirstIcyTextTheIcyTextReleasesTheState` |
| `JingleReplayTests.testANewStreamTitleCancelsTheHeldValueEnd` | `newIcyTextCancelsHeldValueEnd` |
| `JingleReplayTests.testANewValueBlockCancelsTheHeldValueEnd` | `newValueBlockCancelsHeldValueEnd` |
