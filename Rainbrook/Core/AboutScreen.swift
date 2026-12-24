import Foundation

/// musicindex ADR 0145 R-ABOUT-2 item 4: the addresses of the About screen. They are only in this file.
public enum AboutLinks {
    public static let reportAddress = "privacy@musicindex.org"
    public static let privacyPolicy = URL(string: "https://musicindex.org/rainbrook/privacy")!
    public static let support = URL(string: "https://musicindex.org/rainbrook/support")!
    public static let sourceCode = URL(string: "https://github.com/InTheMorning/rainbrook")!
    /// The source of musicindex-lib. The Licenses screen shows it in the musicindex-lib row.
    public static let libSourceCode = URL(string: "https://github.com/InTheMorning/musicindex-lib")!
}

/// musicindex ADR 0145 R-ABOUT-1 item 4: a row of the About screen.
public struct AboutRow: Equatable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable { case privacyPolicy, support, sourceCode, licenses }
    public let kind: Kind
    public let title: String
    /// The page that the row opens in the browser. The Licenses row has none, because it opens a screen.
    public let url: URL?

    public var accessibilityID: String {
        switch kind {
        case .privacyPolicy: "aboutRow-Privacy Policy"
        case .support: "aboutRow-Support"
        case .sourceCode: "aboutRow-Source Code"
        case .licenses: "aboutRow-Licenses"
        }
    }
}

/// musicindex ADR 0145 R-ABOUT-1: the About screen.
public enum AboutScreen {
    /// The title of the screen and of its row on the Settings root (item P1).
    public static let title = appText("About")
    /// Item P3.
    public static let footer = appText("Rainbrook is free software under the GNU AGPL 3.0.")

    /// Item P2, in the sequence of R-ABOUT-1 item 4.
    public static let rows: [AboutRow] = [
        .init(kind: .privacyPolicy, title: appText("Privacy Policy"), url: AboutLinks.privacyPolicy),
        .init(kind: .support, title: appText("Support"), url: AboutLinks.support),
        .init(kind: .sourceCode, title: appText("Source Code"), url: AboutLinks.sourceCode),
        .init(kind: .licenses, title: Licenses.title, url: nil)
    ]
}
