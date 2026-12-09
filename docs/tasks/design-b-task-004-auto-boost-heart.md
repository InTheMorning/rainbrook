# Design B task 004: The auto-boost heart

- Decision: [ADR 0047](../adr/0047-boosts.md) §The signals items 1 to 12, §Open Points and §Acceptance criteria.
  ADR 0040 item 39 and ADR 0035 §The player screen item 8 now give the heart, not the auto-boost line.
- Source: `~/build/musicindex-research/research_notes/ui-design/design-b/README.md` item P-8 and §Auto-boost. The
  board N1 is in `.../design-b/boards/`. The yellow labels on a board are change marks. Do not draw them.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file. A new file in `Rainbrook/Core/` needs no change of that file.
- The main session changes ADR 0047 and `AGENTS.md`. Do not change those files.
- A delegate does not commit. Leave the change in the working tree and report it.
- Write each comment and the report in STE (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).

## Operator choices

Each choice is selected by Rainbrook on 2026-12-09 (ADR 0047 §Open Points).

- The heart of a station track has no fill and no amount in this packet. The app does not give the play time of a
  station candidate to the screen yet. The scope of a station candidate is known only at its start.
- The mini player keeps its heart with no fill and no amount.
- The red mark is a small `exclamationmark.circle.fill` at the top right corner of the heart, in `Color.danger`.
- Operator choice, 2026-12-09: the bolt changes its colour at the fill line. It is in the button colour in the empty
  part, and in the background colour in the filled part. Before this change, the bolt was not visible in the filled
  part. ADR 0047 §The signals does not give the look of the bolt.

## Goal

On the player screen, an on-demand play shows the auto-boost on the **Boost** heart. The heart fills from the bottom
during the minimum play time and stays full until the boost moment. It pulses one time at the send. The amount shows
below the heart. The player shows no auto-boost line. The boost sheet keeps its **Auto-boost** section.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Auto-boost line | reuse | Rainbrook/Core/AutoBoostLine.swift | `before` gives the reason text when no auto-boost can occur. |
| Auto-boost amount | reuse | Rainbrook/Core/BoostOverride.swift | `AutoBoostAmount` gives the amount or the reason. |
| Played audio | reuse | Rainbrook/Core/PlayedAudio.swift | `playedSeconds` and `thresholdSeconds(minimumPlaySeconds:)` give the fill part. |
| Boost result | reuse | Rainbrook/Core/BoostPayer.swift | `BoostResult` tells if each part failed. |
| Heart model | new | Rainbrook/Core/AutoBoostHeart.swift | Searched Rainbrook/Core, Rainbrook/PlayerView.swift, Rainbrook/RootView.swift and ~/build/musicindex-lib. No model gives the fill part, the mark or the VoiceOver value. |
| Boost model | extend | Rainbrook/BoostModel.swift | It gives the heart of the current play, the send count and the mark. |
| Player view | extend | Rainbrook/PlayerView.swift | The **Boost** button draws the heart. The auto-boost lines go away. |

## Files to read

- ADR 0047 §Auto-boost of an on-demand item, §The signals, §The minimum play time, §Open Points and
  §Acceptance criteria.
- `Rainbrook/Core/AutoBoostLine.swift`, `Rainbrook/Core/BoostOverride.swift` near line 82,
  `Rainbrook/Core/PlayedAudio.swift`, `Rainbrook/Core/OnDemandPlays.swift`, `Rainbrook/Core/BoostPayer.swift`
  lines 1 to 50 and `Rainbrook/Core/BoostStatusText.swift`.
- `Rainbrook/BoostModel.swift`: `selectedPlay`, `startOnDemandPlay`, `onDemandMoment`, `autoBoostLine(for:)`,
  `completeAutoBoost` and `payAutoBoost`.
- `Rainbrook/PlayerView.swift` lines 140 to 345, `Rainbrook/BoostSheet.swift` and `Rainbrook/BoostSheetSections.swift`.
- `Tests/RainbrookCoreTests/AutoBoostLineTests.swift` for the test style.

## Steps

1. Add `Rainbrook/Core/AutoBoostHeart.swift` with a value type `AutoBoostHeart` (Equatable, Sendable):
   - `fill: Double`, from 0 to 1. `amount: Int?`. `accessibilityValue: String?`.
   - `static let none`: fill 0, no amount, no value.
   - `static func make(enabled: Bool, amount: AutoBoostAmount, hasValue: Bool?, playedSeconds: Double,
     thresholdSeconds: Double, reduceMotion: Bool) -> AutoBoostHeart`.
   - An auto-boost can occur only when `enabled`, `amount` is `.amount(sats)` and `hasValue == true`. Then the fill
     is `playedSeconds / thresholdSeconds`, limited to 0...1. A threshold of 0 or less gives the fill 1. The amount
     is `sats`.
   - With `reduceMotion`, the fill is rounded down to a multiple of 0.25. A fill of 1 stays 1.
   - The VoiceOver value, with `remaining = (thresholdSeconds - playedSeconds).rounded(.up)`:
     - Before the threshold: "Auto-boost sends 100 sats when this song ends, after 36 more seconds." Use "1 more
       second" for 1.
     - At or after the threshold: "Auto-boost sends 100 sats when this song ends."
   - When no auto-boost can occur: fill 0 and no amount. The VoiceOver value is the text of
     `AutoBoostLine.before` for the same inputs (for example "Auto-boost is off for this release"), or nil when that
     function gives nil.
