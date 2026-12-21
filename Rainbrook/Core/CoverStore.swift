import Foundation

public protocol CoverHTTP: Sendable {
    /// Throws when the response body exceeds maximumBytes.
    func get(_ url: URL, headers: [String: String], maximumBytes: Int) async throws -> CoverHTTPResponse
}

public struct CoverHTTPResponse: Sendable {
    public let status: Int
    public let etag: String?
    public let lastModified: String?
    public let cacheControl: String?
    public let body: Data

    public init(status: Int, etag: String? = nil, lastModified: String? = nil,
                cacheControl: String? = nil, body: Data = Data()) {
        self.status = status
        self.etag = etag
        self.lastModified = lastModified
        self.cacheControl = cacheControl
        self.body = body
    }
}

public struct CoverFile: Sendable {
    public let data: Data
    public let cameFromDisk: Bool
    /// Identifies the stored bytes. Nil when the cover is not on the disk.
    let version: UInt64?
}

public actor CoverStore {
    public enum Use: Sendable { case view, playback }

    private struct Waiting {
        let id: UInt64
        let url: URL
        let isCheck: Bool
        let continuation: CheckedContinuation<Bool, Never>
    }
    private var disk: CoverDiskCache
    private let http: any CoverHTTP
    private let maximumLoads: Int
    /// ADR 0049 rule 10: checks leave places for the downloads that views wait for.
    private static let maximumChecks = 2
    private let isImage: @Sendable (Data) -> Bool
    private let now: @Sendable () -> Date
    private let loads = CachedLoads<URL, CoverFile>(capacity: 0, costLimit: 0,
                                                   stopsWithLastCaller: true, cost: { _ in 0 })
    private var downloads: [URL: Task<CoverFile?, Never>] = [:]
    private var playbackCallers: [URL: Int] = [:]
    private var checking: Set<URL> = []
    private var retryAfter: [URL: Date] = [:]
    private var waiting: [Waiting] = []
    private var occupied: Set<UInt64> = []
    private var occupiedByChecks: Set<UInt64> = []
    private var serial: UInt64 = 0

    public init(disk: CoverDiskCache, http: any CoverHTTP, maximumLoads: Int = 6,
                isImage: @escaping @Sendable (Data) -> Bool,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.disk = disk
        self.http = http
        self.maximumLoads = max(1, maximumLoads)
        self.isImage = isImage
        self.now = now
    }

    public func file(for url: URL, use: Use) async -> CoverFile? {
        if use == .view && Task.isCancelled { return nil }
        if let hit = disk.read(url) {
            let time = now()
            if time.timeIntervalSince(hit.entry.checkedAt) >= 7 * 24 * 60 * 60,
               !checking.contains(url), time >= (retryAfter[url] ?? .distantPast) {
                checking.insert(url)
                Task { await self.check(url, hit: hit) }
            }
            return CoverFile(data: hit.data, cameFromDisk: true, version: hit.version)
        }
        if use == .playback {
            playbackCallers[url, default: 0] += 1
            promote(url)
        }
        let result = await loads.value(for: url, keepsRunning: use == .playback) {
            await self.download(url)
        }
        if use == .playback {
            playbackCallers[url, default: 0] -= 1
            if playbackCallers[url] == 0 { playbackCallers[url] = nil }
        }
        return use == .view && Task.isCancelled ? nil : result
    }

    var waitingLoads: Int { waiting.count }
    var activeChecks: Int { checking.count }
    var sharedRequests: Int { get async { await loads.sharedRequests } }

    /// Removes a cover that does not decode. A newer cover at the same address stays.
    public func remove(_ file: CoverFile, for url: URL) {
        guard let version = file.version, disk.version(of: url) == version else { return }
        disk.remove(url)
    }

    private func download(_ url: URL) async -> CoverFile? {
        if let task = downloads[url] { return await task.value }
        serial += 1
        let id = serial
        guard await acquire(url, id: id, isCheck: false) else { return nil }
        guard !Task.isCancelled else {
            release(id)
            return nil
        }
        if let task = downloads[url] {
            release(id)
            return await task.value
        }
        // A load that ended during the wait can have stored this cover.
        if let hit = disk.read(url) {
            release(id)
            return CoverFile(data: hit.data, cameFromDisk: true, version: hit.version)
        }
        // A started download continues when its callers stop.
        let task = Task {
            defer {
                downloads[url] = nil
                release(id)
            }
            return await fetch(url)
        }
        downloads[url] = task
        return await task.value
    }

    private func fetch(_ url: URL) async -> CoverFile? {
        do {
            let response = try await http.get(url, headers: [:], maximumBytes: ArtworkPolicy.urlMaximumBytes)
            guard accepts(response) else { return nil }
            let version = store(response, for: url)
            return CoverFile(data: response.body, cameFromDisk: false, version: version)
        } catch { return nil }
    }

    private func check(_ url: URL, hit: CoverDiskCache.Hit) async {
        serial += 1
        let id = serial
        guard await acquire(url, id: id, isCheck: true) else {
            checking.remove(url)
            return
        }
        defer {
            release(id)
            checking.remove(url)
        }
        var headers: [String: String] = [:]
        if let etag = hit.entry.etag { headers["If-None-Match"] = etag }
        else if let modified = hit.entry.lastModified { headers["If-Modified-Since"] = modified }
        do {
            let response = try await http.get(url, headers: headers, maximumBytes: ArtworkPolicy.urlMaximumBytes)
            // A download that ran during this check can have stored a newer cover. That cover stays.
            let current = disk.version(of: url)
            guard current == hit.version || (current == nil && response.status != 304) else { return }
            if response.status == 304 {
                if noStore(response) { disk.remove(url) }
                else {
                    disk.confirm(url, version: hit.version, etag: response.etag ?? hit.entry.etag,
                                 lastModified: response.lastModified ?? hit.entry.lastModified, checkedAt: now())
                }
                retryAfter[url] = nil
            } else if accepts(response) {
                store(response, for: url)
                retryAfter[url] = nil
            } else {
                retryAfter[url] = now().addingTimeInterval(3600)
            }
        } catch {
            retryAfter[url] = now().addingTimeInterval(3600)
        }
    }

    private func accepts(_ response: CoverHTTPResponse) -> Bool {
        response.status == 200 && response.body.count <= ArtworkPolicy.urlMaximumBytes && isImage(response.body)
    }

    private func noStore(_ response: CoverHTTPResponse) -> Bool {
        (response.cacheControl ?? "").split(separator: ",").contains {
            $0.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)[0].trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() == "no-store"
        }
    }

    @discardableResult
    private func store(_ response: CoverHTTPResponse, for url: URL) -> UInt64? {
        if noStore(response) {
            disk.remove(url)
            return nil
        }
        return disk.write(response.body, for: url, etag: response.etag,
                          lastModified: response.lastModified, checkedAt: now())
    }

    private func acquire(_ url: URL, id: UInt64, isCheck: Bool) async -> Bool {
        if Task.isCancelled { return false }
        if !isCheck && playbackCallers[url, default: 0] > 0 { return true }
        if occupied.count < maximumLoads && (!isCheck || occupiedByChecks.count < Self.maximumChecks) {
            occupy(id, isCheck: isCheck)
            return true
        }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled { continuation.resume(returning: false) }
                else { waiting.append(Waiting(id: id, url: url, isCheck: isCheck, continuation: continuation)) }
            }
        } onCancel: {
            Task { await self.cancelWaiting(id) }
        }
    }

    private func cancelWaiting(_ id: UInt64) {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: index).continuation.resume(returning: false)
    }

    private func promote(_ url: URL) {
        // More than one can wait, because a load that was canceled can still be in the list.
        while let index = waiting.firstIndex(where: { $0.url == url && !$0.isCheck }) {
            waiting.remove(at: index).continuation.resume(returning: true)
        }
    }

    private func occupy(_ id: UInt64, isCheck: Bool) {
        occupied.insert(id)
        if isCheck { occupiedByChecks.insert(id) }
    }

    private func release(_ id: UInt64) {
        guard occupied.remove(id) != nil else { return }
        occupiedByChecks.remove(id)
        while occupied.count < maximumLoads, let index = nextWaiting() {
            let next = waiting.remove(at: index)
            occupy(next.id, isCheck: next.isCheck)
            next.continuation.resume(returning: true)
        }
    }

    /// The downloads of views go before the checks.
    private func nextWaiting() -> Int? {
        if let index = waiting.firstIndex(where: { !$0.isCheck }) { return index }
        return occupiedByChecks.count < Self.maximumChecks ? waiting.indices.first : nil
    }
}
