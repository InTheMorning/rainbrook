# Relay task 001: Call the relay client crate through the binding

- Decision: musicindex ADR 0117 R-CORE-1, R-CORE-4 and R-CORE-6 item 3. musicindex ADR 0121 (a client crate makes
  no network call and gives a step function).
- Brief: `~/build/musicindex-research/research_notes/client-apps/relay-events-move-brief.md` §Step 2.
- Plan of the crate: `~/build/musicindex-lib/docs/plans/relay-client-plan.md` §The API Form, §The Transition Rules
  and §The Duties Of The App.
- The binding: musicindex-lib 6b269f7. `scripts/build-musicindex-ffi.sh` has this revision. The generated Swift file
  is `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`.

## Goal

Rainbrook reads the relay events, the relay value payloads and the Socket.IO live value through the crate
`musicindex-relay-client` in the module `MusicIndexFFI`. The eight Swift files of the subject and their tests are
deleted in this change. The app keeps the network calls, the timers and the shown text (R-CORE-4).

## Design (main session decision)

1. Core and the app use the binding types directly: `RelayEvent`, `RelayEventChange`, `RelayValuePayload`,
   `RelayValueDestination`, `RelayDestinationKind`, `RelayStatus`, `RelayStopReason`, `RelayUpdate`,
   `RelayServerSentEvent`, `SocketIoSongKeys` and the functions `parseRelayEvent`, `relayArtworkUrl`,
   `relayEventChange`, `decodeLiveValue`, `decodeMetadataSnapshot`, `payableDestination` and `onDemandPayload`.
   Do not add a `typealias` with an old name. Do not write a Swift wrapper type that copies a binding type.
2. Add one Core file, `Rainbrook/Core/RelayClientRunner.swift`, with `import MusicIndexFFI`. It holds:
   - the transport protocols `LineStreamOpening`, `SnapshotFetching` and `PollingHTTP`, and the struct
     `LineStreamResponse`. Move them from the deleted files with no change.
   - One `actor RelayClientRunner` that drives `RelayEventStreamClient` or `RelaySocketIoEventClient`. It has
     `start() -> AsyncStream<RelayUpdate>`, `networkChanged()` and `stop()`. It replaces the protocol
     `LiveUpdateClient` and the two Swift actors.
   The runner does the duties of the app in the plan §The Duties Of The App. It gives inputs from one serial queue
   (the actor), and it does not give an input while it does a list of commands.

   It starts each command and does not
   wait for a request to end before the next command. It maps `Cancel { token }` to the cancel of the task of that
   token. It maps the cancel of the consumer of its stream to `Stop`, and it finishes its stream after
   `Status(Stopped)`. It runs each timer with an injected sleep function, so tests run with no clock. The snapshot
   timeout is 15 seconds, and the stream timeout is 60 seconds. The transport adapters set them.
3. A URL text from the binding becomes a `URL` only where the app makes a request or shows an image. If the text is
   not a valid URL, the runner sends the matching failed input (`SnapshotFailed`, `StreamFailed` or `HttpFailed`).
4. `RelayStatusText.message(for:)` takes `RelayStatus?`. The text does not change.
5. `StationIdentity` keeps the dead block title as a private constant `"No V4V track playing"` if the binding has no
   such constant. Search the generated file first.
6. Each Core file that uses a relay type gets `import MusicIndexFFI`. The app target in `Rainbrook.xcodeproj` has no
   binding target yet (AGENTS.md). Do not change that.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Relay client crate binding | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | The crate holds the parser, the decoder and the client state. Do not change the generated file. |
| Binding build script | reuse | scripts/build-musicindex-ffi.sh | The revision is already 6b269f7. |
| Swift transport adapters | extend | Rainbrook/URLSessionEventStream.swift | Keep the SSE headers, the POST content type and the line reader rules. Change only the type names. |
| Relay status text | extend | Rainbrook/Core/RelayStatusText.swift | It takes `RelayStatus?`. |
| Relay client runner | new | Rainbrook/Core/RelayClientRunner.swift | Searched Rainbrook/Core, Rainbrook and ~/build/musicindex-lib. No Swift driver for a step-function client exists. The two deleted actors held this duty. |

## Files to read

