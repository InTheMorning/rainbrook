# Boost task 003: The value, the plays and the auto-boost line of an on-demand track in Core

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Auto-boost of an on-demand item, §The value of an on-demand item
  items 1, 4 and 5, §Overrides items 3, 6 and 11, §The signals items 1 to 4, §The limits and §The minimum play time.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 5, step A.
- Depends on: wave 4, committed. No other task runs at the same time.
- Operator choice by the main session, 2026-12-04: the play record of ADR 0036 §The limits uses the station block
  record. The payload of a play has the block `play:` followed by the play identifier, so `paidBlocks` stops a
  second auto-boost of one play.
- Operator choice by the main session, 2026-12-04: the artist target of a track reads `publisher_feed_guid` from
  `GET /v1/feeds/{guid}` (the route `.feed(guid:)` that exists). The track route with `include=payment_routes` does
  not give that field.
- Operator choice by the main session, 2026-12-04: the auto-boost line uses the texts of "The texts" below. They
  follow the examples of ADR 0036 §The signals items 1 and 2.
- The fixture `Tests/RainbrookCoreTests/Vectors/musicindex/track-payment-routes.json` is an answer of the live node
  on 2026-12-04. The main session added it. Do not change it.
- Operator choice by the main session, 2026-12-04, at the review: `BoostModel.reasonName` gets the case `never`,
  because the iOS build needs an exhaustive switch. The packet did not name that file, so the run stopped there.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets these parts. No screen changes in this task. App task 007 uses them.

- the read of the payment routes of a track, and a `LiveValuePayload` made from them
- the plays of on-demand items, with the boost moment of each play
- the auto-boost decision of an on-demand play
- the targets of the overrides for a track
- the texts of the auto-boost line

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API routes and decoders | extend | Rainbrook/Core/MusicIndexAPI.swift | Add the route `trackValue`, the row `PaymentRouteRow` and `TrackResponse.paymentRoutes`. |
| Payable destination rules | extend | Rainbrook/Core/LiveValue.swift | Move the checks of `destination(from:)` into one internal function that the relay payload and the routes use. Do not make a copy of the checks. |
| Played audio count | reuse | Rainbrook/Core/PlayedAudio.swift | `OnDemandPlays` keeps one `PlayedAudio` for each play. Do not change `PlayedAudio.swift`. |
| Auto-boost decision | extend | Rainbrook/Core/BoostPlan.swift | Add `decideOnDemand` and the skip reason `never`. `decide` and `decideManual` do not change. |
| Override amount | extend | Rainbrook/Core/BoostOverride.swift | Add `onDemandTargets`. `amount(permitted:release:artist:station:defaultAmount:)` does not change. |
| Status texts | extend | Rainbrook/Core/BoostStatusText.swift | Add the text of the skip reason `never`. |
| Daily song record | reuse | Rainbrook/Core/DailySongRecord.swift | `songIdentity(of:)` uses `feedGuid` and `itemGuid` of the payload. |
| On-demand plays | new | Rainbrook/Core/OnDemandPlays.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. `PlayedAudio` counts one play, and no type starts a play, keeps its identifier or gives the boost moment. musicindex-lib has no Swift code. |
| Auto-boost line texts | new | Rainbrook/Core/AutoBoostLine.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. `BoostStatusText` gives the result of a boost, not the line before it. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §Auto-boost of an on-demand item, §The value of an on-demand item, §Payable
  destinations, §Overrides, §The signals, §The limits and §The minimum play time
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/LiveValue.swift`, `Rainbrook/Core/PlayedAudio.swift`,
  `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/BoostOverride.swift`, `Rainbrook/Core/BoostStatusText.swift`,
  `Rainbrook/Core/DailySongRecord.swift`, `Rainbrook/Core/Follows.swift`, `Rainbrook/Core/PlaybackQueue.swift`
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`, `Tests/RainbrookCoreTests/LiveValueTests.swift` if it exists,
  `Tests/RainbrookCoreTests/BoostPlanTests.swift`, `Tests/RainbrookCoreTests/BoostOverrideTests.swift`,
  `Tests/RainbrookCoreTests/PlayedAudioTests.swift`

## Files to change

- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/LiveValue.swift`, `Rainbrook/Core/BoostPlan.swift`,
  `Rainbrook/Core/BoostOverride.swift`, `Rainbrook/Core/BoostStatusText.swift`
- `Rainbrook/Core/OnDemandPlays.swift` (new), `Rainbrook/Core/AutoBoostLine.swift` (new)
- `Tests/RainbrookCoreTests/OnDemandValueTests.swift` (new), `Tests/RainbrookCoreTests/OnDemandPlaysTests.swift`
  (new), `Tests/RainbrookCoreTests/AutoBoostLineTests.swift` (new)
- `Tests/RainbrookCoreTests/BoostPlanTests.swift`, `Tests/RainbrookCoreTests/BoostOverrideTests.swift` and
  `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`: add tests. Do not change the earlier tests.

## Do not touch

- All documents, `project.pbxproj`, each fixture that exists, each app file in `Rainbrook/` outside
  `Rainbrook/Core/`, and each file in `Rainbrook/Core/` that this file does not name.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
// Rainbrook/Core/MusicIndexAPI.swift
// MusicIndexRoute gets this case. Its URL is /v1/feeds/{feed_guid}/tracks/{track_guid}?include=payment_routes.
case trackValue(feedGuid: String, trackGuid: String)

/// Stophammer docs/API.md at e829451, lines 2423 to 2430.
public struct PaymentRouteRow: Decodable, Equatable, Sendable {
    public let recipientName: String?   // recipient_name
    public let routeType: String        // route_type
    public let address: String
    public let customKey: String?       // custom_key
    public let customValue: String?     // custom_value
    public let split: Double?           // a JSON number; any other shape gives nil
    public let fee: Bool?
}
// TrackResponse gets: public let paymentRoutes: [PaymentRouteRow]?   // payment_routes

// Rainbrook/Core/LiveValue.swift
extension LiveValuePayload {
    /// ADR 0036 §The value of an on-demand item items 1, 4 and 5: the payload of one play of a track.
    public static func onDemand(track: TrackResponse, playID: UUID) -> LiveValuePayload?
}

// Rainbrook/Core/OnDemandPlays.swift
/// ADR 0036 §Auto-boost of an on-demand item items 1, 3 and 6 to 9.
public struct OnDemandPlays: Sendable {
    public struct Play: Equatable, Sendable {
        public let id: UUID            // the play identifier
        public let itemID: UUID        // QueueItem.id
        public var audio: PlayedAudio
    }
    public struct Moment: Equatable, Sendable {
        public let playID: UUID
        public let itemID: UUID
        public let playedSeconds: Double
        public let durationSeconds: Double?
    }
    public private(set) var current: Play?
    public init()
    public mutating func start(itemID: UUID, durationSeconds: Double?, at position: Double) -> Moment?
    public mutating func played(to position: Double)
    public mutating func pause()
    public mutating func seek(to position: Double)
    public mutating func leave(ended: Bool) -> Moment?
}

// Rainbrook/Core/BoostPlan.swift
// BoostSkipReason gets: case never(BoostOverrideTarget)
extension BoostPlan {
    public static func decideOnDemand(
        enabled: Bool, amount: AutoBoostAmount, payload: LiveValuePayload?, paidBlocks: Set<String>,
        limit: SpendingLimit, day: String, moment: OnDemandPlays.Moment, minimumPlaySeconds: Int,
        paidSongs: DailySongRecord?
    ) -> BoostDecision
}

// Rainbrook/Core/BoostOverride.swift
extension BoostOverrides {
    /// ADR 0036 §Overrides item 11.
    public static func onDemandTargets(
        feedGuid: String, publisherFeedGuid: String?, followedArtistFeeds: [Follow: [String]]
    ) -> (release: BoostOverrideTarget, artist: BoostOverrideTarget?)
}

// Rainbrook/Core/AutoBoostLine.swift
/// ADR 0036 §The signals items 1 to 4.
public enum AutoBoostLine {
    public static func before(
        enabled: Bool, amount: AutoBoostAmount, hasValue: Bool?, playedSeconds: Double, thresholdSeconds: Double
    ) -> String?
    public static func after(title: String, amountSats: Int, recipients: [String], result: BoostResult) -> String
}
```

If `Follow` is not `Hashable`, use `[(Follow, [String])]` in place of the dictionary, and report it.

## Constraints

### The value

- `LiveValuePayload.onDemand` uses the same checks as a relay destination: `route_type` is the `type`. Move the
  checks of `destination(from:)` into one internal function with typed inputs. `destination(from:)` calls it, and
  `onDemand` calls it. A relay payload decodes as before. A JSON boolean is not a valid split, so a route with no
  number in `split` has no destination.
- The payload has: `title` from the track, `eventGuid` the play identifier, `blockGuid` `play:` followed by the play
  identifier, `feedGuid` and `itemGuid` from `feed_guid` and `track_guid`, `podcastName` from `feed_title` when it is
  not empty, `image` nil, and the payable destinations in route order. It is nil when no route is payable.
- The name of a destination is `recipient_name`. `custom_key` and `custom_value` go to the destination.

### The plays

- `start` with the `itemID` of the current play continues that play (item 3: a restart with Previous is not a boost
  moment). It calls `resume(at:)`. It gives nil.
