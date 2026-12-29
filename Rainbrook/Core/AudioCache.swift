import Dispatch
import Foundation

public struct AudioLoadRequest: Equatable, Sendable {
    public let url: URL
    public let start: Int
    /// Gives the last byte offset of the range, or `nil` for an open range.
    public let end: Int?

    public init(url: URL, start: Int, end: Int?) {
        self.url = url
        self.start = start
        self.end = end
    }
}

public struct AudioLoadResponse: Sendable {
    public let status: Int
    public let contentRange: String?
    public let contentType: String?
    public let contentEncoding: String?
    public let etag: String?
    public let lastModified: String?
    public let contentLength: String?
    public let acceptRanges: String?

    public init(status: Int, contentRange: String? = nil, contentType: String? = nil,
                contentEncoding: String? = nil, etag: String? = nil, lastModified: String? = nil,
                contentLength: String? = nil, acceptRanges: String? = nil) {
        self.status = status
        self.contentRange = contentRange
        self.contentType = contentType
        self.contentEncoding = contentEncoding
        self.etag = etag
        self.lastModified = lastModified
        self.contentLength = contentLength
        self.acceptRanges = acceptRanges
    }
}

public enum AudioLoadEvent: Sendable {
    case response(AudioLoadResponse)
    case data(Data)
    case end(failed: Bool)
}

public protocol AudioLoadTask: Sendable {
    func cancel()
}

public protocol AudioTransport: Sendable {
    /// Calls `receive` on `queue` after `load` returns.
    func load(_ request: AudioLoadRequest, queue: DispatchQueue,
              receive: @escaping @Sendable (AudioLoadEvent) -> Void) -> any AudioLoadTask
}

public struct AudioCacheLimits: Sendable {
    public let total: Int
    public let fullItem: Int
    public let earlyPart: Int
    public let segment: Int
    public let lowMark: Int
    public let loadAhead: Int
    public let keepBehind: Int

    public init(total: Int = 512 << 20, fullItem: Int = 256 << 20, earlyPart: Int = 5 << 20,
                segment: Int = 4 << 20, lowMark: Int = 4 << 20, loadAhead: Int = 16 << 20,
                keepBehind: Int = 32 << 20) {
        self.total = max(0, total)
        self.fullItem = max(0, fullItem)
        self.earlyPart = max(0, earlyPart)
        self.segment = max(1, segment)
        self.loadAhead = max(1, loadAhead)
        self.lowMark = min(max(1, lowMark), self.loadAhead)
        self.keepBehind = max(0, keepBehind)
    }
}

public final class AudioCache: @unchecked Sendable {
    public struct Snapshot: Equatable, Sendable {
        public let generation: UInt64
        public let length: Int
        public let loaded: [Range<Int>]
        public let isComplete: Bool
    }

    private struct Load {
        let id: UInt64
        let task: any AudioLoadTask
        let request: AudioLoadRequest
        var cursor: Int
        var responseEnd: Int?
    }

    private struct Watch {
        let range: AudioCacheByteRange?
        var offset: Int?
        let changed: @Sendable () -> Void
    }

    private final class Entry {
        let url: URL
        var generation: UInt64
        var index: AudioCacheFiles.Index?
        var loaded = IndexSet()
        var load: Load?
        var watches: [UInt64: Watch] = [:]
        var direct = false
        var answered = false
        var changes = 0
        var failures = 0
        var retryID: UInt64?
        var written = 0
        var playedAt = Date.distantPast
        var playbackProgressAt: TimeInterval?
        var removeAfterUse = false

        init(url: URL, generation: UInt64) {
            self.url = url
            self.generation = generation
        }

        func available(from offset: Int) -> Int {
            loaded.rangeView.first(where: { $0.contains(offset) }).map { $0.upperBound - offset } ?? 0
        }
    }

    public let queue = DispatchQueue(label: "org.musicindex.rainbrook.audio-cache")
    private let queueKey = DispatchSpecificKey<UInt8>()
    private let files: AudioCacheFiles
    private let transport: any AudioTransport
    private let limits: AudioCacheLimits
    private let retryDelays: [TimeInterval]
    private var entries: [URL: Entry] = [:]
    private var current: URL?
    private var early: URL?
    private var lastID: UInt64 = 0
    private var fileChanged: (@Sendable (URL) -> Void)?
    private var wentDirect: (@Sendable (String) -> Void)?

