# Browser task 004: The Live tab model in Core

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The Live tab items 1 to 6, §A live item items 1
  and 3, and §The data source items 4 to 6.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 3.
- Depends on: [browser task 002](browser-task-002-follows.md). Boost task 002 and app task 001 can run at the same
  time. The three tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets a Live tab model. The model reads the three live views and the new releases of the followed
artists. It gives the four sections of the Live tab from these rows and the followed feeds. It also gives the
60 s read rule, the live dot, **Play** and the empty state.

No screen changes in this task. App task 004 adds the Live tab screen.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API client, routes and 429 stop | reuse | Rainbrook/Core/MusicIndexAPI.swift | Use `MusicIndexClient.all` with `.liveItems(view:)`, and `MusicIndexClient.page` with `.recentFeeds(artistKey:)`. Do not add a route. |
| Live item row and feed row decoders | reuse | Rainbrook/Core/MusicIndexAPI.swift | `LiveItemRow` and `FeedResponse` decode the rows. Do not change them. |
| Followed feeds and follows | reuse | Rainbrook/Core/Follows.swift | The caller gives `FollowedFeeds.allFeeds` and the `artistName` keys of `FollowList`. Do not change `Follows.swift`. |
| Test fake of the HTTP read | reuse | Tests/RainbrookCoreTests/MusicIndexAPITests.swift | Use `FakeMusicIndexHTTP` as it is. |
| Live tab sections, read rule and row state | new | Rainbrook/Core/LiveTab.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type makes sections from live item rows. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` §The data source, §The Live tab and §A live item
- `~/build/stophammer/docs/API.md` at `e829451`: `GET /v1/live-items` (line 2103) and `GET /v1/feeds/recent`
  (line 1468)
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/Follows.swift`
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`, `Tests/RainbrookCoreTests/FollowsTests.swift`
- `Tests/RainbrookCoreTests/Vectors/musicindex/live-items.json`, `recent-feeds.json`

## Files to change

- `Rainbrook/Core/LiveTab.swift` (new)
- `Tests/RainbrookCoreTests/LiveTabTests.swift` (new)

## Do not touch

- All documents, `project.pbxproj`, each app file in `Rainbrook/` outside `Rainbrook/Core/`, and each other file in
  `Rainbrook/Core/`.
- Each file in `~/build/stophammer`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The Live tab.
public struct LiveTab: Sendable {
    public enum Section: Equatable, Sendable { case liveNow, startingSoon, recentlyLive }

    /// One row of a live section.
    public struct Row: Equatable, Sendable, Identifiable {
        /// The `live_item_guid`.
        public let id: String
        public let section: Section
        public let feedGuid: String
        public let title: String
        public let feedTitle: String?
        public let imageURL: URL?
        public let scheduledStart: Int?
        public let scheduledEnd: Int?
        /// The stream of the row. Nil when `enclosure_url` is null or not a URL.
        public let streamURL: URL?
        public let liveValueURI: String?
        /// ADR 0037 §A live item item 3: true only for a row of `view=now`.
        public var showsLiveDot: Bool { section == .liveNow }
        /// ADR 0037 §A live item item 1: true only with a stream.
        public var canPlay: Bool { streamURL != nil }
    }

    /// One release of **New from your artists**.
    public struct Release: Equatable, Sendable, Identifiable {
        /// The `feed_guid`.
        public let id: String
        public let title: String
        public let artist: String?
        public let imageURL: URL?
        public let releaseDate: Int?
    }

    /// ADR 0037 §The Live tab item 5.
    public static let readInterval: Double = 60
    /// ADR 0037 §The Live tab item 3.
    public static let recentlyLiveSeconds: Int = 7 * 86_400
    /// ADR 0037 §The Live tab item 4.
    public static let newReleaseCount = 20

    public private(set) var liveNow: [Row]
    public private(set) var startingSoon: [Row]
    public private(set) var recentlyLive: [Row]
    public private(set) var newReleases: [Release]
    /// The time of the last read, on the monotonic clock of the caller. Nil before it.
    public private(set) var readAt: Double?
    /// ADR 0037 §The data source item 6: true when a read of the last refresh failed.
    public private(set) var isUnavailable: Bool

    public init()

    /// ADR 0037 §The Live tab item 6: true when the listener follows nothing.
    public static func needsFollow(_ list: FollowList) -> Bool

    /// True when no read occurred, or when `readInterval` or more passed since `readAt`.
    public func isDue(now: Double) -> Bool

    /// Reads the three live views and the new releases.
    /// - `feeds`: the followed feeds (`FollowedFeeds.allFeeds`).
    /// - `artistKeys`: the keys of the `artistName` follows, in the sequence of the follow list.
    /// - `now`: seconds on the monotonic clock of the caller, for the client and `readAt`.
    /// - `unixNow`: the wall clock in Unix seconds, for the 7 day rule.
    public mutating func refresh(
        feeds: Set<String>, artistKeys: [String], client: MusicIndexClient, now: Double, unixNow: Int
    ) async
}
```

