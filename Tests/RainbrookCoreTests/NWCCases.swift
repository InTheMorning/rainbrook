import Foundation
import XCTest

/// The signed events of `nwc/cases/nwc-cases.json` of musicindex-lib at the pinned revision dfc359e
/// (musicindex ADR 0123 R-NWC-2). The wallet secret is 3, the client secret is 5, and a different key has the
/// secret 7. Each response refers to the request id `NWCCases.requestEventID`.
struct NWCCases: Decodable {
    struct EventCase: Decodable {
        let name: String
        let uri: String
        let event: String
    }

    /// The request id that each response case refers to.
    static let requestEventID = String(repeating: "1f", count: 32)

    let wallet_infos: [EventCase]
    let responses: [EventCase]

    static func load() throws -> NWCCases {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "nwc-cases", withExtension: "json", subdirectory: "Vectors/musicindex-lib"
        ))
        return try JSONDecoder().decode(NWCCases.self, from: Data(contentsOf: url))
    }

    func walletInfo(_ name: String) throws -> EventCase {
        try XCTUnwrap(wallet_infos.first { $0.name == name }, "No wallet information case \(name).")
    }

    func response(_ name: String) throws -> EventCase {
        try XCTUnwrap(responses.first { $0.name == name }, "No response case \(name).")
    }
}
