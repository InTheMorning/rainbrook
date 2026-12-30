// The platform accessibility audit of musicindex ADR 0148 R-UICHECK-5 item 1.
import XCTest

extension XCTestCase {
    /// Runs `performAccessibilityAudit` on the screen that shows now, and reports each issue.
    ///
    /// musicindex ADR 0148 R-UICHECK-4, the ratchet of the operator choice of 2026-12-18: an issue in
    /// `AccessibilityAuditBaseline` passes, and each other issue fails the test. A baseline line of this screen that
    /// the audit does not find also fails the test, so a fix removes its line. Each line of the report starts with
    /// "AUDIT", the screen and the issue type, so a person or a script can count them.
    /// A test that leaves out a type gives the reason and the check that replaces it.
    /// In one pass of all types, the issue of a disabled control can have no element (2026-12-29, the button Play of a
    /// release page). Then this check cannot see that it is disabled. `contrastAlone` examines contrast in its own pass.
    func auditAccessibility(
        of app: XCUIApplication, screen: String, types: XCUIAccessibilityAuditType = .all, contrastAlone: Bool = false
    ) throws {
        var lines: [String] = []
        var found = Set<AuditBaselineEntry>()
        let check: (XCUIAccessibilityAuditIssue) throws -> Bool = { issue in
            let type = Self.auditTypeName(issue.auditType)
            let element = issue.element.map { "\($0.elementType.rawValue) '\($0.identifier)' '\(Self.stableLabel($0.label))'" } ?? "none"
            // The operator choice of 2026-12-18: a disabled control is not a contrast issue.
            if type == "contrast", let control = issue.element, !control.isEnabled {
                lines.append("AUDIT-SKIP\t\(screen)\t\(type)\tdisabled\t\(element)")
                return true
            }
            let entry = AuditBaselineEntry(screen: screen, type: type, element: element)
            let known = AccessibilityAuditBaseline.entries.contains(entry)
            if known { found.insert(entry) }
            lines.append("\(known ? "AUDIT" : "AUDIT-NEW")\t\(screen)\t\(type)\t\(issue.compactDescription)\t\(element)")
            // A baseline issue passes. A new issue fails the test (musicindex ADR 0148 R-UICHECK-4).
            return known
        }
        for part in contrastAlone ? [types.intersection(.contrast), types.subtracting(.contrast)] : [types] {
            try app.performAccessibilityAudit(for: part, check)
        }
        let fixed = AccessibilityAuditBaseline.entries.filter { $0.screen == screen && !found.contains($0) }
        for entry in fixed.sorted(by: { "\($0)" < "\($1)" }) {
            lines.append("AUDIT-FIXED\t\(screen)\t\(entry.type)\t\(entry.element)")
        }
        lines.append("AUDIT-COUNT\t\(screen)\t\(lines.filter { $0.hasPrefix("AUDIT\t") || $0.hasPrefix("AUDIT-NEW\t") }.count)")
        let report = lines.joined(separator: "\n") + "\n"
        print(report)
        let attachment = XCTAttachment(string: report)
        attachment.name = "accessibility-audit-\(screen)"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(
            fixed.isEmpty,
            "musicindex ADR 0148 R-UICHECK-4: the audit did not find \(fixed.count) baseline issues of \(screen). "
                + "Remove the AUDIT-FIXED lines of the report from AccessibilityAuditBaseline.swift in this commit."
        )
    }

    /// The label of a later start has the clock time (musicindex ADR 0140 R-LIVEROW-1), so it changes in each run.
    /// A baseline line names it as "Next: TIME".
    private static func stableLabel(_ label: String) -> String {
        label.hasPrefix("Next: ") ? "Next: TIME" : label
    }

    private static func auditTypeName(_ type: XCUIAccessibilityAuditType) -> String {
        let names: [(XCUIAccessibilityAuditType, String)] = [
            (.contrast, "contrast"), (.elementDetection, "elementDetection"), (.hitRegion, "hitRegion"),
            (.sufficientElementDescription, "sufficientElementDescription"), (.dynamicType, "dynamicType"),
            (.textClipped, "textClipped"), (.trait, "trait"),
        ]
        return names.first { type.contains($0.0) }?.1 ?? "other(\(type.rawValue))"
    }
}
