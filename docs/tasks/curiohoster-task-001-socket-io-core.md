# curiohoster task 001: The Socket.IO client and the display state in Core

- Decision: [ADR 0032](../adr/0032-curiohoster-socket-io-live-value.md). ADR 0005 for Swift 6 and the gate.
- Depends on: nothing.
- The main session does the wiring in `Rainbrook/TrackInfoModel.swift` after this task. Do not change that file.

## Goal

`Rainbrook/Core/` gets the parts of ADR 0032 that run on Linux:

- the address form and the source selection
- the Engine.IO and Socket.IO codec, and the polling client
- the display state from a `remoteValue` payload
The app gets a `URLSession` adapter for the polling requests.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Relay address parser | extend | Rainbrook/Core/RelayEvent.swift | Add the form of the address and the polling URL. |
| Update type and backoff | reuse | Rainbrook/Core/EventStreamClient.swift | The new client gives `EventStreamUpdate` and uses `EventStreamClient.backoffSeconds`. |
| Value payload decoder | reuse | Rainbrook/Core/LiveValue.swift | The app gives each payload to `LiveValuePayload.decode` without a change. |
| Display state type | reuse | Rainbrook/Core/TrackDisplay.swift | The new mapper makes a `TrackDisplay` with its public initializer. |
| HTTP adapter of the app | extend | Rainbrook/URLSessionEventStream.swift | `URLSessionSnapshotFetcher` also conforms to the new polling protocol. |
| Engine.IO and Socket.IO client | new | Rainbrook/Core/SocketIOEventClient.swift | Searched rainbrook, ~/build/musicindex-lib, ~/build/curio-pub, ~/build/curiohoster, ~/build/musicindex-live-publisher and ~/build/musicindex-live-relay. The relay has only Rust test helpers (`tests/api.rs:6245-6406`). No Swift client exists. |

## Files to read

- `docs/adr/0032-curiohoster-socket-io-live-value.md` (all rules)
- `Rainbrook/Core/RelayEvent.swift`, `Tests/RainbrookCoreTests/RelayEventTests.swift`
- `Rainbrook/Core/EventStreamClient.swift` (the protocols, `EventStreamUpdate`, the backoff and the stop logic),
  `Tests/RainbrookCoreTests/EventStreamClientTests.swift` (the fakes and the test style)
- `Rainbrook/Core/EventStreamParser.swift` (`ServerSentEvent`)
- `Rainbrook/Core/TrackDisplay.swift` (the initializer, `Artwork`, `ValueIdentity`)
- `Rainbrook/URLSessionEventStream.swift`
- The capture, read only: `~/build/musicindex-research/sources/captures/2026-11-26-homegrown-hits-live-item/`
  `listen.py` and `events.jsonl`. Do not write in that folder. A listener writes `events.jsonl` now.
- `Rainbrook.xcodeproj/project.pbxproj`: the entries of `Core/HLSMasterPlaylist.swift`

## Files to change

- `Rainbrook/Core/RelayEvent.swift`, `Tests/RainbrookCoreTests/RelayEventTests.swift`
- `Rainbrook/Core/SocketIOEventClient.swift` (new), `Tests/RainbrookCoreTests/SocketIOEventClientTests.swift` (new)
- `Rainbrook/Core/EngineIOPacket.swift` (new), `Tests/RainbrookCoreTests/EngineIOPacketTests.swift` (new)
- `Rainbrook/Core/RemoteValueDisplay.swift` (new), `Tests/RainbrookCoreTests/RemoteValueDisplayTests.swift` (new)
- `Rainbrook/Core/LiveSourceSelection.swift` (new), `Tests/RainbrookCoreTests/LiveSourceSelectionTests.swift` (new)
- `Rainbrook/URLSessionEventStream.swift`
- `Rainbrook.xcodeproj/project.pbxproj`: one file reference and one build file for each new file in
  `Rainbrook/Core/`. Copy the shape of the `Core/HLSMasterPlaylist.swift` entries. Use new unique IDs.

## Do not touch

- `Rainbrook/TrackInfoModel.swift`, `Rainbrook/BoostModel.swift`, the boost code, `IcySync`, the station editor and
  all documents.

## The API

Use these names. The main session writes the wiring against them.

