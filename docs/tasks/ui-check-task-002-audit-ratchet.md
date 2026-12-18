# UI check task 002: The accessibility audit is a ratchet

- Decision: musicindex ADR 0148 R-UICHECK-4 and R-UICHECK-5. The website session commits the revision of
  R-UICHECK-4 items 4 to 7.
- Operator choice, 2026-12-18: the gate of R-UICHECK-4 is a ratchet. The orchestrator session relayed the choice.
- Depends on: [UI check task 001](ui-check-task-001-accessibility-audit.md).
- Status: done on 2026-12-18.

## Goal

The UI test keeps a baseline of the 9 issues of the first audit run. A new issue fails the test. A fix removes its
baseline line.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Audit helper | extend | UITests/RainbrookUITests/AccessibilityAudit.swift | The handler compares each issue with the baseline. |
| Audit baseline | new | UITests/RainbrookUITests/AccessibilityAuditBaseline.swift | Searched UITests/, Tests/ and ~/build/musicindex-lib on 2026-12-18. No baseline of audit issues exists. |
| UI test runbook | extend | docs/runbooks/ui-tests.md | The runbook gives the ratchet rules. |

## Design

1. A baseline line has the screen, the issue type and the element as `elementType 'identifier' 'label'`.
2. The handler gives `true` for an issue in the baseline, and `false` for each other issue. `false` fails the test.
   The report marks a new issue with `AUDIT-NEW`.
3. A baseline line of a screen that the audit does not find fails the test. The report marks it with `AUDIT-FIXED`.
   Thus a fix removes its line in the same commit.
4. A contrast issue of a disabled control is skipped and marked with `AUDIT-SKIP`.
5. A new baseline line needs a comment with the cause.
6. `scripts/check.sh` does not run the audit, as before.

## Open

- The launch screen shows the saved station of the x86sim device p3. Two baseline lines name that station. A device
  with other stations gives other issues. A fixed test station for the UI tests is open.

## Acceptance criteria

Mechanical:

1. With the full baseline, `xctest_run` of x86sim passes `testPlaylistsSegmentIsSelected`.
2. With one baseline line removed, the test fails with an `AUDIT-NEW` line for that issue, and with the
   `AUDIT-FIXED` message for no other line.
3. The UI test target builds with `build-for-testing`.
4. `scripts/check.sh` passes.

Visual: none.

## Result

On 2026-12-18 on the x86sim device p3 (iOS 27.2):

1. With the full baseline, the test passed. The report had 9 `AUDIT` lines and no other issue line.
2. With the line of "Stations" removed, the test failed with one failure, "Contrast nearly passed", at the audit
   handler. The report had `AUDIT-NEW launch contrast ... 'Stations'` and no `AUDIT-FIXED` line. The baseline is
   complete again in the commit.
3. No run gave an `AUDIT-FIXED` line, because no issue is fixed. The `AUDIT-SKIP` path did not occur, because the
   two screens have no disabled control with a contrast issue.
