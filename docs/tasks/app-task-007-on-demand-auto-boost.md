# App task 007: The auto-boost of an on-demand track, the override sheet and the auto-boost line

- Decision: [ADR 0036](../archive/adr/0036-boosts.md) §Auto-boost of an on-demand item, §The value of an on-demand item
  items 1, 4 and 5, §Where auto-boost applies group 4, §Overrides items 3, 5, 6, 9 and 11, §The signals, §The limits,
  §The history and §The shared interface rules.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 5, step B.
- Depends on: boost task 003 (`docs/tasks/boost-task-003-on-demand-value.md` in commit `4873cdc`), committed. No other task runs at the same time.
- Operator choice by the main session, 2026-12-04: `RadioPlayer` keeps one `OnDemandPlays` and sends each boost
  moment with its `QueueItem`. `TrackInfoModel` gives each moment to `BoostModel`. So the player owns the play
  events, and `BoostModel` owns the decision and the payment.
- Operator choice by the main session, 2026-12-04: `BoostModel` reads the value of a play when the play starts. So
  the line can say before the boost moment if an auto-boost can occur.
- Operator choice by the main session, 2026-12-04: a station track also uses the overrides. Its release target is
  the `feedGuid` of the payload, and its station target is the selected station. It has no artist target, because
  the app does not read the artist of a station release now (ADR 0036 §Overrides item 5).
- Operator choice by the main session, 2026-12-04: the page button that opens the override sheet is **Auto-boost**.
  The glossary has the row "Auto-boost".
- Operator choice by the main session, 2026-12-04: the line shows only while a track of the queue is the source. The
  line of a station track waits for a later task.
- Operator choice by the main session, 2026-12-04, at the review: The model of the boost uses only the texts of
  `BoostStatusText`, so the review removed four texts that the run added. An override gives no status while
  auto-boost is off. A failed feed read is not kept in memory. The review added again the comments that the run removed.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

A track of an album or a playlist gets an auto-boost at its boost moment, with the amount of its override. The player
shows the auto-boost line before and after the boost. A tap on the line opens the override sheet. A release page and
an artist page have **Auto-boost**, which opens the same sheet. The Auto-boost screen lists each override.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Plays and boost moments | reuse | Rainbrook/Core/OnDemandPlays.swift | `RadioPlayer` keeps one value. Do not change this file. |
| Value of a track | reuse | Rainbrook/Core/LiveValue.swift | `LiveValuePayload.onDemand(track:playID:)`. Do not change this file. |
| On-demand decision | reuse | Rainbrook/Core/BoostPlan.swift | `BoostPlan.decideOnDemand`. Do not change this file. |
| Overrides and targets | reuse | Rainbrook/Core/BoostOverride.swift | `BoostOverrides`, `amount(...)` and `onDemandTargets`. Do not change this file. |
| Line texts | reuse | Rainbrook/Core/AutoBoostLine.swift | `before` and `after`. Do not change this file. |
| musicindex client | reuse | Rainbrook/FollowsModel.swift | Use `FollowsModel.client`. Do not make a second `MusicIndexClient`. |
| Player of a track | extend | Rainbrook/RadioPlayer.swift | Add the play events and the moments. |
| Boost model | extend | Rainbrook/BoostModel.swift | Add the on-demand value, the decision, the payment and the line. Use the payment path of the station auto-boost. Do not make a copy of it. |
| Track info model | extend | Rainbrook/TrackInfoModel.swift | Give each moment and each play start to `BoostModel`. |
| Player screen | extend | Rainbrook/PlayerView.swift | Show the two lines. A tap opens the override sheet. |
| Auto-boost screen | extend | Rainbrook/AutoBoostSettingsView.swift | Add the group **Overrides**. |
| Pages | extend | Rainbrook/BrowserPages.swift | Add **Auto-boost** to a release page and an artist page. |
| Root view | extend | Rainbrook/RootView.swift | Give `follows.client` and the followed feeds to `BoostModel`. |
| Override sheet | new | Rainbrook/BoostOverrideSheet.swift | Searched Rainbrook/ and ~/build/musicindex-lib on 2026-12-04. `BoostSheet` sends a manual boost and has no override choice. musicindex-lib has no Swift code. |

## Files to read