```swift
// RelayEvent.swift
public enum Form: Equatable, Sendable { case liveItems, eventQuery }   // nested in RelayEvent
public let form: Form
/// ORIGIN/socket.io/?EIO=4&transport=polling&event_id=ID
public var socketIOPollingURL: URL { get }

// LiveSourceSelection.swift
public enum LiveSourceSelection: Equatable, Sendable {
    case relay, socketIO
    /// ADR 0032 rule 3. status nil means a transport error, which gives .relay.
    /// A body that JSONSerialization reads gives .relay, with any status. Each other body gives .socketIO.
    public static func decide(status: Int?, body: Data?) -> LiveSourceSelection
}

// EngineIOPacket.swift
public struct EngineIOOpen: Equatable, Sendable { public let sid: String; public let pingInterval: Int; public let pingTimeout: Int } // milliseconds
public enum EngineIOPacket: Equatable, Sendable {
    case open(EngineIOOpen), close, ping, pong, message(String), noop, unknown(String)
    /// Splits a polling answer at 0x1E and decodes each packet.
    public static func decodePayload(_ text: String) -> [EngineIOPacket]
}
public enum SocketIOPacket: Equatable, Sendable {
    case connected, disconnected, connectError
    /// name: the first array item. data: the JSON text of the second array item, or "{}" when it is missing.
    case event(name: String, data: String)
    case other
    /// Parses the text of one Engine.IO message packet for the namespace, for example "/event".
    /// A packet for a different namespace gives .other.
    public static func parse(_ message: String, namespace: String) -> SocketIOPacket
}

// SocketIOEventClient.swift
public protocol PollingHTTP: Sendable {
    func get(_ url: URL, timeout: TimeInterval) async throws -> (status: Int, body: Data)
    /// Sends the body with Content-Type text/plain;charset=UTF-8.
    func post(_ url: URL, body: Data, timeout: TimeInterval) async throws -> (status: Int, body: Data)
}
/// The interface that TrackInfoModel uses for a value client. EventStreamClient also conforms (an extension).
public protocol LiveUpdateClient: Actor {
    func start() -> AsyncStream<EventStreamUpdate>
    func networkChanged()
    func stop()
}
public actor SocketIOEventClient: LiveUpdateClient {
    public init(
        pollingURL: URL, namespace: String = "/event", eventName: String = "remoteValue",
        http: any PollingHTTP, sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    )
}

// RemoteValueDisplay.swift
public enum RemoteValueDisplay {
    /// ADR 0032 rule 8. Gives nil for "{}", a payload with no title, or a body that is not a JSON object.
    public static func track(fromPayload data: Data) -> TrackDisplay?
}
```

## The client behavior

- `start()` gives `.status(.connecting)`, then runs one connection after the other until `stop()`.
- One connection does the steps of ADR 0032 rule 5. Add `&sid=SID` to the polling URL for each request after the
  handshake. Add a `&t=` cache breaker with a new value to each GET.
- The first poll timeout is 30 seconds. After the open packet it is `(pingInterval + pingTimeout) / 1000 + 5`
  seconds. A POST has a timeout of 15 seconds.
- `40/event,` with or without a JSON object after the comma (`40/event,{"sid":"..."}`) is `.connected`. On
  `.connected`, give `.status(.live)` and set the backoff index to 0.
- On ping `2`, POST `3`. A POST that fails ends the connection.
- On `.event(name, data)` with the configured name, give `.event(ServerSentEvent(event: name, id: nil, data: data))`.
  Ignore other names.
- The conditions of ADR 0032 rule 6 end the connection. Then give `.status(.waiting(seconds: N))`, sleep N seconds
  with the injected `sleep`, and connect again. N comes from `EventStreamClient.backoffSeconds`, and the index grows
  to the last item as in `EventStreamClient`.
- `networkChanged()` cancels the current connection or the current backoff and connects at once.
- `stop()` cancels all work, gives `.status(.stopped(.requested))` and finishes the stream. After `stop()`, the client
  sends no request.
- The client never gives `.snapshot` or `.replay`.

## The display mapping

Follow ADR 0032 rule 8 exactly. For a `music` payload: `TrackDisplay(artist: line[1] or "", title: title,
artwork: image as .url when it is an http or https URL with a host, else nil, value: ValueIdentity(eventGuid:,
blockGuid:) when both are non-empty strings, else nil, album: line[0] when it is a non-empty string, else nil)`. For
each other `type`, and for a missing `type`: the same, with artist "" and album nil. Trim white space of each text.

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR 0032 rule number.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.
- Do not add a package dependency.

## Acceptance criteria

### Mechanical

1. `EngineIOPacketTests`: a payload with an open packet and a message in one answer, split at 0x1E. The open packet
   of the capture (`sid`, `pingInterval`, `pingTimeout`). Ping, pong, close and noop. `40/event,`,
   `40/event,{"sid":"x"}`, `41/event,`, `44/event,{"message":"x"}` and a `42/event,["remoteValue",{...}]` packet. A
   `42/other,[...]` packet gives `.other` for `/event`.
2. `SocketIOEventClientTests` with a fake `PollingHTTP` and a fake `sleep`:
   - The handshake URL has `EIO=4`, `transport=polling` and `event_id`.
   - The second request is a POST of `40/event,` with `sid`.
   - A ping gives a POST of `3`. Each `remoteValue` gives one `.event`.
   - A 400 status gives `.waiting(seconds: 1)` and a new handshake. Two failures in a row give 1, then 2.
   - `.connected` sets the backoff to 1 again.
   - `stop()` gives `.stopped(.requested)` and no more requests.
3. `RelayEventTests`: each accepted address gives its form. `socketIOPollingURL` of
   `https://curiohoster.com/event?event_id=1873a383-d918-44e1-b6ff-c3598189dab6` is
   `https://curiohoster.com/socket.io/?EIO=4&transport=polling&event_id=1873a383-d918-44e1-b6ff-c3598189dab6`.
4. `LiveSourceSelectionTests`: status 200 with `{"seq":1,"track":null}` gives `.relay`. Status 404 with
   `{"error":"event_not_found"}` gives `.relay`. Status 404 with the HTML body `<!DOCTYPE html>...Cannot GET...`
   gives `.socketIO`. Status nil gives `.relay`.
5. `RemoteValueDisplayTests` with one `music`, one `chapter` and one `podcast` payload of the capture, copied into
   the test as string literals, and with `{}`. The results follow ADR 0032 rule 8.
6. `swift test --build-system native` passes.
7. `xtool dev build` passes. If `xtool` is not on the PATH, report this criterion as open. Do not report it as met.

### Visual

None in this task. The main session owns the visual criteria of ADR 0032.

## Report

List each changed file, the test result lines and each criterion as met or open.
