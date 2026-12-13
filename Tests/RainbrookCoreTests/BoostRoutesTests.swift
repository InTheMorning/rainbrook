import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostRoutesTests: XCTestCase {
    private let key = "035ad2c954" + String(repeating: "0", count: 48) + "85054b79"

    private func share(
        _ percent: Double, name: String? = "Name", split: Double? = nil, msat: Int64 = 1000,
        fee: Bool = false, address: RelayDestinationKind? = nil
    ) -> BoostShare {
        BoostShare(
            destination: RelayValueDestination(
                kind: address ?? .node(pubkey: key), name: name, split: split ?? percent,
                fee: fee, customKey: "7629169", customValue: "value"
            ),
            percent: percent, msat: msat
        )
    }

    func testNamesLineOfTheSharedExample() {
        let routes = BoostRoutes(shares: [
            share(40, name: "Music Side Project"), share(25, name: "HeyCitizenNode"),
            share(15, name: "aaa"), share(10), share(6), share(4)
        ])
        XCTAssertEqual(
            routes.namesLine,
            "Music Side Project 40.0 % · HeyCitizenNode 25.0 % · aaa 15.0 % · 3 more 20.0 %"
        )
    }

    func testGroupsAndSegmentsKeepFeesAfterRecipients() {
        let routes = BoostRoutes(shares: [
            share(50, name: "Fee", fee: true), share(20, name: "First"),
            share(30, name: "Largest"), share(0, name: "Zero")
        ])
        XCTAssertEqual(routes.groups.map(\.title), ["Recipients", "Fees"])
        XCTAssertEqual(routes.groups[0].rows.map(\.name), ["Largest", "First", "Zero"])
        XCTAssertEqual(routes.groups[1].rows.map(\.name), ["Fee"])
        XCTAssertEqual(routes.segments.map(\.name), ["Largest", "First", "Fee"])
        XCTAssertEqual(routes.segments.map(\.fee), [false, false, true])
        XCTAssertEqual(routes.segments.map(\.fraction), [0.3, 0.2, 0.5])
        XCTAssertEqual(routes.groups[1].rows[0].feeText, "50.0 % of the total")
        XCTAssertNil(routes.groups[0].rows[0].feeText)
        XCTAssertEqual(routes.namesLine, "Largest 30.0 % · First 20.0 % · Fee 50.0 %")
        XCTAssertEqual(routes.accessibilityName, "Largest 30.0 % · First 20.0 % · Fee 50.0 % fee")
    }

    func testTwentyNamedSegmentsAndOther() {
        let routes = BoostRoutes(shares: (0..<25).map { share(4, name: "Recipient \($0)") })
        XCTAssertEqual(routes.segments.count, 21)
        XCTAssertEqual(routes.segments.filter { !$0.isOther }.count, 20)
        XCTAssertEqual(routes.segments.last?.name, "Other")
        XCTAssertEqual(routes.segments.last?.rows.count, 5)
        XCTAssertEqual(routes.segments.last!.fraction, 0.2, accuracy: 0.000001)
        XCTAssertFalse(routes.segments.last!.fee)
        XCTAssertTrue(routes.accessibilityName.contains("Recipient 24 4.0 %"))
    }

    func testOneRemainingRecipientKeepsItsSegment() {
        let small = BoostRoutes(shares: [share(96), share(4)])
        XCTAssertEqual(small.segments.count, 2)
        XCTAssertFalse(small.segments.contains(where: \.isOther))
    }

    func testSmallRecipientsJoinOtherAtTenPercent() {
        let routes = BoostRoutes(shares: [share(90), share(4), share(3), share(3)])
        XCTAssertEqual(routes.segments.count, 2)
        XCTAssertTrue(routes.segments[1].isOther)
        XCTAssertEqual(routes.segments[1].rows.count, 3)
        XCTAssertEqual(routes.segments[1].fraction, 0.1, accuracy: 0.000001)
        let five = BoostRoutes(shares: [share(90), share(5), share(3), share(2)])
        XCTAssertEqual(five.segments.count, 3)
        XCTAssertFalse(five.segments[1].isOther)
    }

    func testLargestFeeIsNamedBeforeSmallRecipientsJoinOther() {
        let routes = BoostRoutes(shares: [share(4), share(3), share(3), share(90, name: "Fee", fee: true)])
        XCTAssertEqual(routes.segments.map(\.name), ["Fee", "Other"])
        XCTAssertTrue(routes.segments[0].fee)
        XCTAssertEqual(routes.namesLine, "Fee 90.0 % · 3 more 10.0 %")
    }

    func testAddressesAndRowTexts() {
        let routes = BoostRoutes(shares: [
            share(100.0 / 3, name: nil, split: 1, msat: 42_750),
            share(200.0 / 3, name: "alice@wallet.host", split: 2, address: .lightningAddress(name: "alice", host: "wallet.host"))
        ])
        let node = routes.groups[0].rows[1]
        XCTAssertEqual(node.name, key)
        XCTAssertEqual(node.fullAddress, key)
        XCTAssertEqual(node.shortAddress, "035ad2c954…85054b79")
        XCTAssertEqual(node.typeText, "Lightning node")
        XCTAssertEqual(node.percentageText, "33.3 %")
        XCTAssertEqual(node.satsText, "42.75")
        XCTAssertEqual(node.satsLabel, "42.75 sats")
        XCTAssertEqual(node.sharesText, "Shares: 1 of 3")
        XCTAssertEqual(node.fraction, 1.0 / 3, accuracy: 0.000001)
        XCTAssertEqual(node.share.destination.customKey, "7629169")
        XCTAssertEqual(node.share.destination.customValue, "value")
        let lightning = routes.groups[0].rows[0]
        XCTAssertEqual(lightning.fullAddress, "alice@wallet.host")
        XCTAssertEqual(lightning.shortAddress, lightning.fullAddress)
        XCTAssertEqual(lightning.typeText, "Lightning address")
        XCTAssertTrue(routes.namesLine.hasPrefix("alice 66.7 %"))
    }

    func testEmptyNamesUseFullAddressesAndRowsKeepZeroPayments() {
        let routes = BoostRoutes(shares: [
            share(50, name: "", msat: 0, address: .lightningAddress(name: "bob", host: "wallet.host")),
            share(50, name: "Second", msat: 1), share(0, name: "Zero", msat: 0)
        ])
        XCTAssertEqual(routes.groups[0].rows.map(\.name), ["bob@wallet.host", "Second", "Zero"])
        XCTAssertEqual(routes.groups[0].rows.map(\.satsText), ["0", "0.001", "0"])
        XCTAssertEqual(routes.namesLine, "bob 50.0 % · Second 50.0 %")
        XCTAssertEqual(routes.segments.count, 2)
    }

    func testShareDecimalsAndEmptyGroups() {
        let routes = BoostRoutes(shares: [share(100, split: 1.25, msat: 42_000, fee: true)])
        XCTAssertEqual(routes.groups[1].rows[0].sharesText, "Shares: 1.25 of 1.25")
        XCTAssertEqual(routes.groups[1].rows[0].satsText, "42")
        XCTAssertTrue(routes.groups[0].rows.isEmpty)
        XCTAssertEqual(routes.groups[0].emptyText, "No recipients.")
        let empty = BoostRoutes(shares: [])
        XCTAssertEqual(empty.groups.map(\.emptyText), ["No recipients.", "No fees."])
        XCTAssertTrue(empty.groups.allSatisfy { $0.rows.isEmpty })
        XCTAssertTrue(empty.segments.isEmpty)
        XCTAssertEqual(empty.namesLine, "")
        XCTAssertEqual(empty.accessibilityName, "")
    }
}