- `start` with a different `itemID` ends the current play as `leave(ended: false)` does, and gives its moment. Then it
  starts a new play with a new identifier and a count of zero (item 7), and calls `resume(at:)`.
- `pause` keeps the play and its count (item 8). A later `start` with the same `itemID` continues it.
- `seek` adds no time (item 1). `played(to:)` gives the position to `PlayedAudio`.
- `leave(ended: true)` calls `PlayedAudio.ended()` first, so the last step to the end counts. `leave` gives the
  moment and removes the play. A second `leave` gives nil. So a play gives a maximum of one moment (item 7).

### The decision

- `decideOnDemand` applies the rules in this sequence: `disabled`, `outOfScope` (for `.notPermitted`),
  `never(target)`, `noPayload`, `alreadyPaid`, `songPaidToday`, `tooShort`, `overDailyLimit`, `nothingToPay`.
- `alreadyPaid` uses the `blockGuid` of the payload in `paidBlocks`.
- `tooShort`: the threshold is `PlayedAudio.thresholdSeconds(minimumPlaySeconds:)` for the duration of the moment.
  A count less than the threshold skips. The reason is `tooShort(minimumSeconds:)` with the threshold rounded up to a
  whole second.
- The amount is the amount of `.amount(n)`. The split and the limit check are the same as in `decide`. Do not copy
  the code of `decide`. Move the shared steps into one private function if the two need them.
- `BoostStatusText.text(for: .never(target))` gives "No boost. Auto-boost is off for this release." for a release,
  "No boost. Auto-boost is off for this artist." for an artist, and "No boost. Auto-boost is off for this station."
  for a station.

### The targets

- The release target is `.release(feedGuid:)`. The artist target is `.artistPublisher(feedGuid:)` with
  `publisherFeedGuid` when it is not empty. Else it is `.artistName(key:)` of the first follow of the kind
  `.artistName` whose feeds contain `feedGuid`, in the sorted order of the follow keys. Else it is nil.

### The texts

`AutoBoostLine.before` gives these texts. `N` is the amount. `M:SS` is the time that remains, rounded up to a whole
second.

| Condition | Text |
| --- | --- |
| `enabled` is false | "Auto-boost is off" |
| `.notPermitted` | nil |
| `.never` of a release, an artist or a station | "Auto-boost is off for this release", "... for this artist", "... for this station" |
| `hasValue` is nil (the value loads) | nil |
| `hasValue` is false | "No auto-boost. This track has no recipient." |
| The count is less than the threshold | "N sats when this song ends, after M:SS more" |
| Else | "N sats when this song ends" |

`AutoBoostLine.after` gives "TITLE, N sats to NAMES. STATUS". NAMES are the recipient names joined with ", ".
STATUS is `BoostStatusText.text(for: result)`. With no recipient name, it gives "TITLE, N sats. STATUS".

### Code

- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Each new test names its ADR item in a comment.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests`: the URL of `.trackValue` has the path of the track and `include=payment_routes`. The fixture
   `track-payment-routes.json` decodes, and its one route has `route_type` `node`, the split 100 and `fee` false.
2. `OnDemandValueTests`: the payload of the fixture has one keysend destination, the block `play:` with the play
   identifier, the feed GUID and the track GUID. A route with `lnaddress` and a reserved host, a route with a bad
   pubkey and a route with no number in `split` give no destination. A track with no payable route gives nil.
3. `OnDemandValueTests`: a relay payload decodes to the same destinations as before the change (one existing relay
   case, compared field by field).
4. `OnDemandPlaysTests`: a seek adds no time. A `start` of the same item continues the count. A `start` of a
   different item gives the moment of the earlier play and starts from zero. A pause keeps the count. `leave(ended:
   true)` counts the last step to the end. A second `leave` gives nil.
5. `OnDemandPlaysTests`: a song of 45 s that plays to its end reaches the threshold with the default of 60 s
   (ADR 0036 §Acceptance criteria).
6. `BoostPlanTests`: `decideOnDemand` follows the sequence of "The decision". `never` gives no payment. The daily
   limit stops an auto-boost with an override amount. A second decision with the same block in `paidBlocks` gives
   `alreadyPaid`. **Once per song each day** stops a second play of the same track on the same day.
7. `BoostOverrideTests`: `onDemandTargets` gives the publisher target, then the followed `name` target, then nil.
8. `AutoBoostLineTests`: each row of "The texts" has a test, also "0:26 more" for 26 s, and the text of `after` with
   and with no recipient name.
9. `swift test --build-system native` passes. Each earlier test passes with no change.
10. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None. This task changes no screen.

## Escalation

Stop and report, with no further change, in these conditions:

- The shared destination checks change the result of an earlier relay test.
- `PlayedAudio` needs a change for a rule of "The plays".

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
