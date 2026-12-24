import Foundation
import Testing
@testable import RainbrookCore

struct EarlyCoversTests {
    @Test func selectsTenRowsInEitherDirection() {
        var rows = EarlyCoverRows<Int>()
        rows.setRows(Array(0..<40))
        #expect(next(&rows).isEmpty)
        // A list can report its first rows from the bottom to the top.
        rows.appeared(21)
        rows.appeared(20)
        #expect(next(&rows) == Array(22...31))
        rows.appeared(19)
        #expect(next(&rows) == Array((9...18).reversed()))
        rows.appeared(20)
        #expect(next(&rows) == Array((9...18).reversed()))
    }

    @Test func stopsAtTheEndsAndKeepsVisibleIDsWhenRowsChange() {
        var rows = EarlyCoverRows<Int>()
        rows.setRows(Array(0..<40))
        rows.appeared(35)
        #expect(next(&rows) == [36, 37, 38, 39])
        rows.appeared(39)
        #expect(next(&rows).isEmpty)
        rows.appeared(2)
        rows.disappeared(35)
        rows.disappeared(39)
        #expect(next(&rows) == [1, 0])
        rows.setRows([45, 1, 2, 7])
        #expect(next(&rows) == [1, 45])
        rows.setRows([45, 1, 7])
        #expect(next(&rows).isEmpty)
        rows.appeared(7)
        rows.disappeared(7)
        #expect(next(&rows).isEmpty)
    }

    @Test func acceptsTheSameIDTwoTimes() {
        var rows = EarlyCoverRows<Int>()
        rows.setRows([1, 2, 1, 3])
        rows.appeared(1)
        #expect(next(&rows) == [2, 1, 3])
    }

    @MainActor
    @Test func startsInOrderAndCancelsOnlyRequestsThatLeave() async {
        let first = request("first")
        let second = request("second")
        let third = request("third")
        let privateCover = request("private", source: .privateFeed)
        let relayCover = request("relay", source: .relay)
        let (starts, started) = AsyncStream<CoverRequest>.makeStream()
        let (stops, stopped) = AsyncStream<CoverRequest>.makeStream()
        var start = starts.makeAsyncIterator()
        var stop = stops.makeAsyncIterator()
        let loader = EarlyCovers { request in
            started.yield(request)
            try? await Task.sleep(for: .seconds(60))
            stopped.yield(request)
        }

        loader.update([first, first, privateCover, relayCover, second], isConstrained: false)
        #expect(await start.next() == first.copy)
        #expect(await start.next() == second.copy)
        loader.update([second, third], isConstrained: false)
        #expect(await stop.next() == first.copy)
        #expect(await start.next() == third.copy)
        loader.update([], isConstrained: false)
        let canceled = await [stop.next(), stop.next()].compactMap { $0 }
        #expect(Set(canceled) == Set([second.copy!, third.copy!]))
    }

    @MainActor
    @Test func waitsForPathAndStopsInLowDataMode() async {
        let first = request("first")
        let second = request("second")
        let (starts, started) = AsyncStream<CoverRequest>.makeStream()
        let (stops, stopped) = AsyncStream<CoverRequest>.makeStream()
        var start = starts.makeAsyncIterator()
        var stop = stops.makeAsyncIterator()
        var startedRequests: [CoverRequest] = []
        let loader = EarlyCovers { request in
            startedRequests.append(request)
            started.yield(request)
            try? await Task.sleep(for: .seconds(60))
            stopped.yield(request)
        }

        loader.update([first], isConstrained: nil)
        await Task.yield()
        #expect(startedRequests.isEmpty)
        loader.setConstrained(true)
        await Task.yield()
        #expect(startedRequests.isEmpty)

        loader.setConstrained(false)
        #expect(await start.next() == first.copy)
        loader.setConstrained(true)
        #expect(await stop.next() == first.copy)

        loader.update([second], isConstrained: true)
        await Task.yield()
        #expect(startedRequests == [first.copy!])
        loader.setConstrained(false)
        #expect(await start.next() == second.copy)
        loader.setConstrained(nil)
        #expect(await stop.next() == second.copy)
    }

    private func next(_ rows: inout EarlyCoverRows<Int>) -> [Int] {
        rows.updateDirection()
        return rows.next
    }

    private func request(_ name: String, source: CoverSource = .index) -> CoverRequest {
        CoverRequest(cover: Cover("https://example.com/\(name)", source: source)!, side: 192)
    }
}
