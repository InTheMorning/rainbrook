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
    /// The issues of the UI test with the fixed test data of UI check task 003: the screen "launch" (the Live tab on
    /// **Music**), "live-my-stations" (the Live tab on **My Stations** with the one test station) and
    /// "library-playlists". Cause: open defects. No fix exists yet.
    static let entries: Set<AuditBaselineEntry> = [
        // The page header title has a contrast below the limit, and its text is clipped.
        .init(screen: "launch", type: "contrast", element: "48 '' 'Rainbrook'"),
        .init(screen: "launch", type: "textClipped", element: "48 '' 'Rainbrook'"),
        .init(screen: "live-my-stations", type: "contrast", element: "48 '' 'Rainbrook'"),
        .init(screen: "live-my-stations", type: "textClipped", element: "48 '' 'Rainbrook'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Rainbrook'"),
        .init(screen: "library-playlists", type: "textClipped", element: "48 '' 'Rainbrook'"),
        // The section header and the host line of a station row nearly pass the contrast limit.
        .init(screen: "live-my-stations", type: "contrast", element: "48 '' 'Stations'"),
        .init(screen: "live-my-stations", type: "contrast", element: "48 '' 'test-station.invalid'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Your playlists'"),
        // The edit button of a station row is smaller than the minimum hit area.
        .init(screen: "live-my-stations", type: "hitRegion", element: "9 'ellipsis.circle' 'Edit Test Station'"),
        // The application element has no description while the station list shows.
        .init(screen: "live-my-stations", type: "sufficientElementDescription", element: "1 '' ''"),
    ]
}