2. In the same file, add a value type `AutoBoostHeartMark` (Equatable, Sendable) for §The signals item 5:
   - `mutating func record(failed: Bool, currentPlayID: UUID?)`. A result sets the mark to `failed` and keeps the
     play ID that was current when the result came. So a new result also clears the mark.
   - `func isShown(currentPlayID: UUID?) -> Bool`: true only when the last result failed and the current play ID is
     the kept ID. So the mark goes away when the next play starts.
   - A result failed when `paidParts == 0 && unknownParts == 0`, or when a part failed
     (`totalParts > paidParts + unknownParts`). Add `static func failed(_ result: BoostResult) -> Bool`. A boost with
     no wallet also failed.
3. In `Rainbrook/BoostModel.swift`:
   - Keep the ID of the current play from `selectedPlay` (nil when no play is current).
   - Add `func autoBoostHeart(for play: OnDemandPlays.Play?, reduceMotion: Bool) -> AutoBoostHeart`, with the same
     inputs as `autoBoostLine(for:)`. A nil play gives `.none`.
   - Add `@Published private(set) var autoBoostSends = 0`. Add 1 when an on-demand auto-boost starts its payment
     (the `.pay` case of `completeAutoBoost` with `onDemand`).
   - Add `@Published private(set) var heartMark = AutoBoostHeartMark()`. In `payAutoBoost`, for an on-demand boost,
     record each result with the current play ID. A skip is not a result for the mark.
   - Add `var heartMarkShown: Bool` that gives `heartMark.isShown(currentPlayID:)` for the kept current play ID.
4. In `Rainbrook/PlayerView.swift`:
   - Remove `autoBoostLines` and `autoBoostButton(_:)` and their use. Delete each state value and function that no
     other code uses after that removal. Keep the override sheet if the boost sheet or other code still opens it.
   - Read `@Environment(\.accessibilityReduceMotion)`.
   - For a `.track` source, the **Boost** button label draws the heart of step 3. For each other source, use
     `.none` and no mark.
   - The label: the `bolt.heart` symbol, with `bolt.heart.fill` over it, masked to the bottom part of the height
     that the fill gives. Below the symbol, the amount as a number with no unit, in `.caption` with
     `monospacedDigit()`. Keep the frame of 60 by 60 points for the symbol. The amount is under it, in the button.
   - The mark of the operator choices when `heartMarkShown` is true.
   - `.symbolEffect(.bounce, value: autoBoostSends)` on the symbol when Reduce Motion is off. No pulse when it is on.
   - Keep the label "Boost", the identifier `boostButton` and the disabled rule. Set `.accessibilityValue` to the
     heart value when it is not nil.
   - Do not animate the fill with a long animation. The fill follows the play time.
5. Make sure that the **Auto-boost** section of the boost sheet still shows the auto-boost line and the newest
   result (§The signals items 9, 10 and 12). If it shows them now, do not change it.
6. Add the tests of the mechanical criteria in `Tests/RainbrookCoreTests/AutoBoostHeartTests.swift`.

## Acceptance criteria

### Mechanical

Each criterion is proved by a test in `AutoBoostHeartTests`, except the last two.

- The fill part goes from 0 to 1 with the play time: 0 s gives 0, 30 s of 60 s gives 0.5, 60 s and 90 s give 1. A
  threshold of 0 gives 1.
- The amount is the sats of `.amount(sats)`. The override amount and the default amount both show.
- The VoiceOver value is the text of §The signals item 7 before and after the threshold, and the reason text when no
  auto-boost can occur.
- With **Auto-boost** off, with `.never`, with `.notPermitted`, with `hasValue` nil and with `hasValue` false, the
  heart has fill 0 and no amount.
- With Reduce Motion, each fill is a multiple of 0.25: 0.2 gives 0, 0.3 gives 0.25, 0.99 gives 0.75, 1 gives 1.
- The mark: a failed result shows the mark for the same play. A new play clears it. A later result that did not
  fail clears it. A result with all parts paid gives no mark. A result with one failed part of two gives the mark.
- A full heart does not send, and the send gives no fill: this is a test of the model plus the existing boost moment
  rule. The main session examines `BoostModel` and the visual check, because `BoostModel` uses UIKit.
- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

The main session does these checks on the simulator, in dark and in light. A person examines them after.

- Board N1: on an album track, the heart fills during the minimum play time and shows the amount below it.
- At the end of the track, the heart pulses and becomes empty. The next track fills from 0.
- A failed auto-boost shows the red mark on the heart, and the boost sheet tells what failed.
- With Reduce Motion on, the heart fills in steps and does not pulse.
- With **Never auto-boost** for the release, the heart has no fill and no amount.
- The player shows no auto-boost line.

## Checks

- `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`
- `swift test --filter AutoBoostHeartTests`

## Review corrections

The review of the first change found these defects. The main session corrected them.

1. The fill symbol did not get the font of the outline, so a smaller heart showed inside the outline. The font now
   applies to the two symbols.
2. The result of a retry did not change the mark. The result of a retry of an auto-boost is now the next result.
3. The mark went away when the queue ended. The mark now stays until a different play starts or the next result.
4. The pulse occurred also when no wallet was connected. The pulse now occurs only when the payment starts.
5. The agent visual check found that the mark did not show. With no wallet, the result came before the next play
   started, and the start of that play cleared the mark. The mark now keeps the boosted play. The first play after
   it shows the mark, and the play after that one clears it.
6. The agent visual check found that the controls moved up by 7 points when the amount showed. The amount line now
   keeps its space with no amount.

## Status

- Open: the heart does not know if a wallet is connected. With no wallet, the heart fills and shows the amount.
  At the boost moment, the payment does not start, and the red mark shows with the text "no wallet" in the boost
  sheet. The wallet state comes from the keychain with an async call, so the heart model cannot read it now.
- Done: the agent visual checks on build `d97bf99`. The
  [packet 4 review](../reviews/2026-12-09-design-b-packet-4.md) gives the results and the limits.
- Open: the pulse and a real send, because the simulator cannot connect a wallet.
- Open: the human visual checks.
