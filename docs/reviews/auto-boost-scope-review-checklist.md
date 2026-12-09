# Auto-boost scope: review checklist

- Plan: [auto-boost scope plan](../plans/auto-boost-scope-plan.md).
- Rules: [ADR 0036](../archive/adr/0036-boosts.md) §Where auto-boost applies and §The limits.
  [ADR 0038](../adr/0038-socket-io-timing-and-auto-boost.md) rules 8 to 11. This list makes no rule.

## Each task

- [ ] The diff changes only the files of the task.
- [ ] `Rainbrook/Core/` imports only `Foundation`.
- [ ] Each new code comment that states a rule names its ADR section or rule number.
- [ ] No test of the old behavior changed, except to add a parameter with its default value.
- [ ] `scripts/check.sh` passes in the main session.

## Task 001

- [ ] A candidate keeps the scope value of its start. A switch change during the candidate does not change it.
- [ ] The skip sequence of `BoostPlan.decide` is the sequence of the task.
- [ ] A payload with no song identity still gets the block check.
- [ ] `insert` on a new day removes the earlier day.
- [ ] The file store does not throw on a write error.

## Task 002

- [ ] `paidBlocks.insert` and the record insert occur in one synchronous block, before the first part.
- [ ] `sessionEnded()` does not clear the daily song record.
- [ ] The **Live show blocks** rows are disabled while **Stations and live items** is off.
- [ ] Each `accessibilityIdentifier` of a moved control stays.
- [ ] No shown word is new, except a footer sentence.

## The commit of task 002

- [ ] The status lines of ADR 0036 and ADR 0038 and the ADR index say what has code.
- [ ] `AGENTS.md` no longer says that the switch has no code.
- [ ] The visual criteria of task 002 are reported as open.
