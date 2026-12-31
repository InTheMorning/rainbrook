import Foundation
import XCTest
@testable import RainbrookCore

final class NetworkPathSummaryTests: XCTestCase {
    func testDownloadNetworkUsesSatisfactionAndCost() {
        XCTAssertEqual(NetworkPathSummary(isSatisfied: false, interfaces: [], isExpensive: true).downloadNetwork, .none)
        XCTAssertEqual(NetworkPathSummary(isSatisfied: true, interfaces: [], isExpensive: true).downloadNetwork, .metered)
        XCTAssertEqual(NetworkPathSummary(isSatisfied: true, interfaces: [], isConstrained: true).downloadNetwork, .notMetered)
        XCTAssertEqual(NetworkPathSummary(isSatisfied: true, interfaces: []).downloadNetwork, .notMetered)
    }

    func testShouldReconnectGivesFalseFromNilToSatisfied() {
        let new = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        XCTAssertFalse(NetworkPathSummary.shouldReconnect(from: nil, to: new))
    }

    func testShouldReconnectGivesTrueFromUnsatisfiedToSatisfied() {
        let old = NetworkPathSummary(isSatisfied: false, interfaces: [])
        let new = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        XCTAssertTrue(NetworkPathSummary.shouldReconnect(from: old, to: new))
    }

    func testShouldReconnectGivesFalseFromSatisfiedToSatisfiedWithSameInterfaces() {
        let old = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        let new = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        XCTAssertFalse(NetworkPathSummary.shouldReconnect(from: old, to: new))
    }

    func testShouldReconnectGivesTrueFromSatisfiedToSatisfiedWithDifferentInterfaces() {
        let old = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        let new = NetworkPathSummary(isSatisfied: true, interfaces: ["pdp_ip0"])
        XCTAssertTrue(NetworkPathSummary.shouldReconnect(from: old, to: new))
    }

    func testShouldReconnectGivesFalseForAnyChangeToUnsatisfied() {
        let old = NetworkPathSummary(isSatisfied: true, interfaces: ["en0"])
        let new = NetworkPathSummary(isSatisfied: false, interfaces: ["pdp_ip0"])
        XCTAssertFalse(NetworkPathSummary.shouldReconnect(from: old, to: new))
    }
}