    public var onFileChanged: (@Sendable (URL) -> Void)? {
        get { onQueue { fileChanged } }
        set { onQueue { fileChanged = newValue } }
    }

    /// Gives the reason when a source plays with no cache. The reason has no URL.
    public var onDirect: (@Sendable (String) -> Void)? {
        get { onQueue { wentDirect } }
        set { onQueue { wentDirect = newValue } }
    }

    public init(folder: URL, transport: any AudioTransport, limits: AudioCacheLimits = .init(),
                retryDelays: [TimeInterval] = [2, 4, 8, 15]) {
        self.transport = transport
        self.limits = limits
        self.retryDelays = retryDelays.isEmpty ? [15] : retryDelays
        files = AudioCacheFiles(folder: folder, segmentSize: limits.segment)
        queue.setSpecific(key: queueKey, value: 1)
        // Each later operation uses the same queue, so it runs after the restore.
        queue.async { self.restore() }
    }

    private func restore() {
        for index in files.indexes() {
            guard let url = URL(string: index.address) else { continue }
            if index.removeAfterUse == true {
                try? files.remove(url)
                continue
            }
            let entry = entry(for: url)
            entry.index = index
            entry.playedAt = index.playedAt
            for range in index.loaded { entry.loaded.insert(integersIn: range) }
        }
    }

