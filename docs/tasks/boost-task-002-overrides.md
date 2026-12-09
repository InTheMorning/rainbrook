# Boost task 002: The overrides of a release, an artist and a station in Core

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Overrides items 1 to 3 and 5 to 10, §Where auto-boost applies and
  §The limits.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 3. The episode and the show are
  not targets in this phase (plan §Non-goals). §Overrides item 4 waits for the later plan.
- Operator choice by the main session, 2026-12-04: an artist target uses the key of a follow (ADR 0037 §Follows
  item 3). An artist with a `name` row has no feed GUID, so ADR 0036 §Overrides item 10 cannot store it by a feed
  GUID. The main session changes ADR 0036 §Overrides item 10 in the commit of this task.
- Depends on: [boost task 001](boost-task-001-played-audio.md). Browser task 004 and app task 001 can run at the same
  time. The three tasks change different files.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`Rainbrook/Core/` gets these parts:

- an override value with a target, a name to show and a choice
- a store that keeps the overrides in `UserDefaults`
- the rule that selects the amount of an auto-boost from the switch, the overrides and the **Boost amount**

No screen changes in this task. App task 007 adds the override sheet, the rows of the Auto-boost screen and the
auto-boost line, and gives the amount to `BoostPlan`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Boost settings in `UserDefaults` | reuse | Rainbrook/Core/BoostSettings.swift | Use `BoostSettings.amountRange` and `amountSats`. Do not change `BoostSettings.swift`. |
| Auto-boost decision and daily limit | reuse | Rainbrook/Core/BoostPlan.swift | `BoostPlan.decide` takes the amount that the new rule gives. Do not change `BoostPlan.swift`. |
| Artist key | reuse | Rainbrook/Core/Follows.swift | The artist target uses the same keys as `Follow.Kind.artistName` and `Follow.Kind.artistPublisher`. Do not change `Follows.swift`. |
| Station identifier | reuse | Rainbrook/Core/Station.swift | A station target uses `Station.id`. |
| Overrides, their store and the amount rule | new | Rainbrook/Core/BoostOverride.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type keeps an amount for one target. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §Where auto-boost applies, §Overrides, §The limits and §Acceptance criteria
- `docs/adr/0037-the-musicindex-browser.md` §Follows item 3
- `Rainbrook/Core/BoostSettings.swift`, `Rainbrook/Core/BoostPlan.swift`, `Rainbrook/Core/Follows.swift`,
  `Rainbrook/Core/Station.swift`
- `Tests/RainbrookCoreTests/BoostSettingsTests.swift`, `Tests/RainbrookCoreTests/BoostPlanTests.swift`

## Files to change

- `Rainbrook/Core/BoostOverride.swift` (new)
- `Tests/RainbrookCoreTests/BoostOverrideTests.swift` (new)
- `Tests/RainbrookCoreTests/BoostPlanTests.swift`: add one test. Do not change the other tests.

## Do not touch

- All documents, `project.pbxproj`, each app file in `Rainbrook/` outside `Rainbrook/Core/`, and each other file in
  `Rainbrook/Core/`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0036 §Overrides item 2. The episode and the show wait for a later plan.
public enum BoostOverrideTarget: Codable, Hashable, Sendable {
    /// The `feed_guid` of the release.
    case release(feedGuid: String)
    /// An artist with a `name` row. The key is the `artist_key` (ADR 0037 §Follows item 3).
    case artistName(key: String)
    /// An artist with a `publisher` row. The key is the `feed_guid` of the publisher feed.
    case artistPublisher(feedGuid: String)
    /// `Station.id`.
    case station(id: UUID)
}

/// ADR 0036 §Overrides item 1. **Use the default** is no override.
public enum BoostOverrideChoice: Codable, Equatable, Sendable {
    case amount(Int)
    case never
}

public struct BoostOverride: Codable, Equatable, Sendable {
    public let target: BoostOverrideTarget
    /// The name that the Auto-boost screen shows.
    public let name: String
    public let choice: BoostOverrideChoice
    public init(target: BoostOverrideTarget, name: String, choice: BoostOverrideChoice)
}

