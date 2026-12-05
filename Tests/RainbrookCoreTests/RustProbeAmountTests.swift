import Foundation
import XCTest
import RainbrookProbe

/// Probe (probe/rust-core only): the Rust function of musicindex-value passes each case of the amount case file
/// through the UniFFI bindings.
final class RustProbeAmountTests: XCTestCase {
    private struct CaseFile: Decodable {
        let cases: [Case]
    }

    private struct Case: Decodable {
        struct Entry: Decodable {
            let share: String
            let fee: Bool
        }

        struct Song: Decodable {
            let remote_percentage: Double?
            let entries: [Entry]
        }

        struct Parts: Decodable {
            let app: [UInt64]
            let episode: [UInt64]
            let songs: [[UInt64]]
        }

        let name: String
        let amount_msat: UInt64
        let app_percents: [Double]
        let episode: [Entry]
        let songs: [Song]
        let parts_msat: Parts?
        let error: String?
    }

    func testEachCaseOfTheCaseFile() throws {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "amounts", withExtension: "json", subdirectory: "Vectors/musicindex-lib")
        )
        let file = try JSONDecoder().decode(CaseFile.self, from: Data(contentsOf: url))
        XCTAssertFalse(file.cases.isEmpty, "musicindex ADR 0114 R-VALUE-4 item 8: the case file has no case.")
        for item in file.cases {
            let payment = ProbePayment(
                amountMsat: item.amount_msat,
                appPercents: item.app_percents,
                episode: item.episode.map { ProbeEntry(share: $0.share, fee: $0.fee) },
                songs: item.songs.map { song in
                    ProbeSongBlock(
                        remotePercentage: song.remote_percentage,
                        entries: song.entries.map { ProbeEntry(share: $0.share, fee: $0.fee) }
                    )
                }
            )
            do {
                let parts = try probeSplitAmount(payment: payment)
                let expected = try XCTUnwrap(item.parts_msat, "\(item.name): Rust gave parts, but the case expects an error.")
                XCTAssertEqual(parts.app, expected.app, item.name)
                XCTAssertEqual(parts.episode, expected.episode, item.name)
                XCTAssertEqual(parts.songs, expected.songs, item.name)
            } catch let error as ProbeAmountError {
                let name: String
                switch error {
                case .AppPercent: name = "app_percent"
                case .RemotePercentage: name = "remote_percentage"
                }
                XCTAssertEqual(name, item.error, item.name)
            }
        }
    }
}
