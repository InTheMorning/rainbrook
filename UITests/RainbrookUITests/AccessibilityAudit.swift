// The platform accessibility audit of musicindex ADR 0148 R-UICHECK-5 item 1.
import XCTest

extension XCTestCase {
    /// Runs `performAccessibilityAudit` on the screen that shows now, and reports each issue.
    ///
    /// musicindex ADR 0148 R-UICHECK-4 item 2 and R-UICHECK-5 item 4: the first runs report and do not fail. The
    /// handler suppresses each issue, so the test does not fail. The operator decides the gate from the counts. Each
    /// line of the report starts with "AUDIT", the screen and the issue type, so a person or a script can count them.
    func auditAccessibility(of app: XCUIApplication, screen: String) throws {
        var lines: [String] = []
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) '\($0.identifier)' '\($0.label)'" } ?? "none"
            lines.append("AUDIT\t\(screen)\t\(Self.auditTypeName(issue.auditType))\t\(issue.compactDescription)\t\(element)")
            // musicindex ADR 0148 R-UICHECK-4 item 2: report only until the operator decides the gate.
            return true
        }
        lines.append("AUDIT-COUNT\t\(screen)\t\(lines.count)")
        let report = lines.joined(separator: "\n") + "\n"
        print(report)
        let attachment = XCTAttachment(string: report)
        attachment.name = "accessibility-audit-\(screen)"
        attachment.lifetime = .keepAlways
        add(attachment)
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
