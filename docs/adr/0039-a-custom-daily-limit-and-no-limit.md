# ADR 0039: A custom daily limit and no limit

- Status: accepted. The visual acceptance criteria are open.
- Date: 2026-12-03
- Changed by: [ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md), which restates [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) and ADR 0040.
- Revised: 2026-12-03. Item 1: the default is **No limit**, not 1,000 sats. Operator choice in this session.
- Bar: opposite choice by mistake. ADR 0007 §Alternatives considered rejects "No daily limit in the app". Without
  this record, an agent can remove the choice **No limit** because of that text.
- Operator choice, 2026-12-03: the listener can set the daily limit to a custom amount, or to no limit. The main
  session selected the range of a custom amount. It is an open point.
- Glossary: musicindex commit `3549002` gives an entry for each shown word of this record (musicindex ADR 0087
  R-WORD-13).
- Changes: [ADR 0007](0007-nwc-wallet-configuration.md) §Decision item "Daily limit", §Daily limit, the
  alternative "No daily limit in the app", and the consequence "The default daily limit is 1000 sats".
- Changes: [ADR 0036](../archive/adr/0036-boosts.md) §The limits, §The limits of a retry and the fact "The daily limit has the choices".
- Class: situational. Supersede this record when the app gets a different spending control.
- Related:
  - [ADR 0012](../archive/adr/0012-auto-boost.md) and ADR 0036: the daily limit stops an auto-boost and an automatic
    retry. It does not stop a manual boost.

## Context

The daily limit has six fixed choices from 100 to 10,000 sats (`SpendingLimit.choices`). A value that is not one of
them reads as the default of 1,000. A listener who wants a different amount, or who trusts the wallet budget alone,
cannot set it.

ADR 0007 rejected "No daily limit in the app", because a person can set a large wallet budget. The operator chose
**No limit** as the default. The wallet budget is then the limit until the listener sets an amount. Auto-boost is
off by default (ADR 0047 §Settings), so a new install pays nothing by itself.

## Decision

1. The daily limit has these choices: the six amounts of ADR 0047, **Custom** and **No limit**. The default is
   **No limit**.
2. **Custom** shows one number field for the sats of each day. It accepts a whole number from 1 to 1,000,000. The
   field keeps the last valid value while the listener types an invalid value.
3. **No limit**: the app does not check a day total before an auto-boost or before an automatic retry. The wallet
   budget stays in force (ADR 0007 §Daily limit). The app still records the sats of each paid part, and the row of
   the sats sent today still shows them.
4. The setting has a typed value in Core: an amount in sats, or no limit. It is not an amount with a special value.
5. The stored amount stays in its key. A Boolean key stores **No limit**. With no stored value, the limit is the
   default of item 1. A stored amount reads as the same amount, so an installed app keeps the amount that the
   listener saved. A stored amount out of the range of item 2 reads as 1,000 sats, because only bad data gives it.
   **Custom** starts at 1,000 sats when no amount is stored.
6. The Wallet section and the Auto-boost screen show the same setting (ADR 0047 §Where auto-boost applies item 3).
7. With **No limit**, the status line never says that the daily limit stopped an auto-boost.

## Alternatives considered

- **More fixed choices.** They do not give the amount that the listener wants.
- **A number field alone.** It is slower for the usual amounts than a list.
- **No limit as a large amount, such as `Int.max`.** The status text and the sums then show a number with no meaning,
  and a sum can overflow.

## Consequences

- A listener with **No limit** relies on the wallet budget alone. ADR 0007 stated this risk. This applies to each
  new install, and to each installed app that has no saved amount.
- `SpendingLimit` and its callers change. `BoostPlan` and the retry check of `BoostModel` read the typed value.

## Open points

- The range 1 to 1,000,000 sats is a choice of the main session. The upper value stops a typing error. An operator
  can change it in place.

## Acceptance criteria

### Mechanical

- `SpendingLimitTests`: no limit permits each positive amount. A custom amount of 1 and of 1,000,000 permits as an
  amount does. No stored value reads as no limit. A stored amount of 0 or of 1,000,001 reads as 1,000. A stored
  amount of 750 reads as 750.
- `SpendingLimitTests`: the store keeps no limit and the amount in two keys. Turning off no limit gives the stored
  amount again.
- `BoostPlanTests`: with no limit, no plan gives `.overDailyLimit`.
- The settings draft has changes when only the limit kind changes.
- `scripts/check.sh` passes.

### Visual

- The Wallet section and the Auto-boost screen show the eight choices. **Custom** shows the number field.
- **No limit** shows no number field. The row of the sats sent today still counts.
- A custom value stays after a restart of the app.
