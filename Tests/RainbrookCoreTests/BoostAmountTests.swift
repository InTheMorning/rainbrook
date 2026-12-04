import Foundation
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0114 R-AMOUNT-1 to R-AMOUNT-5 and R-VALUE-4 item 9: Rainbrook passes each case of the copy of the case file.
final class BoostAmountTests: XCTestCase {
    func testCaseFileMatches() throws {
        let url = Bundle.module.url(forResource: "amounts", withExtension: "json", subdirectory: "Vectors/musicindex-lib")!
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let cases = try XCTUnwrap(root["cases"] as? [[String: Any]])
        XCTAssertFalse(cases.isEmpty, "musicindex ADR 0114 R-VALUE-4 item 8: the case file has no case.")
        var failures: [String] = []
        for item in cases {
            let name = item["name"] as? String ?? "unnamed"
            func entries(_ key: String) -> [BoostAmount.Entry] {
                ((item[key] as? [[String: Any]]) ?? []).map { row in
                    let share = row["share"] as? String
                    return .init(share: share.flatMap(BoostAmount.parseShare), fee: row["fee"] as? Bool ?? false)
                }
            }
            let songs: [BoostAmount.SongBlock] = ((item["songs"] as? [[String: Any]]) ?? []).map { row in
                BoostAmount.SongBlock(remotePercentage: row["remote_percentage"] as? Double, entries: ((row["entries"] as? [[String: Any]]) ?? []).map { BoostAmount.Entry(share: ($0["share"] as? String).flatMap(BoostAmount.parseShare), fee: $0["fee"] as? Bool ?? false) })
            }
            let payment = BoostAmount.Payment(amountMsat: UInt64(item["amount_msat"] as? Int ?? 0), appPercents: item["app_percents"] as? [Double] ?? [], episode: entries("episode"), songs: songs)
            do {
                let actual = try BoostAmount.split(payment)
                guard let expected = item["parts_msat"] as? [String: Any] else { failures.append(name); continue }
                let app = expected["app"] as? [UInt64] ?? []
                let episode = expected["episode"] as? [UInt64] ?? []
                let songs = (expected["songs"] as? [[UInt64]]) ?? []
                let total = (actual.app + actual.episode + actual.songs.flatMap { $0 }).reduce(UInt64(0), +)
                if actual.app != app || actual.episode != episode || actual.songs != songs || total > payment.amountMsat { failures.append(name) }
            } catch { if item["error"] as? String != (error as? BoostAmount.Failure == .appPercent ? "app_percent" : "remote_percentage") { failures.append(name) } }
        }
        XCTAssertTrue(failures.isEmpty, "Mismatched cases: \(failures.joined(separator: ", "))")
        let names = cases.compactMap { $0["name"] as? String }
        for prefix in ["R-AMOUNT-1", "R-AMOUNT-2 item 3", "R-AMOUNT-3 item 3", "R-AMOUNT-4 item 4", "R-AMOUNT-5"] {
            XCTAssertTrue(names.contains { $0.hasPrefix(prefix) }, "Missing \(prefix)")
        }
    }

    func testWholeSats() {
        XCTAssertEqual([0, 999, 1000, 42750, 812250].map(BoostAmount.wholeSats), [0, 0, 1, 42, 812])
    }
}
