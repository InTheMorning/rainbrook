import Foundation
import MusicIndexFFI

/// One text of a package on the Licenses screen: a license text, a copyright file or a notice file.
public struct LicenseText: Equatable, Sendable {
    /// The file name in the package, for example "LICENSE-MIT".
    public let title: String
    public let body: String
}

/// musicindex ADR 0145 R-ABOUT-3: a row of the Licenses screen.
public struct LicenseEntry: Equatable, Sendable, Identifiable {
    public var id: String { version.map { "\(name) \($0)" } ?? name }
    /// The name and the version, as the row shows them.
    public var title: String { id }
    public let name: String
    public let version: String?
    /// The license expression, for example "MIT OR Apache-2.0".
    public let license: String
    /// The address of the source. The screen shows it for an MPL-2.0 package and for the two first rows.
    public let sourceAddress: String?
    public let texts: [LicenseText]
}

/// musicindex ADR 0145 R-ABOUT-3: the Licenses screen. The build writes `ThirdPartyNotices` from the pinned
/// musicindex-lib revision (R-ABOUT-4), so no person writes this list.
public enum Licenses {
    /// Item P6.
    public static let title = appText("Licenses")
    /// The license expression of the app and of musicindex-lib (musicindex ADR 0116 R-APPLICENSE-1).
    public static let appLicense = "AGPL-3.0-only with LICENSE-EXCEPTION"

    /// The rows of the screen for the notices of the binding.
    public static let all: [LicenseEntry] = entries(
        notices: ThirdPartyNotices.rustNotices, crates: ThirdPartyNotices.iosCrates
    )

    /// The title of the Rust standard library section in the notices. The parser finds the section with it.
    public static let rustStandardLibrary = "Rust standard library" // Log text

    /// R-ABOUT-3 item 3: the app, then musicindex-lib. Item 5: then the crates and the Rust standard library,
    /// sorted by name.
    public static func entries(notices: String, crates: [String]) -> [LicenseEntry] {
        let parsed = parse(notices)
        let crateEntries = crates.compactMap { crate -> LicenseEntry? in
            let words = crate.split(separator: " ", maxSplits: 1).map(String.init)
            guard words.count == 2 else { return nil }
            let entry = parsed.crates[crate]
            let license = entry?.license ?? appText("Unknown")
            return LicenseEntry(
                name: words[0], version: words[1], license: license,
                sourceAddress: license.contains("MPL-2.0") ? entry?.source : nil,
                texts: parsed.texts[crate] ?? []
            )
        }
        let packages = (crateEntries + (parsed.standardLibrary.map { [$0] } ?? []))
            .sorted { ($0.name.lowercased(), $0.version ?? "") < ($1.name.lowercased(), $1.version ?? "") }
        return [
            LicenseEntry(
                name: "Rainbrook", version: nil, license: appLicense, sourceAddress: AboutLinks.sourceCode.absoluteString,
                texts: [
                    LicenseText(title: "LICENSE", body: ThirdPartyNotices.appLicense),
                    LicenseText(title: "LICENSE-EXCEPTION", body: ThirdPartyNotices.appLicenseException)
                ]
            ),
            LicenseEntry(
                name: "musicindex-lib", version: String(ThirdPartyNotices.libRevision.prefix(7)), license: appLicense,
                sourceAddress: AboutLinks.libSourceCode.absoluteString,
                texts: [
                    LicenseText(title: "LICENSE", body: ThirdPartyNotices.libLicense),
                    LicenseText(title: "LICENSE-EXCEPTION", body: ThirdPartyNotices.libLicenseException)
                ]
            )
        ] + packages
    }

    struct Parsed {
        var crates: [String: (license: String, source: String)] = [:]
        var texts: [String: [LicenseText]] = [:]
        var standardLibrary: LicenseEntry?
    }

    /// Reads the format that `ffi/tests/third_party_notices.rs` of musicindex-lib writes.
    static func parse(_ notices: String) -> Parsed {
        var parsed = Parsed()
        let separator = "\n" + String(repeating: "-", count: 72) + "\n"
        // The last section gives the COPYRIGHT file of the Rust standard library (musicindex-lib 1e8c505).
        let stdParts = notices.components(separatedBy: "\n\(rustStandardLibrary)\n---------------------\n")
        if stdParts.count > 1 {
            let body = stdParts[1].trimmingCharacters(in: .newlines)
            let version = body.range(of: #"rustc [0-9][0-9.]*"#, options: .regularExpression)
                .map { String(body[$0].dropFirst("rustc ".count)) }
            // The text says that the library is "dual-licensed under Apache 2.0 and MIT terms".
            parsed.standardLibrary = LicenseEntry(
                name: appText("Rust standard library"), version: version, license: "MIT OR Apache-2.0", sourceAddress: nil,
                texts: [LicenseText(title: "COPYRIGHT-library", body: body)]
            )
        }
        let parts = stdParts[0].components(separatedBy: "\nLicense texts\n-------------\n")
        let lines = parts[0].components(separatedBy: "\n")
        for (index, line) in lines.enumerated() where index + 2 < lines.count {
            let license = lines[index + 1], source = lines[index + 2]
            guard !line.hasPrefix(" "), line.split(separator: " ").count == 2,
                  license.hasPrefix("  License: "), source.hasPrefix("  Source: ") else { continue }
            parsed.crates[line] = (String(license.dropFirst("  License: ".count)),
                                   String(source.dropFirst("  Source: ".count)))
        }
        guard parts.count > 1 else { return parsed }
        // The build removes the last newline of the file, so the last separator has no newline after it.
        for block in (parts[1] + "\n").components(separatedBy: separator) {
            let blockLines = block.trimmingCharacters(in: .newlines).components(separatedBy: "\n")
            guard blockLines.first == "This text applies to:" else { continue } // Log text
            var users: [(crate: String, file: String)] = []
            var index = 1
            while index < blockLines.count, blockLines[index].hasPrefix("  ") {
                let user = blockLines[index].trimmingCharacters(in: .whitespaces)
                if let open = user.range(of: " (", options: .backwards), user.hasSuffix(")") {
                    users.append((String(user[..<open.lowerBound]),
                                  String(user[open.upperBound...].dropLast())))
                }
                index += 1
            }
            let body = blockLines[index...].joined(separator: "\n").trimmingCharacters(in: .newlines)
            for user in users {
                parsed.texts[user.crate, default: []].append(LicenseText(title: user.file, body: body))
            }
        }
        return parsed
    }
}
