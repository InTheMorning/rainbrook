import Foundation
import MusicIndexFFI

/// musicindex ADR 0176 R-MOODBAR-1: the known colors of a track. The crate calculates them.
public struct MoodbarColors: Equatable, Sendable {
    public static let stepSeconds = 1 / Double(moodbarStepsPerSecond())

    /// Red, green, blue and alpha of each step from the start of the track. A step with no color has zero alpha.
    public let rgba: [UInt8]
    public var stepCount: Int { rgba.count / 4 }

    public init(parts: [MoodbarPart]) {
        let count = parts.map { Int($0.firstStep) + $0.rgb.count / 3 }.max() ?? 0
        var rgba = [UInt8](repeating: 0, count: count * 4)
        for part in parts {
            var target = Int(part.firstStep) * 4
            for (index, byte) in part.rgb.enumerated() {
                rgba[target] = byte
                target += 1
                if index % 3 == 2 {
                    rgba[target] = .max
                    target += 1
                }
            }
        }
        self.rgba = rgba
    }

    /// Makes the image data smaller for the full bar. Each column has the mean of its known steps
    /// in linear light.
    public func columns(maximum: Int) -> [UInt8] {
        guard maximum > 0, stepCount > maximum else { return rgba }
        var result: [UInt8] = []
        result.reserveCapacity(maximum * 4)
        for column in 0..<maximum {
            var sums = (0.0, 0.0, 0.0), known = 0.0
            for step in column * stepCount / maximum..<(column + 1) * stepCount / maximum where rgba[step * 4 + 3] > 0 {
                sums.0 += Self.linear[Int(rgba[step * 4])]
                sums.1 += Self.linear[Int(rgba[step * 4 + 1])]
                sums.2 += Self.linear[Int(rgba[step * 4 + 2])]
                known += 1
            }
            let count = max(known, 1)
            result += [Self.encoded(sums.0 / count), Self.encoded(sums.1 / count), Self.encoded(sums.2 / count),
                       known > 0 ? .max : 0]
        }
        return result
    }

    /// The linear light of each sRGB byte.
    private static let linear: [Double] = (0...255).map {
        let value = Double($0) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func encoded(_ light: Double) -> UInt8 {
        UInt8(((light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055) * 255).rounded())
    }
}

/// musicindex ADR 0176 R-MOODCRATE-1 items 3 to 5: the records of the levels, one for each source URL. The cache folder
/// is not in a backup.
public final class MoodbarRecords: @unchecked Sendable {
    public static let standard = MoodbarRecords(
        folder: (FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory).appendingPathComponent("Moodbars", isDirectory: true)
    )
    private let lock = NSLock()
    private var disk: CoverDiskCache
    private var revisions: [URL: UInt64] = [:]

    public init(folder: URL, maximumBytes: Int = 20 * 1024 * 1024) {
        disk = CoverDiskCache(folder: folder, maximumBytes: maximumBytes)
    }

    func record(for source: URL) -> (data: Data?, revision: UInt64) {
        lock.withLock { (disk.read(source)?.data, revisions[source, default: 0]) }
    }

    func store(_ record: Data, for source: URL, revision: UInt64) {
        lock.withLock {
            guard revision == revisions[source, default: 0] else { return }
            disk.write(record, for: source, etag: nil, lastModified: nil, checkedAt: Date())
        }
    }

    public func remove(_ source: URL) {
        lock.withLock {
            revisions[source, default: 0] &+= 1
            disk.remove(source)
        }
    }
}

/// musicindex ADR 0176 R-MOODCRATE-1 item 2: gives the loaded bytes of one source to the crate, outside the main
/// thread.
public actor MoodbarCalculation {
    public typealias Read = @Sendable (Range<UInt64>) throws -> Data

    private let source: URL
    private let length: UInt64
    private let records: MoodbarRecords
    private let showInterval: Duration
    private let read: Read
    private var moodbar: Moodbar?
    private var recordRevision: UInt64?
    private var loaded: [Range<UInt64>] = []

    /// `read` gives the bytes of a part of a loaded range.
    public init(source: URL, length: UInt64, records: MoodbarRecords, showInterval: Duration = .milliseconds(500),
                read: @escaping Read) {
        self.source = source
        self.length = length
        self.records = records
        self.showInterval = showInterval
        self.read = read
    }

    /// R-AUDIOCACHE-3 item 2: the calculation for a downloaded file. All of its bytes are loaded.
    public static func start(file: URL, source: URL, records: MoodbarRecords,
                             show: @Sendable (MoodbarColors) async -> Void) async {
        guard let handle = try? FileHandle(forReadingFrom: file), let length = try? handle.seekToEnd() else { return }
        await MoodbarCalculation(source: source, length: length, records: records) { range in
            try handle.seek(toOffset: range.lowerBound)
            return try handle.read(upToCount: range.count) ?? Data()
        }.calculate(loaded: [0..<length], show: show)
    }

    /// Calculates the colors of `loaded` and gives them to `show` while they change.
    /// An error gives no colors (R-MOODBAR-3 item 3).
    /// A canceled task stores a record of its colors. The next task uses that record.
    /// The result is false after an error of the crate.
    @discardableResult
    public func calculate(loaded: [Range<UInt64>], show: @Sendable (MoodbarColors) async -> Void) async -> Bool {
        let moodbar: Moodbar
        if let current = self.moodbar {
            moodbar = current
        } else {
            let record = records.record(for: source)
            moodbar = Moodbar(fileLength: length, record: record.data)
            recordRevision = record.revision
            self.moodbar = moodbar
        }
        let ranges = Set(loaded)
        for range in self.loaded where !ranges.contains(range) {
            moodbar.removeLoaded(start: range.lowerBound, end: range.upperBound)
        }
        let previous = Set(self.loaded)
        for range in loaded where !previous.contains(range) {
            moodbar.addLoaded(start: range.lowerBound, end: range.upperBound)
        }
        self.loaded = loaded
        await show(MoodbarColors(parts: moodbar.parts()))
        let clock = ContinuousClock()
        var lastShow = clock.now
        var changed = false
        while !Task.isCancelled {
            do {
                guard try giveNextRange(to: moodbar) else { break }
            } catch is MoodbarError {
                await show(MoodbarColors(parts: []))
                return false
            } catch {
                break
            }
            changed = true
            if clock.now - lastShow >= showInterval {
                await show(MoodbarColors(parts: moodbar.parts()))
                lastShow = clock.now
            }
        }
        guard changed, let recordRevision else { return true }
        records.store(moodbar.record(), for: source, revision: recordRevision)
        await show(MoodbarColors(parts: moodbar.parts()))
        return true
    }

    /// Gives false when no loaded range is left.
    private func giveNextRange(to moodbar: Moodbar) throws -> Bool {
        #if canImport(ObjectiveC)
        // Foundation keeps the bytes of each read until the pool ends.
        return try autoreleasepool { try give(to: moodbar) }
        #else
        return try give(to: moodbar)
        #endif
    }

    private func give(to moodbar: Moodbar) throws -> Bool {
        guard let range = moodbar.nextRead() else { return false }
        let bytes = try read(range.start..<range.end)
        guard !bytes.isEmpty else { throw CocoaError(.fileReadUnknown) }
        try moodbar.give(offset: range.start, bytes: bytes)
        return true
    }
}
