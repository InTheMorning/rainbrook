# UI check task 001: The platform accessibility audit in the UI tests

- Decision: musicindex ADR 0148 R-UICHECK-5 item 1 and R-UICHECK-4 items 2 and 3
  (`docs/adr/0148-agent-checks-find-ui-defects-before-a-person.md` in musicindex).
- Source: a message from the orchestrator session on 2026-12-18, and the section "rainbrook" of
  `research_notes/agent-ui-checks/adr-0148-handoff.md` in musicindex-research.
- Status: done on 2026-12-18. The gate is a ratchet (operator choice of 2026-12-18,
  [UI check task 002](ui-check-task-002-audit-ratchet.md)).

## Goal

Each UI test calls `performAccessibilityAudit` on each screen that it opens. The first runs report each issue and
do not fail. The orchestrator session gives the counts by issue type to the operator.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| UI test of the Library | extend | UITests/RainbrookUITests/LibraryPlaylistsUITests.swift | The test calls the audit on the launch screen and on **Playlists**. |
| Audit helper | new | UITests/RainbrookUITests/AccessibilityAudit.swift | Searched UITests/, Tests/ and ~/build/musicindex-lib on 2026-12-18. No code calls `performAccessibilityAudit`. |
| UI test runbook | extend | docs/runbooks/ui-tests.md | The runbook tells how to count the report lines. |

## Design

1. `auditAccessibility(of:screen:)` runs the audit with all audit types. The issue handler records one line for each
   issue: `AUDIT`, the screen, the issue type, the description and the element. It gives `true`, so the issue does
   not fail the test (R-UICHECK-4 item 2). A comment at the handler cites the record.
2. The helper adds the lines as a text attachment, and prints them, with one `AUDIT-COUNT` line for each screen.
3. When the operator selects a gate, a subsequent task changes the handler. Each suppression that stays gets a comment
   with the cause and the record (R-UICHECK-5 item 3).

## Acceptance criteria

Mechanical:

1. The UI test target builds with `build-for-testing` (docs/runbooks/ui-tests.md step 2).
2. `xctest_run` of x86sim runs `testPlaylistsSegmentIsSelected`, and the result passes with the audit report of the
   two screens.
3. `scripts/check.sh` passes. The gate does not run the UI tests.

Visual: none. The operator decides the gate from the counts.

## Result Of The First Run

On 2026-12-18 `xctest_run` of x86sim (device p3, iOS 27.2) passed `testPlaylistsSegmentIsSelected`. The audit found
9 issues:

| Screen | Issue type | Count | Element |
| --- | --- | --- | --- |
| Live tab at launch | contrast | 3 | "Rainbrook" ("Contrast failed"), "Stations" and "radio.heycitizen.xyz" ("Contrast nearly passed") |
| Live tab at launch | hitRegion | 1 | The button `ellipsis.circle` "Edit HeyCitizen Test Radio" |
| Live tab at launch | sufficientElementDescription | 1 | The application element, with no label |
| Live tab at launch | textClipped | 1 | "Rainbrook" |
| **Playlists** | contrast | 2 | "Rainbrook" ("Contrast failed"), "Your playlists" ("Contrast nearly passed") |
| **Playlists** | textClipped | 1 | "Rainbrook" |