- `docs/adr/0036-boosts.md` §Auto-boost of an on-demand item, §Overrides, §The signals, §The limits and §The shared
  interface rules
- `Rainbrook/Core/OnDemandPlays.swift`, `Rainbrook/Core/PlayedAudio.swift`, `Rainbrook/Core/BoostPlan.swift`,
  `Rainbrook/Core/BoostOverride.swift`, `Rainbrook/Core/AutoBoostLine.swift`, `Rainbrook/Core/LiveValue.swift`
  (`onDemand` only), `Rainbrook/Core/MusicIndexAPI.swift` (`trackValue`, `feed`, `FeedResponse`), `Rainbrook/Core/Follows.swift`
- `Rainbrook/RadioPlayer.swift`, `Rainbrook/BoostModel.swift`, `Rainbrook/TrackInfoModel.swift`,
  `Rainbrook/PlayerView.swift`, `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/BrowserPages.swift`,
  `Rainbrook/RootView.swift`, `Rainbrook/FollowsModel.swift`, `Rainbrook/BoostSheet.swift`
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/RadioPlayer.swift`, `Rainbrook/BoostModel.swift`, `Rainbrook/TrackInfoModel.swift`,
  `Rainbrook/PlayerView.swift`, `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/BrowserPages.swift`,
  `Rainbrook/RootView.swift`
- `Rainbrook/BoostOverrideSheet.swift` (new)

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/`, each test file, `QueueView.swift`,
  `SearchView.swift`, `LiveView.swift`, `LibraryView.swift` and `SettingsView.swift`.

## Constraints

### The play events in `RadioPlayer`

- `RadioPlayer` keeps `@Published private(set) var plays = OnDemandPlays()`. It sends each moment with the
  `QueueItem` of that play through `let boostMoments = PassthroughSubject<(OnDemandPlays.Moment, QueueItem), Never>()`.
  Keep the `QueueItem` of the current play, because the queue can remove it.
- When a track starts to play, or plays again after a pause: `plays.start(itemID:durationSeconds:at:)` with the
  position. If it gives a moment, send it.
- While a track plays: `plays.played(to:)` with each position read. The count must continue while the phone is
  locked. If the position read does not run while the phone is locked, use `addPeriodicTimeObserver` of 1 s for a
  track, and report it.
- A pause, a stop, a station start and a live item start: `plays.pause()` (ADR 0036 item 8).
- `seekTrack(to:)` and a seek from the lock screen: `plays.seek(to:)` (item 1). A restart with Previous is a seek.
- The end of a track (`didPlayToEndTimeNotification`): `plays.leave(ended: true)` and send the moment, before
  `nextTrack()` (item 3).
- Next, Previous to a different item, a tap on a different item, and **Next** at the last item:
  `plays.leave(ended: false)` and send the moment, before the next item starts (item 3).

### The value and the decision in `BoostModel`

- `BoostModel` gets `var musicIndex: MusicIndexClient?` and
  `var followedArtistFeeds: @MainActor () -> [Follow: [String]] = { [:] }`. `RootView` sets the two in its `.task`.
- When a play starts, `BoostModel` reads `.trackValue` and `.feed(guid:)` once for that play with `musicIndex`. It
  keeps the payload of `LiveValuePayload.onDemand(track:playID:)` and the targets of
  `BoostOverrides.onDemandTargets`. It keeps the feed answer of each feed GUID in memory for the session, so a second
  track of one release reads no feed again. A failed read gives no payload, and the line says that the track has no
  recipient. The read runs off the main actor, and it never blocks playback.
- At a moment: `BoostPlan.decideOnDemand` with `BoostSettings().isEnabled`, the amount of
  `BoostOverrides().amount(permitted: true, release:, artist:, station: nil, defaultAmount:)`, the payload of that
  play, `paidBlocks`, the limit with `reservedSats`, the day, the moment, **Minimum play time**, and the daily song
  record when **Once per song each day** is on.
- A `.pay` decision uses the same steps as the station auto-boost: the block and the song go into the records before
  the first part, `reservedSats`, `pay(...)`, the status and the history entry with the `auto` kind. Move the shared
  steps into one private function. A skip sets the status and adds no record (ADR 0036 §The limits).
- `addHistoryEntry` gets the title and the artist of the `QueueItem` for an on-demand boost. Change its parameters
  if necessary. Do not make a second function.
