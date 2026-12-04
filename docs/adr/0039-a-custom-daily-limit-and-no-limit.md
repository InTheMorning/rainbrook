# ADR 0039: A custom daily limit and no limit

- Status: accepted. The visual acceptance criteria are open.
- Date: 2026-12-03
- Bar: opposite choice by mistake. ADR 0007 §Alternatives considered rejects "No daily limit in the app". Without
  this record, an agent can remove the choice **No limit** because of that text.
- Operator choice, 2026-12-03: the listener can set the daily limit to a custom amount, or to no limit. The main
  session selected the range of a custom amount. It is an open point.
- Glossary: musicindex commit `3549002` gives an entry for each shown word of this record (musicindex ADR 0087
  R-WORD-13).
- Changes: [ADR 0007](0007-nwc-wallet-configuration.md) §Decision item "Daily limit", §Daily limit, and the
  alternative "No daily limit in the app".
- Changes: [ADR 0036](0036-boosts.md) §The limits, §The limits of a retry and the fact "The daily limit has the choices".
- Class: situational. Supersede this record when the app gets a different spending control.
- Related:
  - [ADR 0012](../archive/adr/0012-auto-boost.md) and ADR 0036: the daily limit stops an auto-boost and an automatic
    retry. It does not stop a manual boost.

## Context

The daily limit has six fixed choices from 100 to 10,000 sats (`SpendingLimit.choices`). A value that is not one of
them reads as the default of 1,000. A listener who wants a different amount, or who trusts the wallet budget alone,
cannot set it.

ADR 0007 rejected "No daily limit in the app", because a person can set a large wallet budget. That reason stays
true for a listener who does not select **No limit**. So the default does not change.

## Decision

1. The daily limit has these choices: the six amounts of ADR 0036, **Custom** and **No limit**. The default stays
   1,000 sats.
2. **Custom** shows one number field for the sats of each day. It accepts a whole number from 1 to 1,000,000. The
   field keeps the last valid value while the listener types an invalid value.
3. **No limit**: the app does not check a day total before an auto-boost or before an automatic retry. The wallet
   budget stays in force (ADR 0007 §Daily limit). The app still records the sats of each paid part, and the row of
   the sats sent today still shows them.
4. The setting has a typed value in Core: an amount in sats, or no limit. It is not an amount with a special value.
5. The stored amount stays in its key. A Boolean key stores **No limit**. A stored amount out of the range of item 2
   reads as the default. A value that the app stored before this record reads as the same amount.
6. The Wallet section and the Auto-boost screen show the same setting (ADR 0036 §Where auto-boost applies item 3).
7. With **No limit**, the status line never says that the daily limit stopped an auto-boost.

## Alternatives considered

- **More fixed choices.** They do not give the amount that the listener wants.
- **A number field alone.** It is slower for the usual amounts than a list.
- **No limit as a large amount, such as `Int.max`.** The status text and the sums then show a number with no meaning,
  and a sum can overflow.

## Consequences

- A listener with **No limit** relies on the wallet budget alone. ADR 0007 stated this risk.
- `SpendingLimit` and its callers change. `BoostPlan` and the retry check of `BoostModel` read the typed value.

## Open points

- The range 1 to 1,000,000 sats is a choice of the main session. The upper value stops a typing error. An operator
  can change it in place.

## Acceptance criteria

### Mechanical

- `SpendingLimitTests`: no limit permits each positive amount. A custom amount of 1 and of 1,000,000 permits as an
  amount does. A stored amount of 0 or of 1,000,001 reads as 1,000. A stored amount of 750 reads as 750.
- `SpendingLimitTests`: the store keeps no limit and the amount in two keys. Turning off no limit gives the stored
  amount again.
- `BoostPlanTests`: with no limit, no plan gives `.overDailyLimit`.
- The settings draft has changes when only the limit kind changes.
- `scripts/check.sh` passes.

### Visual

- The Wallet section and the Auto-boost screen show the eight choices. **Custom** shows the number field.
- **No limit** shows no number field. The row of the sats sent today still counts.
- A custom value stays after a restart of the app.
