# Browser task 001: The musicindex API client, the decoders, the cursor and the 429 stop in Core

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The data source. ADR 0005 for Swift 6 and the gate.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 1.
- Depends on: nothing. Queue task 001 can run at the same time. The two tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets the read side of the stophammer HTTP API that the browser needs:

- Decodable types for the answers of `GET /v1/live-items`, `GET /v1/search`, `GET /v1/artist-names`,
  `GET /v1/feeds/{guid}` with `include=tracks,remote_items,publisher`, `GET /v1/feeds/by-name`,
  `GET /v1/feeds/recent` and `GET /v1/feeds/{guid}/tracks/{track_guid}`
- the URL of each read, from the base URL `https://api.musicindex.org`
- a list reader that follows `pagination.cursor` until `has_more` is false, a maximum of 10 pages (ADR 0037
  §The data source item 5)
- the 429 stop: an answer of 429 stops each read to that host for the seconds of `Retry-After`, or 30 s with no
  header (item 4)

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| HTTP GET with status and body | extend | Rainbrook/Core/EventStreamClient.swift | Do not change `SnapshotFetching`. Add a new protocol in the new file that also gives `Retry-After`. App task 003 makes `URLSessionSnapshotFetcher` conform to it. |
| JSON decoding | reuse | Rainbrook/Core/TrackDisplay.swift | Use `JSONDecoder` with `Decodable` types, as the Core decoders do. No shared decoder fits the stophammer envelope. |
| Time source for the stop | reuse | Rainbrook/Core/AudioClock.swift | Take the time as a parameter in seconds, as `AudioClock` and `BoostTrigger` do. The client has no clock of its own. |
| API client and decoders | new | Rainbrook/Core/MusicIndexAPI.swift | Searched rainbrook and ~/build/musicindex-lib on 2026-12-03. Rainbrook reads only the relay and curiohoster. musicindex-lib has a Rust client and no Swift code. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` §The data source, §The Live tab, §Search, §The sources of a context and
  §A live item
- `~/build/stophammer/docs/API.md`: §4 Query Envelope (line 859), `GET /v1/feeds/{guid}` (line 916),
  `GET /v1/feeds/recent` (line 1468), `GET /v1/feeds/by-name` (line 1557), `GET /v1/artist-names` (line 1698),
  `GET /v1/live-items` (line 2071), `GET /v1/feeds/{guid}/tracks/{track_guid}` (line 2169) and `GET /v1/search`
  (line 2476)
- `Rainbrook/Core/EventStreamClient.swift` (`SnapshotFetching`), `Rainbrook/Core/TrackDisplay.swift`
- `Tests/RainbrookCoreTests/BoostHistoryTests.swift` (the test style), `Package.swift` (the `Vectors` resources)

## Files to change

- `Rainbrook/Core/MusicIndexAPI.swift` (new)
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift` (new)
- `Tests/RainbrookCoreTests/Vectors/musicindex/` (new folder): one JSON file for each example answer

## Do not touch

- Each file outside the files above. Do not change `SnapshotFetching` or `URLSessionSnapshotFetcher`.
- `Rainbrook.xcodeproj/project.pbxproj` and all documents.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The data source item 4: one GET that also gives the `Retry-After` header.
public protocol MusicIndexHTTP: Sendable {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data)
}

/// ADR 0037 §The data source: the routes of the browser.
public enum MusicIndexRoute: Equatable, Sendable {
    case liveItems(view: LiveItemsView)        // now, upcoming, allEnded (view=all&status=ended)
    case search(query: String, kind: SearchKind)
    case artistNames(from: String)
    case feed(guid: String)                     // include=tracks,remote_items,publisher
    case feedsByName(artistKey: String)
    case recentFeeds(artistKey: String)
    case track(feedGuid: String, trackGuid: String)
    public func url(base: URL, cursor: String?) -> URL
}

public enum MusicIndexError: Error, Equatable, Sendable {
    case stopped(untilSeconds: Double)   // the 429 stop is in effect
    case status(Int)                     // an answer other than 200 or 429
    case decode                          // the body does not decode
}

