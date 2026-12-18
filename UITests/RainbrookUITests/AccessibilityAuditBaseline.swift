// The baseline of the accessibility audit: musicindex ADR 0148 R-UICHECK-4, the ratchet of the operator choice of
// 2026-12-18. docs/tasks/ui-check-task-002-audit-ratchet.md gives the rules.
//
// - An issue that is not in this list fails the UI test.
// - A line that the audit does not find fails the UI test. A fix removes its line in the same commit.
// - A new line needs a comment with the cause.
// - A disabled control is not a contrast issue. AccessibilityAudit.swift skips it.

/// One known issue: the screen, the issue type and the element as "elementType 'identifier' 'label'".
struct AuditBaselineEntry: Hashable {
    let screen: String
    let type: String
    let element: String
}

enum AccessibilityAuditBaseline {
    /// The 9 issues of the first run on 2026-12-18 (UI check task 001). Cause: open defects. No fix exists yet.
    /// The station rows come from the saved station of the x86sim device p3.
    static let entries: Set<AuditBaselineEntry> = [
        // The page header title has a contrast below the limit, and its text is clipped.
        .init(screen: "launch", type: "contrast", element: "48 '' 'Rainbrook'"),
        .init(screen: "launch", type: "textClipped", element: "48 '' 'Rainbrook'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Rainbrook'"),
        .init(screen: "library-playlists", type: "textClipped", element: "48 '' 'Rainbrook'"),
        // The section header and the station host line nearly pass the contrast limit.
        .init(screen: "launch", type: "contrast", element: "48 '' 'Stations'"),
        .init(screen: "launch", type: "contrast", element: "48 '' 'radio.heycitizen.xyz'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Your playlists'"),
        // The edit button of a station row is smaller than the minimum hit area.
        .init(screen: "launch", type: "hitRegion", element: "9 'ellipsis.circle' 'Edit HeyCitizen Test Radio'"),
        // The application element has no description.
        .init(screen: "launch", type: "sufficientElementDescription", element: "1 '' ''"),
    ]
}