- The station auto-boost uses `BoostOverrides().amount(permitted: completed.inScope, release:, artist: nil,
  station:, defaultAmount:)`. The release is the `feedGuid` of the payload of the completed track, and the station is
  `StationStore().selected?.id`. A `.never` result skips with the reason `.never`, and a `.notPermitted` result skips
  with `.outOfScope`, as before.
- `BoostModel` publishes `@Published private(set) var autoBoostResultLine: String?`. After each on-demand auto-boost,
  it is `AutoBoostLine.after(title:amountSats:recipients:result:)`. A skip at the boost moment sets it to the
  `BoostStatusText` of the reason with the title first, for example "TITLE. No boost. The track played for less than
  60 seconds." The text stays until the next result (ADR 0036 §The signals item 3).
- `BoostModel` gives the text before the boost with `func autoBoostLine(for play: OnDemandPlays.Play?) -> String?`. It
  uses `AutoBoostLine.before` with the settings, the override amount, `hasValue` (nil while the read runs), the count
  of the play and `PlayedAudio.thresholdSeconds(minimumPlaySeconds:)`.

### The player screen

- While `player.transport.source` is `.track`, the player shows the text before the boost under the track lines, and
  `autoBoostResultLine` under it. Each line is a button with a touch target of 44 points. A tap opens the override
  sheet with the targets of the current play.
- The text before the boost changes each second with the count. Color is never the only sign of a result
  (musicindex ADR 0068 R-STATUS-1). Show no toast (musicindex ADR 0026 R-NOTICE-1).

### The override sheet

- `BoostOverrideSheet` gets a list of targets, each with a name to show. With two targets, a picker selects the
  target. The names are the release title and the artist name.
- The choices are **Use the default**, **A different amount** and **Never auto-boost** (ADR 0036 §Overrides item 1).
  **A different amount** shows a whole number field from 1 to 100,000. **Save** is not possible while the amount is
  not in that range (item 7). **Save** calls `BoostOverrides().set(_:for:name:)`, and **Use the default** gives nil.
- The sheet shows the current choice of the selected target.
- **Save** is the only filled button. Buttons have title case, and rows have sentence case. Each row and each button
  has a touch target of 44 points.

### The pages and the Auto-boost screen

- A release page has **Auto-boost** with the target `.release(feedGuid:)`. An artist page has **Auto-boost** with
  `.artistName(key:)` or `.artistPublisher(feedGuid:)`. Each opens the override sheet with that one target.
- The Auto-boost screen has the group **Overrides** after **Limit**. It has one row for each override, with its name
  and its amount in sats or "Off". A tap opens the sheet of that target. With no override, the group is not shown.

### Code

- Swift 6 language mode with strict concurrency. No blocking work on the main actor.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `swift test --build-system native` passes. Each earlier test passes with no change.
2. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.
3. The main session checks these items with `grep` and `git diff`:
   - The app has one `MusicIndexClient(`.
   - `BoostModel.swift` has two `await pay(`: one auto-boost function and the manual boost.
   - `Rainbrook/Core/` has no change.

### Visual

A person must examine these items on an iPhone. Report each item as open.

1. With **Auto-boost** on, an album track that plays to its end gives one auto-boost. The wallet shows the payment,
   and **Boost history** shows the entry with the title of the track.
2. Before the threshold, the line shows the amount and the time that remains, and the time goes down. After the
   threshold, it shows "N sats when this song ends". After the track, the second line shows the result.
3. A track that plays for 20 seconds, then **Next**, gives no auto-boost, and the line says why.
4. A pause, a station and a seek do not start an auto-boost. A seek forward adds no time to the count.
5. An override of **Never auto-boost** for an artist stops the auto-boost of a track of that artist, and the line says
   why. A manual boost still works.
6. An override of **A different amount** on a release pays that amount. The Auto-boost screen lists the override.
7. An auto-boost occurs while the iPhone is locked.
8. VoiceOver reads the two lines and the choices of the sheet. Each row and each button has a touch target of 44
   points.

## Escalation

Stop and report, with no further change, in these conditions:

- A rule needs a change in `Rainbrook/Core/`.
- The shared payment steps of the two auto-boost paths cannot be one function.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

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
