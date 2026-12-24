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
        rows.appeared(2)
        rows.disappeared(1)
        #expect(next(&rows) == [1, 3])
        rows.appeared(1)
        #expect(next(&rows) == [3])
        rows.setRows([1, 2, 1, 3, 4])
        #expect(next(&rows) == [3, 4])
        rows.disappeared(2)
        #expect(next(&rows) == [3, 4])
    }

    /// ADR 0049 item 27: a fast scroll removes all visible rows before the next rows appear.
    @Test func keepsTheDirectionWhenNoRowShowsForATime() {
        var rows = EarlyCoverRows<Int>()
        rows.setRows(Array(0..<80))
        for row in 50...55 { rows.appeared(row) }
        #expect(next(&rows) == Array(56...65))
        for row in 50...55 { rows.disappeared(row) }
        #expect(next(&rows).isEmpty)
        for row in 20...25 { rows.appeared(row) }
        #expect(next(&rows) == Array((10...19).reversed()))
    }

    private struct Tile: Identifiable { let id: Int }

    /// ADR 0049 items 26 and 28: a row of a grid has two tiles, and a tile uses its own side.
    @MainActor
    @Test func aGridLoadsTenRowsOfTwoTilesWithTheSideOfTheTile() async {
        var loaded: [CoverRequest] = []
        let state = EarlyCoverListState { loaded.append($0) }
        let pairs = TilePair.pairs((0..<40).map(Tile.init))
        let rows = pairs.map { pair in
            pair.earlyCoverRow(section: "") { tile, width, scale in
                EarlyCoverRow.artwork(.image(Cover("https://example.com/\(tile.id)", source: .index)!), width: width, scale: scale)
            }
        }
        state.configure(rows: rows, scale: 3, isShown: true, isConstrained: false)
        state.appeared(rows[0].id)
        await settle()
        #expect(loaded.isEmpty)
        state.measuredTile(170)
        await settle()
        #expect(loaded.map(\.cover.address) == (2..<22).map { "https://example.com/\($0)" })
        #expect(loaded.allSatisfy { $0.kind == .copy && $0.side == 512 })
        #expect(EarlyCoverRow.artwork(.mosaic([Cover("https://example.com/cell", source: .index), nil]),
                                      width: 128, scale: 3).map(\.side) == [192])
    }

    /// ADR 0049 item 27: the ZStack of the browse tabs keeps each list, but only the list that shows loads early.
    @MainActor
    @Test func aHiddenListLoadsNothing() async {
        var loaded: [CoverRequest] = []
        let state = EarlyCoverListState { loaded.append($0) }
        let rows = EarlyCoverRow.rows((0..<30).map(Tile.init), id: \.id) {
            Cover("https://example.com/\($0.id)", source: .index)
        }
        state.configure(rows: rows, scale: 3, isShown: false, isConstrained: false)
        state.appeared(rows[0].id)
        await settle()
        #expect(loaded.isEmpty)
        state.configure(rows: rows, scale: 3, isShown: true, isConstrained: false)
        await settle()
        #expect(loaded.map(\.cover.address) == (1...10).map { "https://example.com/\($0)" })
        #expect(loaded.allSatisfy { $0.side == 192 })
    }

    /// ADR 0049 item 30: a row that appears keeps its early load. A row that a fast scroll passes loses it.
    @MainActor
    @Test func aRowThatAppearsKeepsItsLoadAndAFastScrollStopsTheOthers() async {
        var stopped: Set<String> = []
        let state = EarlyCoverListState { request in
            try? await Task.sleep(for: .seconds(60))
            stopped.insert(request.cover.address)
        }
        let rows = EarlyCoverRow.rows((0..<60).map(Tile.init), id: \.id) {
            Cover("https://example.com/\($0.id)", source: .index)
        }
        state.configure(rows: rows, scale: 3, isShown: true, isConstrained: false)
        state.appeared(rows[0].id)
        await settle()
        state.disappeared(rows[0].id)
        state.appeared(rows[1].id)
        await settle()
        #expect(stopped.isEmpty)
        state.disappeared(rows[1].id)
        state.appeared(rows[30].id)
        while stopped.count < 11 { await Task.yield() }
        #expect(stopped == Set((1...11).map { "https://example.com/\($0)" }))
        state.configure(rows: [], scale: 3, isShown: true, isConstrained: false)
    }

    @MainActor
    private func settle() async {
        for _ in 0..<50 { await Task.yield() }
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
        loader.update([], visible: [first, second], isConstrained: false)
        #expect(await stop.next() == third.copy)
        loader.update([request("last")], isConstrained: false)
        #expect(await stop.next() == second.copy)
        // The visible first row started no early load, so the next start is the last request.
        #expect(await start.next() == request("last").copy)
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