- `~/build/musicindex-lib/docs/plans/relay-client-plan.md`
- `~/build/musicindex-lib/ffi/src/relay.rs` and the generated Swift file above
- The eight files to delete (for the behavior to keep), `Rainbrook/TrackInfoModel.swift`, `Rainbrook/BoostModel.swift`,
  `Rainbrook/ArtworkLoader.swift`, `Rainbrook/URLSessionEventStream.swift`
- `Tests/RainbrookCoreTests/EventStreamClientTests.swift` and `SocketIOEventClientTests.swift` for the fake
  transports

## Files to delete

- `Rainbrook/Core/RelayEvent.swift`, `RelayEventChange.swift`, `EventStreamParser.swift`, `EventStreamClient.swift`,
  `EngineIOPacket.swift`, `SocketIOEventClient.swift`, `SocketIOSongKeys.swift`, `LiveValue.swift`
- `Tests/RainbrookCoreTests/RelayEventTests.swift`, `RelayEventChangeTests.swift`, `LiveValueTests.swift`,
  `OnDemandValueTests.swift`, `EventStreamParserTests.swift`, `EventStreamClientTests.swift`,
  `EngineIOPacketTests.swift`, `SocketIOEventClientTests.swift`, `SocketIOSongKeysTests.swift`
- The `PBXFileReference` and `PBXBuildFile` lines of the eight Core files in `Rainbrook.xcodeproj/project.pbxproj`

## Files to change

- `Rainbrook/Core/Station.swift`, `StationIdentity.swift`, `BoostPairing.swift`, `BoostRecord.swift`,
  `BoostPlan.swift`, `BoostRoutingFee.swift`, `BoostPayer.swift`, `BoostSplit.swift`, `DailySongRecord.swift`,
  `RelayStatusText.swift`
- `Rainbrook/TrackInfoModel.swift`, `BoostModel.swift`, `ArtworkLoader.swift`, `URLSessionEventStream.swift`
- The tests that use the old types: `BoostPairingTests`, `BoostRecordTests`, `BoostPlanTests`, `BoostRoutingFeeTests`,
  `BoostRoutesTests`, `BoostSplitTests`, `BoostSheetTextTests`, `BoostPayerTests`, `BoostBeforeIcyTests`,
  `DailySongRecordTests`, `JingleReplayTests`, `PlayerScreenModelTests`, `StationIdentityTests`,
  `RelayStatusTextTests`. Keep what each test checks. Change only the types and the constructors.
- `Rainbrook.xcodeproj/project.pbxproj`: add `RelayClientRunner.swift` with the IDs `0000000000000000000002B6`
  (file reference) and `0000000000000000000002B7` (build file), in the same groups and phases as the other Core files.

## Files to add

- `Rainbrook/Core/RelayClientRunner.swift`
- `Tests/RainbrookCoreTests/RelayClientRunnerTests.swift`

## Acceptance criteria

Mechanical:

1. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes. It runs the host tests, the iOS build and the checks.
2. `grep -rnwE "struct RelayEvent|struct EventStreamParser|enum EngineIOPacket|LiveValuePayload|LiveValueDestination|EventStreamStatus|EventStreamUpdate|LiveUpdateClient" Rainbrook Tests`
   finds nothing.
3. `RelayClientRunnerTests` proves with fake transports: a consumer cancel gives `Stop` and ends the stream; the
   stream finishes after `Status(Stopped)`; a `Cancel` command cancels the open request of its token; a timer
   command fires through the injected sleep; the event stream runner gives `Connecting`, `Snapshot`, `Live` in this
   order for a snapshot 200 and a stream 200.
4. The diff changes no file outside the lists above.

Visual (a person checks on the iPhone; report as open):

1. The track display changes with the station, the same as before.
2. A boost goes to the recipients of the current track.

## Rules for the delegate

- Write each code comment in Simplified Technical English. The skill is
  `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree and report it.
- Do not change a document in `docs/`, `AGENTS.md` or `README.md`. The main session changes them.
- If the binding does not give a behavior that a deleted Swift file gave, do not write it again in Swift. Stop at
  that point only if the app cannot build without it. List each such behavior in the report.
- Do not make an architecture decision. If the design above cannot work, stop and report.
