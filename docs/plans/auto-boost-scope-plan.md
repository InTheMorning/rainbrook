# Auto-boost scope: phase plan

- Status: implemented, 2026-12-03. The visual checks of task 002 are open.
- Decision: this plan does not make rules. [ADR 0036](../archive/adr/0036-boosts.md) §Settings, §Where auto-boost applies
  and §The limits own them. [ADR 0038](../adr/0038-socket-io-timing-and-auto-boost.md) rules 8 to 11 own the live
  show blocks.
- Review: [auto-boost scope review checklist](../reviews/auto-boost-scope-review-checklist.md).

## Goal

The listener can stop the auto-boost of each station and live item with one switch. The listener can limit each song
to one auto-boost in one day. The Auto-boost screen of ADR 0036 holds these switches, and ADR 0038 rule 10 takes
effect.

## Non-goals

- No on-demand source. ADR 0034, ADR 0035 and ADR 0037 have no code yet. The
  [browser and queue plan](browser-and-queue-phase-plan.md) adds them.
- No override. The overrides need the pages of ADR 0037 and the player line of ADR 0036 §The signals.
- No change to the trigger rules, the pairing or the payment.

## Assumptions

- A station payload gives `feedGuid` and `itemGuid` for a song. A payload with no `itemGuid` has no song identity,
  and only the block record applies to it (ADR 0036 §Where auto-boost applies group 1).
- The Socket.IO path gives each key to `BoostModel.icyText` (`TrackInfoModel.swift:545`). So the scope value that
  the trigger keeps covers ADR 0038 rule 8 with no change to `TrackInfoModel`.

## Affected modules

| Module | Change |
| --- | --- |
| `RainbrookCore` | Task 001: `BoostSettings`, `StreamSettingsDraft`, `BoostTrigger`, `BoostPlan`, `BoostStatusText`, and the new `DailySongRecord`. |
| App target | Task 002: `BoostModel`, `SettingsView`, `WalletSettingsView`, and the new `AutoBoostSettingsView`. |
| Documents | The main session: the status of ADR 0036 and ADR 0038, the ADR index and `AGENTS.md`, in the commit of task 002. |

## Sequence

| Task | Wave | Delegate | Depends on |
| --- | --- | --- | --- |
| 001: Scope switches and daily song record in Core (`docs/tasks/auto-boost-scope-task-001-core.md` in commit `4873cdc`) | 1 | ChatGPT `gpt-6-luna`, medium | none |
| 002: The Auto-boost screen and the wiring (`docs/tasks/auto-boost-scope-task-002-screen.md` in commit `4873cdc`) | 2 | ChatGPT `gpt-6-luna`, medium | 001 committed |

The main session reviews each diff, runs `scripts/check.sh` and commits each task.

## The rows of this phase

The Auto-boost screen of this phase has these sections and rows. Each word comes from ADR 0036 §Where auto-boost
applies or ADR 0038 rule 9.

1. **Auto-boost**: **Auto-boost**, **Boost amount**, **Minimum play time** and **Once per song each day**.
2. **Where it applies**: **Stations and live items**, then the group **Live show blocks** with **Songs**,
   **Chapters**, **Show** and **Other blocks**. The group is disabled while **Stations and live items** is off.
3. **Limit**: **Daily limit**, and one row with the sats sent today.

These rows are not in this phase: **Songs in podcast episodes**, **Episodes without songs** and **Overrides**. In
this phase, the app plays no episode and has no override, so a switch for them has no effect. A switch with no effect tells the
listener something that is not true. The settings store keeps **Episodes without songs** with its default, so the
model gives each default of ADR 0036.

Open point: ADR 0036 §Where auto-boost applies lists four groups on the screen. This plan shows three until an
on-demand source exists. The operator can ask for the other rows now. The ADR then needs no change.

## API implications

- Three new `UserDefaults` keys: `rainbrook.autoBoost.stationsAndLiveItems`, `.oncePerSongEachDay` and
  `.episodesWithoutSongs`. A missing key gives the default, so an installed app keeps its behavior.
- One new file: `auto-boost-songs.json` in the Application Support folder.
- `BoostTrigger.Completed` gets `inScope`. `BoostPlan.decide` gets two parameters with defaults.

## Risks

- **Once per song each day** is on by default. The behavior of an installed app changes: a song that plays two times
  in one day gets one auto-boost, not two. This is the approved default of ADR 0036.
- A switch change during a candidate must not change that candidate (ADR 0038 rule 11). Task 001 tests this in
  `BoostTriggerTests`.
- The record insert and `paidBlocks.insert` must occur in one step on the main actor. The review examines this.

## Test strategy

- Core rules: the tests of task 001 on Linux.
- The wiring: the iOS build, and the review of the `BoostModel` diff.
- The device checks: the visual criteria of task 002.

## Rollback

Revert the commit of task 002. Then the screen and the wiring go, and the Core values stay unused. Revert the commit
of task 001 for a full rollback. The stored keys and the record file then have no reader, and they do no harm.
