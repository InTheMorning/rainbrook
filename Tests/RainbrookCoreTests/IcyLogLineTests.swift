import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class IcyLogLineTests: XCTestCase {
    private func icy(_ text: String = "Artist - Track", playID: String? = nil, frame: Bool = false) -> IcyText {
        IcyText(text: text, titleAlone: nil, segmentFrame: frame ? SegmentFrame(playId: playID) : nil)
    }

    func testFirstTextAndConsecutiveRepeats() {
        var log = IcyLogLine()
        XCTAssertEqual(log.line(for: icy()), "ICY: Artist - Track")
        XCTAssertNil(log.line(for: icy()))
        XCTAssertEqual(log.line(for: icy("Other")), "ICY: Other")
        XCTAssertEqual(log.line(for: icy()), "ICY: Artist - Track")
    }

    func testSegmentPlayIDChanges() {
        var log = IcyLogLine()
        XCTAssertEqual(log.line(for: icy(playID: "one", frame: true)), "ICY: Artist - Track, segment one")
        XCTAssertNil(log.line(for: icy(playID: "one", frame: true)))
        XCTAssertEqual(log.line(for: icy(playID: "two", frame: true)), "ICY: Artist - Track, segment two")
        XCTAssertEqual(log.line(for: icy("Other", playID: "two", frame: true)), "ICY: Other, segment two")
    }

    func testNullPlayIDAndFramePresenceUseSameIdentity() {
        var log = IcyLogLine()
        XCTAssertEqual(log.line(for: icy(frame: true)), "ICY: Artist - Track, segment null")
        XCTAssertNil(log.line(for: icy()))
        XCTAssertEqual(log.line(for: icy(playID: "one", frame: true)), "ICY: Artist - Track, segment one")
        XCTAssertEqual(log.line(for: icy()), "ICY: Artist - Track")
    }

    func testNewLogRecordsFirstTextAgainIncludingEmptyText() {
        var log = IcyLogLine()
        XCTAssertEqual(log.line(for: icy("")), "ICY: ")
        XCTAssertNil(log.line(for: icy("")))
        log = IcyLogLine()
        XCTAssertEqual(log.line(for: icy("")), "ICY: ")
    }
}
