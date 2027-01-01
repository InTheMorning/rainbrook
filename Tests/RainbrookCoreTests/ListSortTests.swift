import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class ListSortTests: XCTestCase {
    private struct Row: ListSortable, Equatable {
        let sortName: String
        var sortDateForDisplay: Date? = nil
    }

    func testNaturalNameOrderInBothDirections() {
        let rows = [Row(sortName: "Track 15"), Row(sortName: "Track 2"), Row(sortName: "Track 1")]
        XCTAssertEqual(ListOrder.sorted(rows, by: .aToZ).map(\.sortName), ["Track 1", "Track 2", "Track 15"])
        XCTAssertEqual(ListOrder.sorted(rows, by: .zToA).map(\.sortName), ["Track 15", "Track 2", "Track 1"])
    }

    func testDatesKeepTiesInInputOrderAndMissingDatesLast() {
        let early = Date(timeIntervalSince1970: 10)
        let late = Date(timeIntervalSince1970: 20)
        let rows = [
            Row(sortName: "Missing 1"), Row(sortName: "Late 1", sortDateForDisplay: late),
            Row(sortName: "Early", sortDateForDisplay: early), Row(sortName: "Late 2", sortDateForDisplay: late),
            Row(sortName: "Missing 2")
        ]
        XCTAssertEqual(ListOrder.sorted(rows, by: .newest).map(\.sortName),
                       ["Late 1", "Late 2", "Early", "Missing 1", "Missing 2"])
        XCTAssertEqual(ListOrder.sorted(rows, by: .oldest).map(\.sortName),
                       ["Early", "Late 1", "Late 2", "Missing 1", "Missing 2"])
        let sections = ListOrder.letterSections(rows, by: .newest)
        XCTAssertEqual(sections.map(\.letter), [""])
        XCTAssertEqual(sections.first?.rows, ListOrder.sorted(rows, by: .newest))
        XCTAssertEqual(ListOrder.letterSections(rows, by: .oldest).first?.rows, ListOrder.sorted(rows, by: .oldest))
    }

    func testLetterSectionOrderInBothDirections() {
        let rows = [Row(sortName: "2 Live"), Row(sortName: "Beta"), Row(sortName: "alpha")]
        let ascending = ListOrder.letterSections(rows, by: .aToZ)
        XCTAssertEqual(ascending.map(\.letter), ["#", "A", "B"])
        XCTAssertEqual(ascending.flatMap(\.rows).map(\.sortName), ["2 Live", "alpha", "Beta"])
        let descending = ListOrder.letterSections(rows, by: .zToA)
        XCTAssertEqual(descending.map(\.letter), ["B", "A", "#"])
        XCTAssertEqual(descending.flatMap(\.rows).map(\.sortName), ["Beta", "alpha", "2 Live"])
    }

    func testLettersFoldDiacriticsAndGroupOtherCharacters() {
        let rows = ["Été", "E\u{301}clair", "élan", "", "!Title", "東京", "🎵 Song", "ß", " alpha", "Øystein"].map { Row(sortName: $0) }
        let sections = ListOrder.letterSections(rows, by: .aToZ)
        XCTAssertEqual(sections.map(\.letter), ["#", "A", "E", "O", "S"], "Stophammer ADR 0090 §2: use headingLetter(orderKey()).")
        XCTAssertEqual(sections.map(\.rows.count), [4, 1, 3, 1, 1])
    }

    func testSectionsSortTheirRowsNaturally() {
        let rows = [Row(sortName: "Track 15"), Row(sortName: "Track 2"), Row(sortName: "Beta")]
        XCTAssertEqual(ListOrder.letterSections(rows, by: .aToZ).last?.rows.map(\.sortName), ["Track 2", "Track 15"])
        XCTAssertEqual(ListOrder.letterSections(rows, by: .zToA).first?.rows.map(\.sortName), ["Track 15", "Track 2"])
    }

    func testPresortedSectionsKeepEveryRowInTheSuppliedOrder() {
        let rows = ["ä", "a", "Ø", "O", "ß", "ss"].map { Row(sortName: $0) }
        for sort in ListSort.allCases {
            let sections = ListOrder.letterSections(rows, by: sort, presorted: true)
            XCTAssertEqual(sections.flatMap(\.rows), rows)
        }
        let sections = ListOrder.letterSections(rows, by: .aToZ, presorted: true)
        XCTAssertEqual(sections.map(\.letter), ["A", "O", "S"])
        XCTAssertEqual(sections.first?.rows.map(\.sortName), ["ä", "a"])
    }

    func testRelevanceKeepsInputOrder() {
        let rows = [Row(sortName: "Zulu"), Row(sortName: "Alpha")]
        XCTAssertEqual(ListOrder.sorted(rows, by: .relevance), rows)
        XCTAssertEqual(ListSort.relevance.rawValue, "relevance")
        XCTAssertFalse(ListSort.allCases.contains(.relevance))
    }

    func testEmptyLists() {
        let rows: [Row] = []
        for sort in ListSort.allCases {
            XCTAssertTrue(ListOrder.sorted(rows, by: sort).isEmpty)
        }
        XCTAssertTrue(ListOrder.letterSections(rows, by: .aToZ).isEmpty)
        XCTAssertTrue(ListOrder.letterSections(rows, by: .zToA).isEmpty)
        XCTAssertEqual(ListOrder.letterSections(rows, by: .newest).map(\.letter), [""])
    }
}