/// ADR 0036 §Overrides item 10: the overrides in `UserDefaults`.
public struct BoostOverrides {
    public init(defaults: UserDefaults = .standard)
    /// The overrides in the sequence that the listener set them. A bad stored value gives an empty list.
    public var all: [BoostOverride] { get }
    public func choice(for target: BoostOverrideTarget) -> BoostOverrideChoice?
    /// Sets the choice of a target. Nil is **Use the default** and removes the override.
    /// A change of an existing target keeps its position. Returns false, with no change, for an amount that is not
    /// in `BoostSettings.amountRange`.
    @discardableResult
    public func set(_ choice: BoostOverrideChoice?, for target: BoostOverrideTarget, name: String) -> Bool
}

/// The result of ADR 0036 §Overrides item 3.
public enum AutoBoostAmount: Equatable, Sendable {
    /// Pay this amount.
    case amount(Int)
    /// The switch of §Where auto-boost applies does not permit the item.
    case notPermitted
    /// **Never auto-boost** applies. The target is the target of that override.
    case never(BoostOverrideTarget)
}

extension BoostOverrides {
    /// ADR 0036 §Overrides item 3. The caller gives nil for a target that it does not know.
    public func amount(
        permitted: Bool,
        release: BoostOverrideTarget?,
        artist: BoostOverrideTarget?,
        station: BoostOverrideTarget?,
        defaultAmount: Int
    ) -> AutoBoostAmount
}
```

## Constraints

- `amount` first checks `permitted`. When it is false, the result is `.notPermitted`, also when an override exists.
- Then `amount` uses the first target in this sequence that has an override: `release`, `artist`, `station`. An
  override `.amount(n)` gives `.amount(n)`. An override `.never` gives `.never(target)`. With no override, the result
  is `.amount(defaultAmount)`.
- A target in the wrong position does not count. For example, a `.station` value in `release` has no effect.
  `amount` checks the case of each parameter. `release` takes only `.release`. `artist` takes only `.artistName` or
  `.artistPublisher`. `station` takes only `.station`.
- The `UserDefaults` key is `rainbrook.autoBoost.overrides`. The value is the JSON data of `[BoostOverride]`. Do not
  use a different key for each target.
- When the store reads an `.amount(n)` with `n` out of `BoostSettings.amountRange`, it drops that override
  (ADR 0036 §Overrides item 7).
- The store keeps no copy in memory. Each read reads `UserDefaults`, as `BoostSettings` does.
- The overrides have no effect on a manual boost (ADR 0036 §Overrides item 6). No manual type reads
  `BoostOverrides`.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0036 and the item.
- The tests use `UserDefaults(suiteName:)` with a new name for each test, as `BoostSettingsTests` does.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BoostOverrideTests`: the sequence of ADR 0036 §Overrides item 3. With overrides on all three targets, the
   release wins. With no release override, the artist wins. With only a station override, the station wins. With
   none, the result is the default amount. Check both artist kinds.
2. `BoostOverrideTests`: with `permitted` false, a chapter song on a station with a release override of
   `.amount(500)` gives `.notPermitted`. This is the case of **Stations and live items** off.
3. `BoostOverrideTests`: `.never` on the artist gives `.never(artist)`, also when the station has an amount. After
   it, `BoostSettings(defaults:).amountSats` gives the same value as before, so the start amount of a manual boost
   does not change.
4. `BoostOverrideTests`: `set` with nil removes the override. `set` of an amount of 0 or 100001 returns false and
   changes nothing. A second store with the same `UserDefaults` reads the same list in the same sequence. A change
   of an existing target keeps its position.
5. `BoostOverrideTests`: a stored list with an amount out of range drops that override and keeps the others. Bad
   data gives an empty list.
6. `BoostPlanTests`: a new test gives `BoostPlan.decide` an amount from `.amount(n)` of an override, with a daily
   limit below `n`. The decision does not pay. This is the criterion "the daily limit stops an auto-boost with an
   override amount" of ADR 0036 §Acceptance criteria.
7. `swift test --build-system native` passes.
8. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

None in this task.

## Escalation

Stop and report, with no further change, in these conditions:

- A test needs a change of `BoostPlan`, `BoostSettings` or `Follows.swift`.
- `BoostPlan.decide` cannot show the daily limit with an override amount.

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
