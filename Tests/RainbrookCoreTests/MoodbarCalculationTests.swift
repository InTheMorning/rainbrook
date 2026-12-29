import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The file has 1 s of 200 Hz, of 1,800 Hz and of 7,000 Hz.
final class MoodbarCalculationTests: XCTestCase {
    private let source = URL(string: "https://example.org/tones.mp3")!
    private var folder: URL!
    private var records: MoodbarRecords!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        records = MoodbarRecords(folder: folder.appendingPathComponent("records"))
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private actor Shown {
        var colors: [MoodbarColors] = []
        func add(_ value: MoodbarColors) { colors.append(value) }
    }

    private final class Reads: @unchecked Sendable {
        private let lock = NSLock()
        private var ranges: [Range<UInt64>] = []
        var all: [Range<UInt64>] { lock.withLock { ranges } }
        func add(_ range: Range<UInt64>) { lock.withLock { ranges.append(range) } }
    }

    private func tones() throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: "tones-vbr", withExtension: "mp3", subdirectory: "Vectors/musicindex-lib"))
    }

    private func calculation(_ data: Data, reads: Reads) -> MoodbarCalculation {
        MoodbarCalculation(source: source, length: UInt64(data.count), records: records) { range in
            reads.add(range)
            return data.subdata(in: Int(range.lowerBound)..<Int(range.upperBound))
        }
    }

    /// The index of the strongest color byte at a time.
    private func strongest(_ colors: MoodbarColors, at seconds: Double) -> Int? {
        let start = Int(seconds / MoodbarColors.stepSeconds) * 4
        guard start + 4 <= colors.rgba.count, colors.rgba[start + 3] > 0 else { return nil }
        let color = colors.rgba[start..<start + 3]
        return color.indices.max { color[$0] < color[$1] }.map { $0 - start }
    }

    func testAFileGivesItsColorsAndAStoredRecordNeedsNoNewRead() async throws {
        let shown = Shown()
        await MoodbarCalculation.start(file: try tones(), source: source, records: records) { await shown.add($0) }
        let last = await shown.colors.last
        let colors = try XCTUnwrap(last)
        XCTAssertEqual([0.5, 1.5, 2.5].map { strongest(colors, at: $0) }, [0, 1, 2])

        let reads = Reads(), again = Shown()
        await calculation(try Data(contentsOf: tones()), reads: reads).calculate(loaded: []) { await again.add($0) }
        XCTAssertEqual(reads.all, [])
        let stored = await again.colors
        XCTAssertEqual(stored, [colors])
    }

    func testOnlyLoadedRangesAreReadAndALaterRangeCompletesTheColors() async throws {
        let data = try Data(contentsOf: tones())
        let end = UInt64(data.count), middle = end / 2
        let reads = Reads(), shown = Shown()
        let part = calculation(data, reads: reads)
        await part.calculate(loaded: [0..<middle]) { await shown.add($0) }
        XCTAssertFalse(reads.all.isEmpty)
        XCTAssertTrue(reads.all.allSatisfy { $0.upperBound <= middle })
        let first = await shown.colors.last
        XCTAssertEqual(strongest(try XCTUnwrap(first), at: 0.5), 0)
        XCTAssertNil(strongest(try XCTUnwrap(first), at: 2.5))

        await part.calculate(loaded: [0..<middle, middle..<end]) { await shown.add($0) }
        let full = await shown.colors.last
        XCTAssertEqual(strongest(try XCTUnwrap(full), at: 2.5), 2)
    }

    func testACanceledCalculationStoresAPartThatTheNextOneContinues() async throws {
        let data = try Data(contentsOf: tones())
        let end = UInt64(data.count)
        let reads = Reads(), shown = Shown(), records = records!, source = source
        let task = Task {
            await MoodbarCalculation(source: source, length: end, records: records) { range in
                reads.add(range)
                if range.upperBound > end / 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return data.subdata(in: Int(range.lowerBound)..<Int(range.upperBound))
            }.calculate(loaded: [0..<end]) { _ in }
        }
        await task.value
        let next = Reads()
        await calculation(data, reads: next).calculate(loaded: [0..<end]) { await shown.add($0) }
        let all = await shown.colors
        XCTAssertEqual(strongest(try XCTUnwrap(all.first), at: 0.5), 0)
        XCTAssertEqual(strongest(try XCTUnwrap(all.last), at: 2.5), 2)
        XCTAssertLessThan(next.all.map(\.count).reduce(0, +), data.count)
    }

    func testRemovedRangesKeepTheirColorsAndAreNotReadAgain() async throws {
        let data = try Data(contentsOf: tones())
        let end = UInt64(data.count)
        let reads = Reads(), shown = Shown(), source = source, records = records!
        let part = MoodbarCalculation(source: source, length: end, records: records, showInterval: .zero) { range in
            reads.add(range)
            return data.subdata(in: Int(range.lowerBound)..<Int(range.upperBound))
        }
        let task = Task {
            await part.calculate(loaded: [0..<end]) { colors in
                await shown.add(colors)
                if colors.stepCount > 0 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        await task.value
        let before = reads.all
        let colors = await shown.colors.last
        XCTAssertGreaterThan(try XCTUnwrap(colors).stepCount, 0)

        let next = Shown()
        await part.calculate(loaded: []) { await next.add($0) }
        let remainingColors = await next.colors.last
        XCTAssertEqual(reads.all, before)
        XCTAssertEqual(remainingColors, colors)
    }

    func testARemovedRecordStartsANewCalculation() async throws {
        let data = try Data(contentsOf: tones())
        let loaded = [0..<UInt64(data.count)]
        let old = calculation(data, reads: Reads())
        await old.calculate(loaded: loaded) { _ in }
        let record = records.record(for: source)

        records.remove(source)
        records.store(try XCTUnwrap(record.data), for: source, revision: record.revision)
        XCTAssertNil(records.record(for: source).data)
        let reads = Reads()
        await calculation(data, reads: reads).calculate(loaded: loaded) { _ in }
        XCTAssertFalse(reads.all.isEmpty)
    }

    func testAFileThatTheCrateCannotDecodeAndAMissingFileGiveNoColors() async throws {
        let shown = Shown()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("text")
        try Data(repeating: 0x41, count: 300_000).write(to: file)
        for url in [file, folder.appendingPathComponent("missing")] {
            await MoodbarCalculation.start(file: url, source: source, records: records) { await shown.add($0) }
        }
        let colors = await shown.colors
        XCTAssertEqual(colors.last?.stepCount, 0)
    }

    func testTheRecordWithTheOldestPlayGoesFirst() {
        let small = MoodbarRecords(folder: folder.appendingPathComponent("small"), maximumBytes: 2_500)
        let urls = (0..<3).map { URL(string: "https://example.org/\($0)")! }
        for url in urls.prefix(2) {
            small.store(Data(count: 1_000), for: url, revision: small.record(for: url).revision)
        }
        XCTAssertNotNil(small.record(for: urls[0]).data)
        small.store(Data(count: 1_000), for: urls[2], revision: small.record(for: urls[2]).revision)
        let kept = urls.map { small.record(for: $0).data != nil }
        XCTAssertEqual(kept, [true, false, true])
    }

    func testAPartWithNoColorsStaysEmptyInTheStepsAndInTheColumns() {
        let colors = MoodbarColors(parts: [
            MoodbarPart(firstStep: 0, rgb: Data([0, 20, 255, 255, 20, 0])), MoodbarPart(firstStep: 4, rgb: Data([1, 2, 3, 5, 6, 7]))
        ])
        XCTAssertEqual(colors.rgba, [0, 20, 255, 255, 255, 20, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 255, 5, 6, 7, 255])
        XCTAssertEqual(colors.columns(maximum: 3), [188, 20, 188, 255, 0, 0, 0, 0, 3, 4, 5, 255])
        XCTAssertEqual(colors.columns(maximum: 6), colors.rgba)
    }
}
