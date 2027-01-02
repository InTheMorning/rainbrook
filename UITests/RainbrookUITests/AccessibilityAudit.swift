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
    /// release page). Then this check cannot see that it is disabled. Thus contrast has its own pass.
    /// `dynamicType` also has its own pass, because the other types in the same pass make its result random. Alone, it
    /// gives an issue for each text when the app does not draw one of the text sizes in time. With the test data, the
    /// app prevents this (`drawEachTextSizeAtOnce`). As a second protection, a new issue of this type fails the test only
    /// when `dynamicTypePasses` passes in sequence give it.
    /// `timeLimit` is for a screen that needs more than the 15 s that XCTest gives to one pass.
    func auditAccessibility(
        of app: XCUIApplication, screen: String, types: XCUIAccessibilityAuditType = .all, timeLimit: TimeInterval? = nil
    ) throws {
        let restoreTimeLimit = try timeLimit.map(Self.setAuditTimeLimit)
        defer { restoreTimeLimit?() }
        var lines: [String] = []
        var found = Set<AuditBaselineEntry>()
        // The new `dynamicType` issues that each pass until now gave. It is nil before the first pass.
        var repeated: Set<AuditBaselineEntry>?
        var inThisPass = Set<AuditBaselineEntry>()
        var isLastPass = true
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
            if type == "dynamicType", !known {
                inThisPass.insert(entry)
                if !isLastPass || repeated?.contains(entry) == false { return true }
            }
            // A repeated pass gives a baseline issue again. The report has it one time.
            if known, !found.insert(entry).inserted { return true }
            let frame = issue.element.map { "\t\($0.frame.integral)" } ?? ""
            lines.append("\(known ? "AUDIT" : "AUDIT-NEW")\t\(screen)\t\(type)\t\(issue.compactDescription)\t\(element)\(frame)")
            // A baseline issue passes. A new issue fails the test (musicindex ADR 0148 R-UICHECK-4).
            return known
        }
        // With the frame of an issue, the picture shows the pixels that the audit examined.
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "accessibility-audit-\(screen)"
        picture.lifetime = .keepAlways
        add(picture)
        if types.contains(.contrast) { try app.performAccessibilityAudit(for: .contrast, check) }
        if types.contains(.dynamicType) {
            for pass in 1...Self.dynamicTypePasses {
                inThisPass = []
                isLastPass = pass == Self.dynamicTypePasses
                try app.performAccessibilityAudit(for: .dynamicType, check)
                let stays = repeated.map(inThisPass.intersection) ?? inThisPass
                for entry in (repeated ?? []).subtracting(stays) {
                    lines.append("AUDIT-RANDOM\t\(screen)\t\(entry.type)\tnot in pass \(pass)\t\(entry.element)")
                }
                repeated = stays
                if stays.isEmpty { break }
            }
        }
        let rest = types.subtracting([.contrast, .dynamicType])
        if !rest.isEmpty { try app.performAccessibilityAudit(for: rest, check) }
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

    private static let dynamicTypePasses = 3

    private struct NoTimeLimitSetting: Error {}

    /// Changes the time limit of each audit pass, and gives the function that restores it.
    /// The public audit call has no parameter for the limit. XCTest sends it in `XCAXAuditConfiguration`, a private
    /// class. An Xcode version without this class fails the test here, and only the audits with `timeLimit` use it.
    private static func setAuditTimeLimit(_ limit: TimeInterval) throws -> () -> Void {
        typealias Encode = @convention(c) (NSObject, Selector, NSCoder) -> Void
        let encode = NSSelectorFromString("encodeWithCoder:")
        guard let configuration = NSClassFromString("XCAXAuditConfiguration"),
              class_getInstanceMethod(configuration, NSSelectorFromString("setTimeout:")) != nil,
              let method = class_getInstanceMethod(configuration, encode) else { throw NoTimeLimitSetting() }
        let original = method_getImplementation(method)
        let send = unsafeBitCast(original, to: Encode.self)
        let replacement: @convention(block) (NSObject, NSCoder) -> Void = {
            $0.setValue(limit, forKey: "timeout")
            send($0, encode, $1)
        }
        let block = imp_implementationWithBlock(replacement)
        method_setImplementation(method, block)
        return {
            method_setImplementation(method, original)
            imp_removeBlock(block)
        }
    }

    /// The label of a later start has the date or the clock time (musicindex ADR 0140 R-LIVEROW-1), so it changes in
    /// each run. A baseline line names it as "Next: TIME", or as "DATE TIME" for a label such as "Tue, Jan 5 9:00 PM".
    private static func stableLabel(_ label: String) -> String {
        if label.hasPrefix("Next: ") { return "Next: TIME" }
        let date = #"^[A-Z][a-z]{2}, [A-Z][a-z]{2} \d{1,2}\s\d{1,2}:\d{2}\s[AP]M$"#
        return label.range(of: date, options: .regularExpression) == nil ? label : "DATE TIME"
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
