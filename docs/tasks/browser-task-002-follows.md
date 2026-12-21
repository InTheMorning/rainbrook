# Browser task 002: The follow store and the followed feeds in Core

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §Follows items 2 to 5, and §The data source items 4
  and 6. Stophammer ADR 0102 §1 gives the rows of the publisher view.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 2.
- Correction by the main session, 2026-12-04: the first run stopped, because `docs/API.md` has no example of a
  `publisher_to_music` row. The fixture now follows `src/query.rs`.
- Depends on: [browser task 001](browser-task-001-api-client.md). Boost task 001 can run at the same time. The two
  tasks change different files.
- Browser task 003 runs after this task, because it uses the test fake that this task shares.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets these parts:

- a follow value with four kinds, and a list of follows that adds, removes and finds a follow
- a store that keeps the list in one JSON file
- a reader that gives the followed feeds of each follow from the stophammer answers
- the rule that the app reads the followed feeds a maximum of once each hour

No screen changes in this task. App task 003 adds **Follow** and app task 004 adds the Library.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API client, routes and 429 stop | reuse | Rainbrook/Core/MusicIndexAPI.swift | Use `MusicIndexClient.all` with `.feedsByName` and `MusicIndexClient.object` with `.feed`. Do not add a route. |
| Publisher row decoder | extend | Rainbrook/Core/MusicIndexAPI.swift | `PublisherRow` gets `direction` and `musicFeedGuid`. |
| JSON file store | extend | Rainbrook/Core/PlaybackQueue.swift | Use the same method as `PlaybackQueueFileStore`: an actor with a file URL, an atomic write and an empty value for a bad file. Do not change `PlaybackQueue.swift`. |
| Test fake of the HTTP read | extend | Tests/RainbrookCoreTests/MusicIndexAPITests.swift | Remove `private` from `FakeMusicIndexHTTP` and its `Answer`. Then other test files can use it. Make no other change to it. |
| Follows, followed feeds and the hour rule | new | Rainbrook/Core/Follows.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type keeps a follow. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` §The data source, §Follows and §The pages
- `~/build/stophammer/docs/adr/0102-a-publisher-view-shows-its-playlists.md` §1
- `~/build/stophammer/docs/API.md`: `GET /v1/feeds/{guid}` (line 916, and the `publisher` example near line 1116),
  `GET /v1/feeds/by-name` (line 1557) and `GET /v1/artist-names` (line 1698)
- `~/build/stophammer/src/query.rs` at `e829451`: `PublisherResponse` (line 2017) and the publisher side of the facts
  (lines 3695 to 3745). The examples of `docs/API.md` show only a `music_to_publisher` row. The code gives the other
  rows. Each row has `direction` and `music_feed_guid`. On a row of a publisher feed, `music_feed_guid` is the album or
  the playlist that the publisher feed lists.
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/PlaybackQueue.swift` (`PlaybackQueueFileStore`)
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`, `Tests/RainbrookCoreTests/PlaybackQueueTests.swift` (the
  file store test)
- `Tests/RainbrookCoreTests/Vectors/musicindex/feed.json`, `by-name-feeds.json`

## Files to change

- `Rainbrook/Core/Follows.swift` (new)
- `Rainbrook/Core/MusicIndexAPI.swift`: only `PublisherRow`
- `Tests/RainbrookCoreTests/FollowsTests.swift` (new)
- `Tests/RainbrookCoreTests/Vectors/musicindex/publisher-feed.json` (new)
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`: only the `private` word of `FakeMusicIndexHTTP` and `Answer`

## Do not touch

- All documents, `project.pbxproj`, each app file in `Rainbrook/` outside `Rainbrook/Core/`, `PlaybackQueue.swift`
  and `TransportModel.swift`.
- Each file in `~/build/stophammer`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §Follows item 3.
public struct Follow: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// An artist with a `name` row of `GET /v1/artist-names`. The key is the `artist_key`.
        case artistName
        /// An artist with a `publisher` row. The key is the `feed_guid` of the publisher feed.
        case artistPublisher
        /// The key is the `feed_guid` of the `musicL` feed.
        case playlist
        /// The key is the `feed_guid` of the publisher feed.
        case curator
    }
    public let kind: Kind
    public let key: String
    /// The name that the Library shows.
    public let name: String
    public init(kind: Kind, key: String, name: String)
}

