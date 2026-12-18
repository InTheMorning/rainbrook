# Boost task 004: The station override applies only to the station that plays

- Decision: [ADR 0047](../adr/0047-boosts.md) §Overrides. No new ADR: this task corrects a defect.
- Operator choice, 2026-12-18: the station override target of an auto-boost is the station that plays, with the
  same test as `BoostShowState.stationPlays`. When no station plays, the boost has no station target. The
  orchestrator session relayed the choice.
- Status: done on 2026-12-18.

## Defect

`BoostModel.stationAmount` gave the station that is selected in the list as the station override target. While a
live item plays and "home HLS" is selected, an override of "home HLS" also applied to the boosts of the live item.
An override "never" stopped those boosts.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Override store | extend | Rainbrook/Core/BoostOverride.swift | `BoostOverrides.stationTarget` gives the station target only when the station plays. |
| Station plays test | reuse | Rainbrook/Core/BoostShowState.swift | `BoostShowState.stationPlays` is the test of the player screen and of the boost show. |
| Boost model | extend | Rainbrook/BoostModel.swift | `stationAmount` uses `BoostOverrides.stationTarget`. |

## Acceptance criteria

Mechanical:

1. `BoostOverrideTests.testOverrideOfASelectedStationDoesNotApplyToALiveItem`: a live item plays, "home HLS" is
   selected and has the override "never". The amount is the default amount, or the release amount when the release
   has an override.
2. `BoostOverrideTests.testOverrideOfTheStationThatPlaysApplies`: the override of the station applies when the
   station plays.
3. `scripts/check.sh` passes.

Visual: none.