/// ADR 0037 §The data source items 4 and 5.
public actor MusicIndexClient {
    public static let defaultBase: URL        // https://api.musicindex.org
    public init(http: any MusicIndexHTTP, base: URL = defaultBase)
    /// Reads one page. `now` is seconds on a monotonic clock that the caller gives.
    public func page<Row: Decodable & Sendable>(_ route: MusicIndexRoute, cursor: String?, now: Double) async throws -> MusicIndexPage<Row>
    /// Reads pages until `has_more` is false, a maximum of 10 pages. Gives all rows in order.
    public func all<Row: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> [Row]
    /// Reads one object, for example a feed or a track.
    public func object<Value: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> Value
}
```

The row types: `LiveItemRow`, `SearchRow`, `ArtistNameRow`, `FeedResponse` (with `tracks`, `remote_items` and
`publisher`), `FeedSummaryRow` and `TrackResponse`. Decode only the fields that ADR 0037 uses. Each field that the
API gives as nullable is optional. A field that the ADR does not use is not in the type. Use `CodingKeys` for the
snake case names.

## Constraints

- `Rainbrook/Core/` imports only `Foundation`. Code must compile in Swift 6 language mode with strict concurrency.
- Copy each example answer from `docs/API.md` into a fixture with no change. The first line of the test file gives
  the stophammer commit of the source: run `git -C ~/build/stophammer log -1 --format=%h`.
- These routes have no example of their own. Use these sources:
  - `GET /v1/feeds/{guid}/tracks/{track_guid}`: the text says "same shape as `GET /v1/tracks/{guid}`". Copy the
    example of `GET /v1/tracks/{guid}` (line 2239).
  - `GET /v1/feeds/recent` and `GET /v1/feeds/by-name`: the text says "Paginated array of feed objects". Make the
    fixture from the envelope of §4 (line 863). Put two feed objects in `data`. Each feed object is the example of
    `GET /v1/feeds/{guid}` (line 961) with only its top-level fields: no `tracks`, `payment_routes`,
    `remote_items` or `publisher`. For `by-name`, add `"sort_name"` to each row (line 1630). Give the second row a
    different `feed_guid` and `title`. Write a comment in the test file that says the fixture is made, and from which
    lines.
  - The `GET /v1/feeds/{guid}` example has no envelope `pagination`. Copy it as it is.
- These routes are not an escalation condition. Escalate only for a route that is not in this list and has no
  example.
- A `Retry-After` value that is not a whole number of seconds gives 30 s. Inference: the HTTP date form is not
  necessary, because stophammer sends no header on 2026-12-02. Write this in a code comment.
- A page with no row for the listener does not stop the read (item 5). The client does not filter rows.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and its section and item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.
- Do not add a package dependency.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests` decodes each example answer of the seven routes. It checks a minimum of two fields of each,
   and `enclosure_url` of a live item row.
2. A live item row with a null `enclosure_url` decodes, and the field is nil.
3. `url(base:cursor:)` gives the path and the query of each route. `allEnded` gives `view=all&status=ended`. A search
   of each kind gives the parameters of ADR 0037 §Search item 1. **Live** is not a route.
4. With a fake `MusicIndexHTTP`: `all` follows the cursor through three pages, also when the middle page has no row.
   It stops after 10 pages when `has_more` stays true.
5. With a fake: a 429 with `Retry-After: 12` at the time 100 makes each read before 112 throw
   `.stopped(untilSeconds: 112)` with no call to the fake. A read at 112 calls the fake.
6. With a fake: a 429 with no header stops reads for 30 s.
7. An answer of 500 throws `.status(500)`. A bad body throws `.decode`.
8. `swift test --build-system native` passes.
9. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes. If `xtool` is not on the PATH, report this criterion as open.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- An example answer of `docs/API.md` is not valid JSON, or a route that §Constraints does not name has no example.
- A field that ADR 0037 uses is not in the example answer.
- `ADR 0037 §Search item 4` (the `from` parameter of `GET /v1/artist-names`): report what `docs/API.md` says. Do not
  change the ADR.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints"

Do not touch:
- the items of "Do not touch"

Acceptance criteria:
- the items of "Acceptance criteria", section "Mechanical"

Test commands:
- `swift test --build-system native`
- `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