## Constraints

- **Live now** has each row of `client.all(.liveItems(view: .now))` whose `feedGuid` is in `feeds`, in the
  sequence of the API.
- **Starting soon** has each row of `.liveItems(view: .upcoming)` whose `feedGuid` is in `feeds`. Sort it by
  `scheduledStart`, earliest first. A row with no `scheduledStart` goes last.
- **Recently live** has each row of `.liveItems(view: .allEnded)` whose `feedGuid` is in `feeds`, while `unixNow` is
  less than the end plus `recentlyLiveSeconds`. The end is `scheduledEnd`, or `scheduledStart` when the row has no
  `scheduledEnd`. A row with neither time is not in the section. Sort the section by the end, newest first.
- **New from your artists** reads one page of `.recentFeeds(artistKey:)` for each key, with `client.page` and no
  cursor. Do not follow the cursor. Each page has the newest releases first (`docs/API.md` line 1482). Merge the
  rows of all keys, and remove a second row with the same `feedGuid`. Sort them by `releaseDate`, newest first. A
  row with no `releaseDate` goes last. Keep the first `newReleaseCount` rows. Inference: `release_date` is the best
  field to merge on, because the row does not give the date of its newest item. Write this inference in a code
  comment.
- With an empty `feeds`, `refresh` makes no live read and empties the three live sections. With an empty
  `artistKeys`, it makes no recent read and empties `newReleases`.
- The reads occur in sequence, not in parallel.
- A read that fails keeps the earlier rows of its section and sets `isUnavailable` to true. A refresh with no failed
  read sets `isUnavailable` to false. Each refresh sets `readAt` to `now`, also with a failure, so that a failure
  does not start a read each second. `MusicIndexError.stopped` is a failure.
- `imageURL` of a row is `feedImageURL`. `imageURL` of a release is `imageURL` of the feed row. A text that is not a
  URL gives nil.
- The model has no clock and no timer. The caller gives `now` and `unixNow`. App task 004 owns the 60 s timer.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `LiveTabTests`: a row of a feed that is not followed is in no section. Check each of the three live views.
2. `LiveTabTests`: an ended row with a `scheduledEnd` is in **Recently live** at end plus 604799 s, and not at end
   plus 604800 s. A row with no `scheduledEnd` uses `scheduledStart` in the same way.
3. `LiveTabTests`: `showsLiveDot` is true for a row of **Live now**. It is false for a `pending` row of
   **Starting soon** and for an `ended` row of **Recently live**.
4. `LiveTabTests`: `canPlay` is false for a row with a null `enclosure_url`, and true for a row with a URL.
5. `LiveTabTests`: **New from your artists** merges the pages of two keys, removes a duplicate feed, sorts by
   `releaseDate` and keeps 20 rows. A test with 25 rows checks the limit.
6. `LiveTabTests`: a status 500 on the `upcoming` read keeps the earlier **Starting soon** rows, sets
   `isUnavailable`, and does not change the other sections. A refresh after it with no failure clears
   `isUnavailable`.
7. `LiveTabTests`: `isDue` is true before the first refresh, false at `readAt + 59` and true at `readAt + 60`.
8. `LiveTabTests`: empty `feeds` and empty `artistKeys` send no request. `needsFollow` is true for an empty list.
9. `swift test --build-system native` passes.
10. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

Make the fixtures in the test file from `live-items.json` and `recent-feeds.json`. Change only `feed_guid`, `status`,
`scheduled_start`, `scheduled_end`, `enclosure_url`, `release_date` and `title`.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- A test needs a change of `MusicIndexClient`, of a route or of a decoder.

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
