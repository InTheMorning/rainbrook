import XCTest
@testable import RainbrookCore

/// The wait of a station play (ADR 0058) uses `ValueUpdates.wait`.
@MainActor
final class ValueUpdatesTests: XCTestCase {
    func testAWaitEndsAtOnceWhenTheValueMeetsTheCondition() async {
        let updates = ValueUpdates<String?>(nil)
        await updates.wait { $0 != "station-a" }
    }

    func testAWaitEndsAtAChange() async {
        let updates = ValueUpdates<String?>("station-a")
        let wait = started(updates)
        await Task.yield()
        updates.send(nil)
        await wait.value
    }

    /// The listener can play the same station again before the first wait gets its turn.
    func testAWaitEndsAtAChangeThatALaterChangeReplaces() async {
        let updates = ValueUpdates<String?>("station-a")
        let wait = started(updates)
        await Task.yield()
        updates.send(nil)
        updates.send("station-a")
        await wait.value
    }

    func testACancelledTaskEndsTheWait() async {
        let updates = ValueUpdates<String?>("station-a")
        let wait = started(updates)
        await Task.yield()
        wait.cancel()
        await wait.value
        XCTAssertEqual(updates.value, "station-a")
    }

    private func started(_ updates: ValueUpdates<String?>) -> Task<Void, Never> {
        Task { await updates.wait { $0 != "station-a" } }
    }
}