/// The follows of the listener, in the sequence that the listener added them.
public struct FollowList: Codable, Equatable, Sendable {
    public private(set) var follows: [Follow]
    public init(follows: [Follow] = [])
    /// True when the list has a follow with the same kind and key. The name does not count.
    public func contains(kind: Follow.Kind, key: String) -> Bool
    /// Adds the follow at the end. A follow with the same kind and key changes nothing.
    public mutating func add(_ follow: Follow)
    /// Removes the follow with the same kind and key.
    public mutating func remove(kind: Follow.Kind, key: String)
}

/// ADR 0037 §Follows item 2: one JSON file in the Application Support folder.
public actor FollowFileStore {
    public init(fileURL: URL)
    /// A missing file or a bad file gives an empty list.
    public func load() async -> FollowList
    public func save(_ list: FollowList) async
}

/// ADR 0037 §Follows items 4 and 5.
public struct FollowedFeeds: Equatable, Sendable {
    public static let readInterval: Double = 3600
    /// The feed GUIDs of each follow.
    public private(set) var feeds: [Follow: [String]]
    /// The time of the last read with no failure, in seconds on the clock of the caller. Nil before it.
    public private(set) var readAt: Double?
    public init()
    /// The GUIDs of all followed feeds, with no duplicate.
    public var allFeeds: Set<String>
    /// True when no read occurred, or when `readInterval` or more passed since `readAt`.
    public func isDue(now: Double) -> Bool
    /// Reads the feeds of each follow of `list`. A follow that is not in `list` leaves `feeds`.
    public mutating func read(_ list: FollowList, client: MusicIndexClient, now: Double) async
}
```

## Constraints

- The feeds of each kind (ADR 0037 §Follows item 4):
  - `artistName`: the `feed_guid` of each row of `client.all(.feedsByName(artistKey: key))`.
  - `artistPublisher` and `curator`: the key, and the `musicFeedGuid` of each row of `.feed(guid: key)` whose
    `direction` is `publisher_to_music` or `publisher_to_playlist`. Do not select links by a confirmed flag. ADR 0037
    §The pages item 3 shows what the view gives.
  - `playlist`: the key alone. Make no read.
- A read of one follow that fails keeps the earlier feeds of that follow (ADR 0037 §The data source item 6). Then
  `read` does not change `readAt`, so the next open reads again. A read with no failure sets `readAt` to `now`.
- `read` reads each follow in sequence, not in parallel. A playlist and many follows must not make many reads at the
  same time.
- `PublisherRow.direction` and `PublisherRow.musicFeedGuid` are optional. The JSON keys are `direction` and
  `music_feed_guid`.
- `FollowedFeeds` has no clock of its own. The caller gives `now`.
- The file store does not keep `FollowedFeeds`. The app keeps no copy of API data on the phone, except the follows
  (ADR 0037 §The data source item 6).
- The fixture `publisher-feed.json` is a feed answer of a publisher feed. Make it from the examples of `docs/API.md`.
  It has a minimum of one `publisher_to_music` row, one `publisher_to_playlist` row and one `music_to_publisher` row.
  The `publisher_to_music` and `publisher_to_playlist` rows use the fields of `PublisherResponse` in
  `src/query.rs`. Add a key `"_source": "stophammer docs/API.md and src/query.rs at e829451"` at the top level.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `FollowsTests`: the store keeps, reads and removes each of the four kinds of follow. A second store with the same
   file reads the same list. A bad file gives an empty list.
2. `FollowsTests`: `add` of a follow with the same kind and key and a different name changes nothing. `contains`
   finds a follow by kind and key.
3. `FollowsTests`: with `FakeMusicIndexHTTP`, `read` gives the feeds of each kind. The publisher kinds use
   `publisher-feed.json`, and the result has the key and the feeds of the two publisher rows, not the
   `music_to_publisher` row. The `artistName` kind uses `by-name-feeds.json`. The `playlist` kind sends no request.
4. `FollowsTests`: a read that gets a status 500 for one follow keeps the earlier feeds of that follow, and
   `readAt` does not change.
5. `FollowsTests`: `isDue` is true before the first read, false at `readAt + 3599` and true at `readAt + 3600`.
6. `MusicIndexAPITests` passes with no change other than the two `private` words.
7. `swift test --build-system native` passes.
8. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- A test needs a change of `MusicIndexClient` or of a route.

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
