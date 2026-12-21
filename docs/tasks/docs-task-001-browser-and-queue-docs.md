# Docs task 001: the overview, the README and the runbook of the browser and the queue

- Decision: [ADR 0034](../adr/0034-the-playback-queue.md), [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md),
  [ADR 0036](../archive/adr/0036-boosts.md), [ADR 0037](../archive/adr/0037-the-musicindex-browser.md). This task makes no rule.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 5, step C.
- Depends on: each other task of the plan, committed. No other task runs at the same time.
- Operator choice by the main session, 2026-12-04: the main session changes the ADR status lines, the ADR index
  `docs/adr/README.md`, `AGENTS.md` and the plan. The global `CLAUDE.md` keeps record text in the main session.
  This task changes only the three documents of "Files to change".
- Operator choice by the main session, 2026-12-04: the overview gets a row for each Swift file of this phase. The
  overview also has no row for some earlier files. A subsequent task adds those rows.

## Goal

The architecture overview, the README and the iPhone runbook tell what the app does now. They tell about the tabs,
the browser, the follows and the queue. They also tell about the transport of a track and the auto-boost of an
on-demand play with its overrides. The runbook gets one device check row for each visual criterion of the app tasks of this phase.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Architecture overview | extend | docs/architecture/overview.md | Add the rows and the flows of this phase. |
| README | extend | README.md | Add bullets to "Current implementation". |
| iPhone runbook | extend | docs/runbooks/iphone-setup.md | Add the procedures and the device check rows. |

## Files to read

- `docs/adr/0034-the-playback-queue.md`, `docs/adr/0035-transport-seek-and-the-hls-window.md`,
  `docs/adr/0036-boosts.md` (§Auto-boost of an on-demand item, §The value of an on-demand item, §Overrides,
  §The signals), `docs/adr/0037-the-musicindex-browser.md`
- `docs/plans/browser-and-queue-phase-plan.md`
- The section "Visual" of each of these packets: `docs/tasks/app-task-001-tabs.md`,
  `docs/tasks/app-task-002-on-demand-player.md`, `docs/tasks/app-task-003-search-pages-follow.md`,
  `docs/tasks/app-task-004-live-and-library.md`, `docs/tasks/app-task-005-queue-screen.md`,
  `docs/tasks/app-task-006-live-dot-and-tokens.md`, `docs/tasks/app-task-007-on-demand-auto-boost.md`,
  `docs/tasks/app-task-008-queue-actions-and-live-search.md`
- The Swift files of the table in "Constraints", to get the type names and the button titles. Read the code before
  a step names a button, a tab or a screen.
- `~/.agents/skills/asd-ste100/SKILL.md`

## Files to change

- `docs/architecture/overview.md`
- `README.md`
- `docs/runbooks/iphone-setup.md`

## Do not touch

- All Swift sources, tests, `project.pbxproj`, `Package.swift`, the ADRs, `docs/adr/README.md`, `AGENTS.md`, the
  plan and each task file.

## Constraints

### The architecture overview

- The components table gets one row for each of these files, with one sentence that names the main type and its ADR:

  | Folder | Files |
  | --- | --- |
  | `Rainbrook/Core/` | `AutoBoostLine`, `BoostAmount`, `BoostOverride`, `BoostRoutingFee`, `BrowserContext`, `BrowserRoute`, `BrowserSearch`, `BrowserTabs`, `DailySongRecord`, `Follows`, `LiveDotStyle`, `LiveTab`, `MusicIndexAPI`, `OnDemandPlays`, `PlaybackQueue`, `PlayedAudio`, `QueueSettings`, `TransportModel` |
  | `Rainbrook/` | `AutoBoostSettingsView`, `BoostOverrideSheet`, `BrowserPages`, `DailyLimitPicker`, `FollowsModel`, `LibraryView`, `LiveDot`, `LiveView`, `QueueView`, `RootView`, `SearchView` |

- If a row for one of these files already exists, change that row. Do not add a second row.
- "Data flow" gets these flows:
  - `api.musicindex.org -> MusicIndexClient -> FollowsModel (Follows, LiveTab) -> LiveView and LibraryView`
  - `SearchView and BrowserPages -> BrowserSearch and BrowserContext -> RadioPlayer.playContext -> PlaybackQueue`
  - `RadioPlayer (track source) -> OnDemandPlays -> boostMoments -> TrackInfoModel -> BoostModel -> BoostPlan.decideOnDemand -> BoostPayer`
- "Playback rules" gets one sentence for each: the queue and **Up Next** (ADR 0034), Previous, Next and the seek of
  a track (ADR 0035), the boost moment of an on-demand play and the overrides (ADR 0036).
- Remove each sentence that says that the app has one player screen only, or that the queue has no app code.

### The README

- "Current implementation" gets bullets for: the tabs **Live**, **Library** and **Search** with the mini player; the
  follows; the release, playlist and artist pages; the queue with **Play Next** and **Add to Queue**; the transport
  of a track on the lock screen; the auto-boost of an on-demand play, its line on the player screen and the overrides.
- Change each bullet that says that the app has only a station player.

### The runbook

- Add these procedures before "Device checks":
  - "Find and follow an artist": the **Search** tab, the text, the kind, the artist row, **Follow**.
  - "Play a release": the release page, a track row, **Play Next** and **Add to Queue**, the queue screen.
  - "Set an auto-boost override": the button **Auto-boost** on a release page or an artist page, the three choices,
    **Save**. Then the section **Overrides** of the Auto-boost settings.
- "Device checks" gets one row for each item of the section "Visual" of each app packet in "Files to read". The
  "Check" column gives the action and the packet, for example "app task 005, item 2". The "Expected result" column
  gives the result.
- Add one row: the **Live** tab plays a live item only after the stophammer deploy of stophammer ADR 0120.

### All three documents

- Write the prose in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first.
- A button, a tab and a setting name use the title of the code, in bold.
- A sentence that states a rule names the ADR and the section.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. Each file name of the table in "Constraints" occurs in `docs/architecture/overview.md`. The check command prints
   nothing.
2. Each relative link in the three changed documents resolves to a file.
3. `python3 -I ~/.agents/skills/asd-ste100/scripts/ste_lint.py --check --no-heuristics README.md docs/architecture/overview.md docs/runbooks/iphone-setup.md`
   gives no error in a changed line.
4. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.
5. `git status --short` shows only the three files of "Files to change".

### Visual

None. The device check rows of the runbook stay open until the operator does them.

## Test commands

```sh
for n in AutoBoostLine BoostAmount BoostOverride BoostRoutingFee BrowserContext BrowserRoute BrowserSearch BrowserTabs DailySongRecord Follows LiveDotStyle LiveTab MusicIndexAPI OnDemandPlays PlaybackQueue PlayedAudio QueueSettings TransportModel AutoBoostSettingsView BoostOverrideSheet BrowserPages DailyLimitPicker FollowsModel LibraryView LiveDot LiveView QueueView RootView SearchView; do grep -q "$n" docs/architecture/overview.md || echo "missing: $n"; done
python3 -I ~/.agents/skills/asd-ste100/scripts/ste_lint.py --check --no-heuristics README.md docs/architecture/overview.md docs/runbooks/iphone-setup.md
APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh
git status --short
```

## Escalation

Stop and report, with no further change, in these conditions:

- The code and an ADR do not agree about a button title or a rule. Report the two texts.
- A visual item of a packet names a screen that the code does not have.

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
- the commands of "Test commands"

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
