import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0145 R-ABOUT-1 to R-ABOUT-3.
final class AboutScreenTests: XCTestCase {
    /// R-ABOUT-1 item 4 and R-ABOUT-2: the five rows, in sequence, with their addresses.
    func testAboutRowsAndAddresses() {
        XCTAssertEqual(AboutScreen.title, "About")
        XCTAssertEqual(AboutScreen.rows.map(\.kind), [.privacyPolicy, .support, .contentConcern, .sourceCode, .licenses])
        XCTAssertEqual(AboutScreen.rows.map(\.title), [
            "Privacy Policy", "Support", "Report a Content Concern", "Source Code", "Licenses"
        ])
        XCTAssertEqual(AboutScreen.rows.map(\.value), [nil, nil, "privacy@musicindex.org", nil, nil])
        XCTAssertEqual(AboutScreen.rows.map(\.url?.absoluteString), [
            "https://musicindex.org/rainbrook/privacy",
            "https://musicindex.org/rainbrook/support",
            "mailto:privacy@musicindex.org",
            "https://github.com/InTheMorning/rainbrook",
            nil
        ])
        XCTAssertEqual(AboutScreen.footer, "Rainbrook is free software under the GNU AGPL 3.0.")
    }

    /// R-ABOUT-3 item 4: the build wrote the crate list from cargo tree of the pinned musicindex-ffi for the iOS
    /// targets. The screen has one row for each of those crates after the two first rows (item 3), sorted by name
    /// (item 5), and each crate row has its license and at least one text (item 1).
    func testLicensesListMatchesTheDependencyTree() {
        let entries = Licenses.all
        XCTAssertFalse(ThirdPartyNotices.iosCrates.isEmpty)
        // The two first rows, each crate, and the Rust standard library.
        XCTAssertEqual(entries.count, ThirdPartyNotices.iosCrates.count + 3)
        XCTAssertEqual(entries[0].name, "Rainbrook")
        XCTAssertEqual(entries[1].name, "musicindex-lib")
        for entry in entries.prefix(2) {
            XCTAssertEqual(entry.license, "AGPL-3.0-only with LICENSE-EXCEPTION")
            XCTAssertEqual(entry.texts.map(\.title), ["LICENSE", "LICENSE-EXCEPTION"])
            XCTAssertTrue(entry.texts[0].body.contains("GNU AFFERO GENERAL PUBLIC LICENSE"))
            XCTAssertFalse(entry.texts[1].body.isEmpty)
        }
        let packages = Array(entries.dropFirst(2))
        let std = packages.filter { $0.name == Licenses.rustStandardLibrary }
        XCTAssertEqual(std.count, 1)
        XCTAssertNotNil(std.first?.version)
        XCTAssertTrue(std.first?.texts.first?.body.contains("Rust Standard Library") ?? false)
        XCTAssertEqual(Set(packages.map(\.id)).subtracting(std.map(\.id)), Set(ThirdPartyNotices.iosCrates))
        XCTAssertEqual(packages.map { $0.name.lowercased() }, packages.map { $0.name.lowercased() }.sorted())
        for package in packages {
            XCTAssertNotEqual(package.license, "Unknown", package.id)
            XCTAssertFalse(package.texts.isEmpty, "\(package.id) has no license text")
        }
    }

    /// R-ABOUT-3 item 2: an MPL-2.0 package shows the address of its source.
    func testMplPackagesShowTheirSource() throws {
        let mpl = Licenses.all.dropFirst(2).filter { $0.license.contains("MPL-2.0") }
        XCTAssertFalse(mpl.isEmpty)
        for package in mpl {
            let source = try XCTUnwrap(package.sourceAddress, package.id)
            XCTAssertTrue(source.hasPrefix("https://"), package.id)
        }
        XCTAssertTrue(Licenses.all.dropFirst(2).filter { !$0.license.contains("MPL-2.0") }
            .allSatisfy { $0.sourceAddress == nil })
    }

    /// The parser reads the format of `ffi/tests/third_party_notices.rs` of musicindex-lib.
    func testParserReadsCratesAndSharedTexts() {
        let dashes = String(repeating: "-", count: 72)
        let notices = """
        Header
        ======

        Crates
        ------

        zeta 1.0.0
          License: MIT
          Source: https://crates.io/crates/zeta/1.0.0

        alpha 2.0.0
          License: MPL-2.0
          Source: https://crates.io/crates/alpha/2.0.0

        License texts
        -------------

        This text applies to:
          zeta 1.0.0 (LICENSE-MIT)
          alpha 2.0.0 (standard MPL-2.0 text)

        Text one

        \(dashes)

        This text applies to:
          zeta 1.0.0 (NOTICE)

        Notice text

        \(dashes)

        Rust standard library
        ---------------------

        The binary contains the Rust standard library of rustc 1.93.1 (01f6ddf75 2026-02-11).

        Std text
        """
        let entries = Licenses.entries(notices: notices, crates: ["zeta 1.0.0", "alpha 2.0.0"]).dropFirst(2)
        XCTAssertEqual(entries.map(\.id), ["alpha 2.0.0", "Rust standard library 1.93.1", "zeta 1.0.0"])
        XCTAssertEqual(entries.map(\.license), ["MPL-2.0", "MIT OR Apache-2.0", "MIT"])
        XCTAssertEqual(entries.map(\.sourceAddress), ["https://crates.io/crates/alpha/2.0.0", nil, nil])
        XCTAssertTrue(entries.dropFirst().first?.texts.first?.body.hasSuffix("Std text") ?? false)
        XCTAssertEqual(entries.last?.texts, [LicenseText(title: "LICENSE-MIT", body: "Text one"),
                                             LicenseText(title: "NOTICE", body: "Notice text")])
        XCTAssertEqual(entries.first?.texts.map(\.title), ["standard MPL-2.0 text"])
    }
}