    public static func accepts(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return false }
        return !["m3u8", "m3u", "pls", "mp4", "m4v", "mov", "webm"].contains(url.pathExtension.lowercased())
    }

    public func use(current url: URL?) {
        queue.async { self.select(url, asCurrent: true) }
    }

    public func loadEarly(_ url: URL?) {
        queue.async { self.select(url, asCurrent: false) }
    }

    public func retry() {
        queue.async {
            for url in Set([self.current, self.early].compactMap({ $0 })) {
                let entry = self.entry(for: url)
                entry.retryID = nil
                self.pump(entry)
            }
        }
    }

    public func downloadState(of url: URL) -> (snapshot: Snapshot?, mayWait: Bool) {
        onQueue {
            let snapshot = snapshot(of: url)
            let entry = entries[url]
            let progresses = entry?.playbackProgressAt.map { ProcessInfo.processInfo.systemUptime - $0 < 30 } == true
            let mayWait = progresses && (url == current || (url == early && entry?.load != nil))
            return (snapshot, mayWait)
        }
    }

    public func snapshot(of url: URL) -> Snapshot? {
        onQueue {
            guard let entry = entries[url], !entry.direct else { return nil }
            checkFiles(entry)
            guard let index = entry.index else { return nil }
            return Snapshot(generation: entry.generation, length: index.length, loaded: Array(entry.loaded.rangeView),
                            isComplete: entry.loaded.count == index.length)
        }
    }

    public func isFullyLoaded(_ url: URL) -> Bool {
        snapshot(of: url)?.isComplete == true
    }

    public func read(_ url: URL, generation: UInt64, range: Range<Int>) throws -> Data {
        try onQueue {
            guard let entry = entries[url], entry.generation == generation, let index = entry.index,
                  range.lowerBound >= 0, range.upperBound <= index.length,
                  entry.loaded.contains(integersIn: range) else { throw CocoaError(.fileReadUnknown) }
            var bytes = Data()
            var offset = range.lowerBound
            while offset < range.upperBound {
                let end = offset + min(limits.segment - offset % limits.segment, range.upperBound - offset)
                do {
                    bytes.append(try files.read(url, range: offset..<end))
                } catch {
                    let segment = offset / limits.segment
                    let start = segment * limits.segment
                    entry.loaded.remove(integersIn: start..<(start + min(limits.segment, index.length - start)))
                    if save(entry) {
                        try? files.removeSegment(url, number: segment)
                        publish(entry)
                        pump(entry)
                    }
                    throw error
                }
                offset = end
            }
            return bytes
        }
    }

    public enum DownloadPartResult: Equatable, Sendable {
        case joined
        case differentFile
        case invalid
        case unavailable
    }

    public func addDownloadPart(
        _ source: URL, request: AudioLoadRequest, response: AudioLoadResponse
    ) -> DownloadPartResult {
        guard let (end, length) = Self.validRange(response, request: request) else { return .invalid }
        let range = request.start..<end
        guard let size = try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize, size == range.count,
              let input = try? FileHandle(forReadingFrom: source) else { return .invalid }
        defer { try? input.close() }
        let start = onQueue { startDownloadPart(request.url, length: length, response: response) }
        guard case .joined = start.result else { return start.result }
        var result = DownloadPartResult.joined
        var offset = range.lowerBound
        // One operation for each block, so that the player and the main thread do not wait for the full copy.
        while offset < range.upperBound, result == .joined {
            let block = offset..<min(offset + (1 << 20), range.upperBound)
            result = onQueue {
                addDownloadBlock(block, of: input, from: range.lowerBound, url: request.url,
                                 generation: start.generation)
            }
            offset = block.upperBound
        }
        onQueue {
            guard let entry = entries[request.url], entry.generation == start.generation, !entry.direct else { return }
            if result == .joined {
                if let etag = response.etag { entry.index?.etag = etag }
                if let lastModified = response.lastModified { entry.index?.lastModified = lastModified }
            }
            if save(entry) {
                publish(entry)
                pump(entry)
                evict()
            }
        }
        return result
    }

    private func startDownloadPart(
        _ url: URL, length: Int, response: AudioLoadResponse
    ) -> (result: DownloadPartResult, generation: UInt64) {
        guard let entry = entries[url], !entry.direct, let index = entry.index else { return (.unavailable, 0) }
        guard Self.sameFile(index, length: length, response: response) else {
            // The next load of an item that plays finds the different file. The colors go away now.
            if !isActive(url) && entry.watches.isEmpty { removeEntry(url) }
            fileChanged?(url)
            return (.differentFile, 0)
        }
        checkFiles(entry)
        return (entry.direct ? .unavailable : .joined, entry.generation)
    }

    private func addDownloadBlock(
        _ block: Range<Int>, of input: FileHandle, from start: Int, url: URL, generation: UInt64
    ) -> DownloadPartResult {
        guard let entry = entries[url], entry.generation == generation, !entry.direct else { return .unavailable }
        var missing = IndexSet(integersIn: block)
        missing.subtract(entry.loaded)
        for gap in missing.rangeView {
            do {
                try input.seek(toOffset: UInt64(gap.lowerBound - start))
                guard let bytes = try input.read(upToCount: gap.count), bytes.count == gap.count else {
                    return .invalid
                }
                write(bytes, entry: entry, from: gap.lowerBound, evictDuringWrite: false)
            } catch {
                return .invalid
            }
            guard !entry.direct else { return .unavailable }
        }
        return .joined
    }

    public func writeDownload(_ url: URL, generation: UInt64, to destination: URL) throws {
        try Task.checkCancellation()
        guard let snapshot = snapshot(of: url), snapshot.generation == generation, snapshot.isComplete else {
            throw CocoaError(.fileReadUnknown)
        }
        guard FileManager.default.createFile(atPath: destination.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        var offset = 0
        while offset < snapshot.length {
            try Task.checkCancellation()
            let end = offset + min(1 << 20, snapshot.length - offset)
            try output.write(contentsOf: read(url, generation: generation, range: offset..<end))
            offset = end
        }
        try output.synchronize()
    }

    public func removeAfterDownload(_ url: URL) {
        onQueue {
            guard let entry = entries[url] else { return }
            entry.removeAfterUse = true
            removeIfUnused(entry)
            if entries[url] != nil, var index = entry.index {
                index.removeAfterUse = true
                try? files.save(index, for: url)
            }
        }
    }

    public func remove(_ url: URL) {
        queue.async { self.removeEntry(url) }
    }

    private func removeEntry(_ url: URL) {
        let entry = entries.removeValue(forKey: url)
        entry?.load?.task.cancel()
        try? files.remove(url)
        if let entry { publish(entry) }
    }

    private func removeIfUnused(_ entry: Entry) {
        if entry.removeAfterUse && !isActive(entry.url) && entry.watches.isEmpty { removeEntry(entry.url) }
    }

    func onQueue<T>(_ work: () throws -> T) rethrows -> T {
        if DispatchQueue.getSpecific(key: queueKey) != nil { return try work() }
        return try queue.sync(execute: work)
    }

    func routeGeneration(for url: URL) -> UInt64? {
        let entry = entry(for: url)
        return entry.direct ? nil : entry.generation
    }

    func responseState(for url: URL) -> (generation: UInt64, direct: Bool, length: Int?, type: String?)? {
        guard let entry = entries[url] else { return nil }
        return (entry.generation, entry.direct, entry.index?.length, entry.index?.contentType)
    }

    func available(_ url: URL, from offset: Int) -> Int {
        entries[url]?.available(from: offset) ?? 0
    }

    func watch(_ url: URL, range: AudioCacheByteRange?, changed: @escaping @Sendable () -> Void) -> UInt64 {
        let entry = entry(for: url)
        let id = nextID()
        entry.watches[id] = Watch(range: range, changed: changed)
        if let range, let length = entry.index?.length, let requested = range.resolve(length),
           entry.available(from: requested.lowerBound) < requested.count {
            entry.retryID = nil
        }
        pump(entry)
        return id
    }

    func advance(_ url: URL, watch id: UInt64, to offset: Int) {
        guard let entry = entries[url], entry.watches[id] != nil else { return }
        entry.watches[id]?.offset = offset
        pump(entry)
    }

    func unwatch(_ url: URL, id: UInt64) {
        guard let entry = entries[url], entry.watches.removeValue(forKey: id) != nil else { return }
        removeIfUnused(entry)
        if entries[url] != nil { pump(entry) }
    }

    private func nextID() -> UInt64 {
        lastID += 1
        return lastID
    }

    private func entry(for url: URL) -> Entry {
        if let entry = entries[url] { return entry }
        let entry = Entry(url: url, generation: nextID())
        entries[url] = entry
        return entry
    }

    private func isActive(_ url: URL) -> Bool { url == current || url == early }

    private func select(_ candidate: URL?, asCurrent: Bool) {
        let url = candidate.flatMap { Self.accepts($0) ? $0 : nil }
        let alreadyActive = url.map(isActive) ?? false
        let old = asCurrent ? current : early
        if asCurrent {
            current = url
            if url != nil && url == early { early = nil }
        } else {
            early = url == current ? nil : url
        }
        if let old, !isActive(old), let entry = entries[old] {
            cancel(entry)
            entry.retryID = nil
            removeIfUnused(entry)
        }
        if let url {
            let entry = entry(for: url)
            if !alreadyActive {
                entry.answered = false
                entry.changes = 0
                entry.failures = 0
                if entry.direct {
                    entry.direct = false
                    entry.generation = nextID()
                    publish(entry)
                }
            }
            if old != url { entry.playbackProgressAt = ProcessInfo.processInfo.systemUptime }
            entry.playedAt = Date()
            checkFiles(entry)
            if save(entry) { pump(entry) }
        }
        evict()
    }

    private func checkFiles(_ entry: Entry) {
        guard entry.index != nil else { return }
        let ranges = Array(entry.loaded.rangeView)
        let existing = files.existingBytes(entry.url, in: ranges)
        guard ranges != existing else { return }
        entry.loaded = IndexSet()
        for range in existing { entry.loaded.insert(integersIn: range) }
        if save(entry) {
            publish(entry)
            pump(entry)
        }
    }

    @discardableResult
    private func save(_ entry: Entry) -> Bool {
        guard var index = entry.index else { return !entry.direct }
        index.loaded = Array(entry.loaded.rangeView)
        index.playedAt = entry.playedAt
        if entry.removeAfterUse { index.removeAfterUse = true }
        do {
            try files.save(index, for: entry.url)
            entry.index = index
            entry.written = 0
            return true
        } catch {
            makeDirect(entry, "the cache files gave an error")
            return false
        }
    }

    private func cancel(_ entry: Entry) {
        guard let load = entry.load else { return }
        entry.load = nil
        load.task.cancel()
        save(entry)
    }

    private func makeDirect(_ entry: Entry, _ reason: String) {
        if !entry.direct { wentDirect?(reason) }
        let task = entry.load?.task
        entry.load = nil
        task?.cancel()
        entry.retryID = nil
        entry.direct = true
        entry.index = nil
        entry.loaded = IndexSet()
        entry.written = 0
        try? files.remove(entry.url)
        publish(entry)
    }

    private func publish(_ entry: Entry) {
        for watch in entry.watches.values { watch.changed() }
    }

    private func evict() {
        var bytes = entries.values.reduce(0) { $0 + $1.loaded.count }
        guard bytes > limits.total else { return }
        let candidates = entries.values.filter { !isActive($0.url) && !$0.loaded.isEmpty }
            .sorted { $0.playedAt < $1.playedAt }
        for entry in candidates where bytes > limits.total {
            do {
                try files.remove(entry.url)
            } catch {
                continue
            }
            bytes -= entry.loaded.count
            entries.removeValue(forKey: entry.url)
            publish(entry)
        }
    }

    private func wanted(_ entry: Entry) -> Range<Int>? {
        let cap = entry.url == current ? nil : limits.earlyPart
        // Rule 7. Read the length before the first seek.
        guard let length = entry.index?.length else {
            let end = min(cap ?? limits.loadAhead, limits.loadAhead)
            return end > 0 ? 0..<end : nil
        }
        let demands = demands(for: entry, length: length)
        if length > limits.fullItem {
            for demand in demands {
                let start = demand.offset + entry.available(from: demand.offset)
                var end = demand.offset + min(limits.loadAhead, length - demand.offset)
                if let cap, demand.range.lowerBound < cap { end = min(end, cap) }
                if start < min(end, demand.range.upperBound) {
                    if entry.load == nil && start - demand.offset >= limits.lowMark { return nil }
                    return gap(entry, from: start, to: end)
                }
                // A full window stops the load. An older request has no effect on the newest one.
                if cap == nil { return nil }
            }
            guard cap != nil || demands.isEmpty else { return nil }
            // Rules 6 and 11. The cache does not remove segment 0, so this part loads one time.
            let start = entry.available(from: 0)
            let end = min(cap ?? limits.segment, length)
            return start < end ? gap(entry, from: start, to: end) : nil
        }
        for demand in demands {
            let start = demand.offset + entry.available(from: demand.offset)
            let end = cap.map { demand.range.lowerBound >= $0 ? demand.range.upperBound : min(length, $0) } ?? length
            if start < min(end, demand.range.upperBound) { return gap(entry, from: start, to: end) }
        }
        let start = entry.available(from: 0)
        let end = min(length, cap ?? length)
        return start < end ? gap(entry, from: start, to: end) : nil
    }

    private func demands(for entry: Entry, length: Int) -> [(range: Range<Int>, offset: Int)] {
        entry.watches.keys.sorted(by: >).compactMap { id in
            guard let watch = entry.watches[id], let range = watch.range?.resolve(length) else { return nil }
            let offset = watch.offset ?? range.lowerBound
            return offset < range.upperBound ? (range, offset) : nil
        }
    }

    private func gap(_ entry: Entry, from start: Int, to end: Int) -> Range<Int> {
        start..<min(end, entry.loaded.integerGreaterThan(start) ?? end)
    }

    private func pump(_ entry: Entry) {
        guard isActive(entry.url), !entry.direct, entry.retryID == nil else { return }
        if !trim(entry) { return }
        guard let want = wanted(entry) else {
            if let load = entry.load, load.cursor < (load.responseEnd ?? Int.max) { cancel(entry) }
            return
        }
        if let load = entry.load {
            let end = load.responseEnd ?? load.request.end.map { $0 + 1 } ?? Int.max
            if load.cursor == end { return }
            if want.lowerBound >= load.cursor, want.lowerBound - load.cursor <= 65536, want.lowerBound < end {
                return
            }
            cancel(entry)
            guard !entry.direct else { return }
        }
        let request = AudioLoadRequest(url: entry.url, start: want.lowerBound, end: want.upperBound - 1)
        let id = nextID()
        let task = transport.load(request, queue: queue) { [weak self] event in
            self?.received(event, url: request.url, id: id)
        }
        entry.load = Load(id: id, task: task, request: request, cursor: request.start)
    }

    private func trim(_ entry: Entry) -> Bool {
        guard let length = entry.index?.length, length > limits.fullItem,
              let oldest = demands(for: entry, length: length).map(\.offset).min(),
              oldest > limits.keepBehind else { return true }
        let limit = oldest - limits.keepBehind
        var segments: [Int] = []
        // The segments of the early part stay, because a request for an index at the end comes before the first bytes.
        let firstRemovable = max(1, (limits.earlyPart + limits.segment - 1) / limits.segment)
        for range in entry.loaded.rangeView {
            var number = max(firstRemovable, range.lowerBound / limits.segment)
            while number <= (range.upperBound - 1) / limits.segment {
                let start = number * limits.segment
                let end = start + min(limits.segment, length - start)
                if end >= limit { break }
                if start >= range.lowerBound && end <= range.upperBound { segments.append(number) }
                number += 1
            }
        }
        guard !segments.isEmpty else { return true }
        for number in segments {
            let start = number * limits.segment
            entry.loaded.remove(integersIn: start..<(start + min(limits.segment, length - start)))
        }
        guard save(entry) else { return false }
        do {
            for number in segments { try files.removeSegment(entry.url, number: number) }
            return true
        } catch {
            makeDirect(entry, "the cache files gave an error")
            return false
        }
    }

    private func received(_ event: AudioLoadEvent, url: URL, id: UInt64) {
        guard let entry = entries[url], let load = entry.load, load.id == id else { return }
        switch event {
        case .response(let response):
            handleResponse(response, entry: entry, load: load)
        case .data(let data):
            guard let end = load.responseEnd, data.count <= end - load.cursor else {
                fail(entry)
                return
            }
            write(data, entry: entry, from: load.cursor)
            if !entry.direct {
                entry.load?.cursor = load.cursor + data.count
                if !data.isEmpty { entry.playbackProgressAt = ProcessInfo.processInfo.systemUptime }
                pump(entry)
            }
        case .end(let failed):
            if failed || load.cursor != load.responseEnd {
                fail(entry)
            } else {
                entry.load = nil
                entry.failures = 0
                if save(entry) { pump(entry) }
            }
        }
        publish(entry)
    }

    private func handleResponse(_ response: AudioLoadResponse, entry: Entry, load: Load) {
        if load.responseEnd == nil, let index = entry.index, let length = Self.unsatisfiedLength(response),
           length != index.length {
            restart(entry)
            return
        }
        guard load.responseEnd == nil,
              let (end, length) = Self.validRange(response, request: load.request) else {
            if !entry.answered || entry.loaded.isEmpty {
                makeDirect(entry, "status \(response.status), type \(response.contentType ?? "none")")
            } else { fail(entry) }
            return
        }
        entry.answered = true
        let old = entry.index
        let changed = old.map { !Self.sameFile($0, length: length, response: response) } ?? false
        if changed {
            entry.generation = nextID()
            entry.changes += 1
            publish(entry)
            entry.watches.removeAll()
            if entry.changes >= 2 {
                makeDirect(entry, "the file changed two times")
                fileChanged?(entry.url)
                return
            }
        }
        if old == nil || changed {
            do { try files.remove(entry.url) } catch {
                makeDirect(entry, "the cache files gave an error")
                if changed { fileChanged?(entry.url) }
                return
            }
            entry.loaded = IndexSet()
            entry.written = 0
        }
        let previous = changed ? nil : old
        entry.index = AudioCacheFiles.Index(address: entry.url.absoluteString, length: length,
            segmentSize: limits.segment, contentType: response.contentType ?? previous?.contentType,
            etag: response.etag ?? previous?.etag, lastModified: response.lastModified ?? previous?.lastModified,
            playedAt: entry.playedAt)
        entry.load?.responseEnd = end
        if changed { fileChanged?(entry.url) } else { pump(entry) }
    }

    /// The server has a file with a different length, and the requested range is after its end.
    private func restart(_ entry: Entry) {
        entry.load?.task.cancel()
        entry.load = nil
        entry.generation = nextID()
        entry.changes += 1
        publish(entry)
        entry.watches.removeAll()
        entry.index = nil
        entry.loaded = IndexSet()
        entry.written = 0
        do { try files.remove(entry.url) } catch { entry.changes = 2 }
        if entry.changes >= 2 { makeDirect(entry, "the file changed two times") } else { pump(entry) }
        fileChanged?(entry.url)
    }

    private static func unsatisfiedLength(_ response: AudioLoadResponse) -> Int? {
        guard response.status == 416, let header = response.contentRange?.lowercased(),
              header.hasPrefix("bytes */") else { return nil }
        return audioByteNumber(header.dropFirst(8))
    }

    private static func sameFile(_ index: AudioCacheFiles.Index, length: Int, response: AudioLoadResponse) -> Bool {
        guard index.length == length else { return false }
        if let previous = index.etag, let next = response.etag { return previous == next }
        if let previous = index.lastModified, let next = response.lastModified { return previous == next }
        return true
    }

    private static func validRange(_ response: AudioLoadResponse, request: AudioLoadRequest) -> (Int, Int)? {
        let type = response.contentType?.lowercased().trimmingCharacters(in: .whitespaces) ?? ""
        let encoding = response.contentEncoding?.lowercased().trimmingCharacters(in: .whitespaces)
        guard encoding == nil || encoding == "identity",
              !type.hasPrefix("video/"), !type.hasPrefix("text/"), !type.contains("mpegurl"),
              response.contentType?.utf8.allSatisfy({ $0 >= 32 && $0 != 127 }) ?? true else { return nil }
        if response.status == 200 {
            // A server can answer a range that covers the full file with 200 and the full file.
            guard request.start == 0, response.acceptRanges?.lowercased() == "bytes",
                  let length = response.contentLength.flatMap({ audioByteNumber(Substring($0)) }), length > 0,
                  length - 1 <= request.end ?? Int.max else { return nil }
            return (length, length)
        }
        guard response.status == 206, let header = response.contentRange, header.lowercased().hasPrefix("bytes ") else { return nil }
        let fields = header.dropFirst(6).split(separator: "/", omittingEmptySubsequences: false)
        guard fields.count == 2, let length = audioByteNumber(fields[1]) else { return nil }
        let span = fields[0].split(separator: "-", omittingEmptySubsequences: false)
        guard span.count == 2, audioByteNumber(span[0]) == request.start,
              let last = audioByteNumber(span[1]), last >= request.start, last < length,
              last <= request.end ?? Int.max else { return nil }
        return (last + 1, length)
    }

    private func write(_ data: Data, entry: Entry, from start: Int, evictDuringWrite: Bool = true) {
        let checkpoint = 1 << 20
        var cursor = start
        do {
            while cursor - start < data.count {
                let remainingInSegment = limits.segment - cursor % limits.segment
                let startsSegment = remainingInSegment == limits.segment
                let count = min(data.count - (cursor - start), remainingInSegment, checkpoint - entry.written)
                let begin = data.startIndex + (cursor - start)
                let segment = cursor / limits.segment
                let segmentStart = segment * limits.segment
                let segmentEnd = segmentStart + min(limits.segment, Int.max - segmentStart)
                let claimed = entry.loaded.rangeView.compactMap { range -> Range<Int>? in
                    let lower = max(segmentStart, range.lowerBound)
                    let upper = min(segmentEnd, range.upperBound)
                    return lower < upper ? lower..<upper : nil
                }
                let existing = files.existingBytes(entry.url, in: claimed)
                if claimed != existing {
                    entry.loaded.remove(integersIn: segmentStart..<segmentEnd)
                    for range in existing { entry.loaded.insert(integersIn: range) }
                    guard save(entry) else { return }
                }
                try files.write(data[begin..<(begin + count)], to: entry.url, at: cursor)
                entry.loaded.insert(integersIn: cursor..<(cursor + count))
                cursor += count
                entry.written += count
                if entry.written >= checkpoint && !save(entry) { return }
                if evictDuringWrite && (startsSegment || cursor % limits.segment == 0 || cursor - start == data.count) {
                    evict()
                }
            }
        } catch {
            makeDirect(entry, "the cache files gave an error")
        }
    }

    private func fail(_ entry: Entry) {
        guard !entry.loaded.isEmpty else {
            makeDirect(entry, "the first load failed")
            return
        }
        cancel(entry)
        guard !entry.direct else { return }
        let delay = retryDelays[min(entry.failures, retryDelays.count - 1)]
        entry.failures += 1
        let id = nextID()
        entry.retryID = id
        let url = entry.url
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, let entry = self.entries[url], entry.retryID == id else { return }
            entry.retryID = nil
            self.pump(entry)
        }
    }
}
