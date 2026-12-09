# Mockup task 021: The runbook and the architecture overview for the mockup screens

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) to
  [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md). This task makes no rule.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 11.
- Depends on: phases 1 to 10 of the plan. Each has a commit.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-06.

- The runbook keeps one row for each visual criterion in §Device checks. The row names its source, for example
  "Mockup task 020, item 4" or "ADR 0041, visual item 2". A criterion that is in an ADR and in a task gets one row,
  with the task as the source.
- A subsequent phase can change a control of an earlier task. Then the row uses the screens of the present code, and
  the subsequent task is the source of that part. Example: mockup task 002, visual item 1, names **Stations** in
  Settings. Phase 3 moved the stations to **Live** (mockup task 003). The row omits **Stations** in Settings.
- The main session changes `AGENTS.md`, the ADR index and the archive. This task does not change them.

## Goal

The runbook tells a person how to use the screens of phases 1 to 10, and lists each open visual check of those
phases. The architecture overview names the components of phases 1 to 10.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Runbook | extend | docs/runbooks/iphone-setup.md | The procedures and §Device checks get the new screens. |
| Architecture overview | extend | docs/architecture/overview.md | §Components and §Data flow get the new parts. |

## Files to read

- `docs/plans/mockup-build-phase-plan.md`.
- ADR 0040 to ADR 0044, mainly their items and their visual criteria.
- §Operator choices and §Acceptance criteria / Visual of each file `docs/tasks/mockup-task-001-*.md` to
  `docs/tasks/mockup-task-020-*.md`.
- The views and the Core files that the tasks name, to get the correct names of each control and screen. Do not
  write a control name that the code does not show.

## Files to change

- `docs/runbooks/iphone-setup.md`
- `docs/architecture/overview.md`

## Do not touch

- All other files. Do not change code, ADRs, tasks, plans, `AGENTS.md` or `README.md`.

## Constraints

### The runbook

- Change each procedure that the screens of phases 1 to 10 changed. Examples:
  - **Add a station**: the stations are in **Live › Stations** (ADR 0040 items 5 to 10).
  - **Configure playback**: Settings has four screens and no **Save** (ADR 0040 items 12 to 30).
  - **Send a boost**: the boost sheet of ADR 0040 items 52 to 58. "Payment details" goes away.
  - **See the boost history**: the sheet shows the history, and **Settings › Boosts › Boost history** shows the same
    history (ADR 0040 item 28).
  - **Find and follow an artist** and **Play a release**: Search of ADR 0042 and the pages of ADR 0040.
- Add a procedure for each new task of a person: the Library with its segments, **Select** and **More**, a
  download, a personal playlist with **Add to Playlist**, and the info menu of the player.
- §Device checks: add one row for each visual criterion of mockup tasks 001, 002, 003, 005, 007, 009, 011, 013,
  016, 017 and 020. Also add one row for each visual criterion of ADR 0040 to ADR 0044.
- Use the table format of the present rows. Keep each present row. If the new screens make its step incorrect,
  change only its step.
- Keep the text of the other sections.

### The overview

- §Components: name each new Core file and each new view file of phases 1 to 10, with one sentence each.
- `git log --name-status 624b80a^..HEAD -- Rainbrook` gives the list. Do not name a file that no longer exists.
- §Data flow: add the Library store, the downloads and the personal playlists. Also add the search through
  `MusicIndexFFI` (ADR 0042) and the value routes of the boost sheet.
- Remove each sentence that names a removed screen or type. Examples are `BoostHistoryView`,
  `BoostHistoryDetailView`, `StreamSettingsDraft` and the station rows in Settings.

### All prose

- Write in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `python3 ~/.agents/skills/asd-ste100/scripts/ste_lint.py --check --no-heuristics docs/runbooks/iphone-setup.md
   docs/architecture/overview.md` reports no new finding in the changed text, except the 1.x findings.
2. A search of the two files for `Payment details`, `BoostHistoryView`, `BoostHistoryDetailView` and
   `StreamSettingsDraft` gives no result.
3. A search of `docs/runbooks/iphone-setup.md` for `Mockup task 020` gives one result or more. The same is true for
   each of the tasks 001, 002, 003, 005, 007, 009, 011, 013, 016 and 017.
4. Each file name in `docs/architecture/overview.md` that ends in `.swift` exists under `Rainbrook/`.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

None. The main session reads the diff.

## Escalation

Stop and report, with no further change, in these conditions:

- A visual criterion names a control that the code does not have, and no subsequent task removed or moved it.
- A procedure needs a rule that no ADR or task gives.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed file
- do not commit and do not stage
