import Foundation
import XCTest
@testable import RainbrookCore

final class AutoBoostLineTests: XCTestCase {
    // ADR 0036 §The signals items 1 and 2.
    func testBeforeTextConditionsAndPrecedence() {
        func line(_ enabled: Bool = true, _ amount: AutoBoostAmount = .amount(100), _ value: Bool? = true,
                  _ played: Double = 34, _ threshold: Double = 60) -> String? {
            AutoBoostLine.before(enabled: enabled, amount: amount, hasValue: value,
                                 playedSeconds: played, thresholdSeconds: threshold)
        }
        XCTAssertEqual(line(false, .notPermitted, nil), "Auto-boost is off")
        XCTAssertNil(line(true, .notPermitted, false))
        let targets: [(BoostOverrideTarget, String)] = [
            (.release(feedGuid: "f"), "release"), (.artistName(key: "a"), "artist"),
            (.artistPublisher(feedGuid: "p"), "artist"), (.station(id: UUID()), "station")
        ]
        for (target, name) in targets {
            XCTAssertEqual(line(true, .never(target), nil), "Auto-boost is off for this \(name)")
            XCTAssertEqual(BoostStatusText.text(for: .never(target)), "No boost. Auto-boost is off for this \(name).")
        }
        XCTAssertNil(line(true, .amount(100), nil))
        XCTAssertEqual(line(true, .amount(100), false), "No auto-boost. This track has no recipient.")
        XCTAssertEqual(line(), "100 sats when this song ends, after 0:26 more")
        XCTAssertEqual(line(true, .amount(250), true, 33.1), "250 sats when this song ends, after 0:27 more")
        XCTAssertEqual(line(true, .amount(100), true, 0, 125), "100 sats when this song ends, after 2:05 more")
        XCTAssertEqual(line(true, .amount(100), true, 60), "100 sats when this song ends")
        XCTAssertEqual(line(true, .amount(100), true, 61), "100 sats when this song ends")
        XCTAssertEqual(line(true, .amount(100), true, 0, 0), "100 sats when this song ends")
    }

    // ADR 0036 §The signals items 3 and 4.
    func testAfterWithAndWithoutRecipientNames() {
        let result = BoostResult(parts: [])
        XCTAssertEqual(AutoBoostLine.after(title: "Song", amountSats: 100, recipients: ["A", "B"], result: result),
                       "Song, 100 sats to A, B. The boost failed. No payment was sent.")
        XCTAssertEqual(AutoBoostLine.after(title: "Song", amountSats: 100, recipients: [], result: result),
                       "Song, 100 sats. The boost failed. No payment was sent.")
    }
}
