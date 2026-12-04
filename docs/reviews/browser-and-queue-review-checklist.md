# The browser, the queue and on-demand playback: review checklist

- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md).
- Rules: ADR 0034, ADR 0035, ADR 0036 and ADR 0037. This list makes no rule.

## Each task

- [ ] The diff changes only the files of the task. A task does not change `project.pbxproj`. The main session adds
      the new files at the commit.
- [ ] `Rainbrook/Core/` imports only `Foundation`.
- [ ] Each new code comment that states a rule names its ADR section or item.
- [ ] A `new` component in the diff is not a changed copy of an existing component.
- [ ] `scripts/check.sh` passes in the main session.

## Core tasks

- [ ] Each mechanical criterion of the owning ADR that the task covers has a test.
- [ ] A fixture from stophammer `docs/API.md` records the stophammer commit of its source.
- [ ] A decoder keeps each nullable API field optional.
- [ ] A model takes the time as a parameter. It has no clock of its own.

## App tasks

- [ ] Each shown word has a glossary row or an entry in "Shown Words With No Row" before the commit.
- [ ] Each control has a touch target of 44 points. Buttons have title case. Rows have sentence case.
- [ ] Red shows only for a live item in `view=now`. A station shows no live dot.
- [ ] The lock screen commands that `RadioPlayer` enables follow `TransportModel`. This is a manual check.
- [ ] The station path of `RadioPlayer` keeps its behavior. The station tests pass with no change.
- [ ] Each visual criterion is reported as open until a person completes it.

## The last task

- [ ] The status lines of ADR 0034 to ADR 0037 and the ADR index say what has code.
- [ ] `AGENTS.md`, the architecture overview and the device checks of the runbook state the present.
