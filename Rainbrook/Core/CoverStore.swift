import Foundation

public protocol CoverHTTP: Sendable {
    /// Throws when the response body exceeds maximumBytes.
    func get(_ url: URL, headers: [String: String], maximumBytes: Int) async throws -> CoverHTTPResponse
}

public struct CoverHTTPBodyError: Error {
    public let status: Int

    public init(status: Int) { self.status = status }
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
    let kind: CoverRequest.Kind
}

public actor CoverStore {
    public enum Use: Sendable { case view, early, playback }

    private final class ImageCacheSetting: @unchecked Sendable {
        private let lock = NSLock()
        private var base: String?

        func read() -> String? { lock.withLock { base } }
        func write(_ value: String?) { lock.withLock { base = value } }
    }

    private struct Resource: Hashable {
        let url: URL
        var imageCache: String? = nil
        var kind: CoverRequest.Kind { imageCache == nil ? .original : .copy }
    }

    private struct ConnectionState {
        var errors = 0
        var pausedUntil = Date.distantPast
    }

    private struct Waiting {
        let id: UInt64
        let resource: Resource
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
    private let wait: @Sendable (ContinuousClock.Instant) async throws -> Void
    private let imageCacheSetting = ImageCacheSetting()
    private let loads = CachedLoads<Resource, CoverFile>(capacity: 0, costLimit: 0,
                                                        stopsWithLastCaller: true, cost: { _ in 0 })
    private var downloads: [Resource: Task<CoverFile?, Never>] = [:]
    private var viewCallers: [Resource: (count: Int, order: UInt64)] = [:]
    private var playbackCallers: [Resource: Int] = [:]
    private var checking: Set<Resource> = []
    private var retryAfter: [Resource: Date] = [:]
    private var missingCopies: [URL: Date] = [:]
    private var connections: [String: ConnectionState] = [:]
    private var waiting: [Waiting] = []
    private var occupied: Set<UInt64> = []
    private var occupiedByChecks: Set<UInt64> = []
    private var serial: UInt64 = 0

    public init(disk: CoverDiskCache, http: any CoverHTTP, maximumLoads: Int = 6,
                isImage: @escaping @Sendable (Data) -> Bool,
                now: @escaping @Sendable () -> Date = { Date() },
                wait: @escaping @Sendable (ContinuousClock.Instant) async throws -> Void = { try await Task.sleep(until: $0) }) {
        self.disk = disk
        self.http = http
        self.maximumLoads = max(1, maximumLoads)
        self.isImage = isImage
        self.now = now
        self.wait = wait
    }

    public nonisolated var imageCache: String? { imageCacheSetting.read() }

    public nonisolated func setImageCache(_ base: String?) {
        imageCacheSetting.write(base)
    }

    /// ADR 0049 item 20: the player accepts fewer formats than a list, so an original on the disk is not always sufficient.
    public func hasPlayerOriginal(at url: URL) -> Bool {
        disk.read(url).map { ArtworkPolicy.accepts($0.data, for: .url(url: url.absoluteString)) } ?? false
    }

    public func copy(for request: CoverRequest, use: Use, matching address: URL? = nil) async -> CoverFile? {
        guard let base = imageCache, let request = request.copy,
              let url = request.downloadURL(imageCache: base), address == nil || address == url else { return nil }
        return await file(for: Resource(url: url, imageCache: base), use: use)
    }

    public func file(for url: URL, use: Use) async -> CoverFile? {
        await file(for: Resource(url: url), use: use)
    }

    private func file(for resource: Resource, use: Use) async -> CoverFile? {
        guard use != .early || resource.kind == .copy else { return nil }
        guard use == .playback || !Task.isCancelled else { return nil }
        if let hit = cached(resource) {
            let time = now()
            if time.timeIntervalSince(hit.entry.checkedAt) >= 7 * 24 * 60 * 60,
               !checking.contains(resource), time >= (retryAfter[resource] ?? .distantPast), canRequest(resource) {
                checking.insert(resource)
                Task { await self.check(resource, hit: hit) }
            }
            return CoverFile(data: hit.data, cameFromDisk: true, version: hit.version, kind: resource.kind)
        }
        guard canRequest(resource) else { return nil }
        if use == .playback {
            playbackCallers[resource, default: 0] += 1
            promote(resource)
        } else if use == .view {
            serial += 1
            viewCallers[resource, default: (0, serial)].count += 1
        }
        let result = await loads.value(for: resource, keepsRunning: use == .playback) {
            await self.download(resource)
        }
        if use == .playback {
            playbackCallers[resource, default: 0] -= 1
            if playbackCallers[resource] == 0 { playbackCallers[resource] = nil }
        } else if use == .view {
            viewCallers[resource]?.count -= 1
            if viewCallers[resource]?.count == 0 { viewCallers[resource] = nil }
        }
        return use != .playback && Task.isCancelled ? nil : result
    }

    private func cached(_ resource: Resource) -> CoverDiskCache.Hit? {
        guard let hit = disk.read(resource.url, kind: resource.kind) else { return nil }
        if resource.imageCache != nil && (!ArtworkPolicy.acceptsCopy(hit.data) || !isImage(hit.data)) {
            disk.remove(resource.url, kind: resource.kind)
            return nil
        }
        return hit
    }

    var waitingLoads: Int { waiting.count }
    var activeChecks: Int { checking.count }
    var sharedRequests: Int { get async { await loads.sharedRequests } }

    /// Removes a cover that does not decode. A newer cover at the same address stays.
    public func remove(_ file: CoverFile, for url: URL) {
        guard let version = file.version, disk.version(of: url, kind: file.kind) == version else { return }
        disk.remove(url, kind: file.kind)
    }

    private func download(_ resource: Resource) async -> CoverFile? {
        if let task = downloads[resource] { return await task.value }
        serial += 1
        let id = serial
        guard await acquire(resource, id: id, isCheck: false) else { return nil }
        guard !Task.isCancelled else {
            release(id)
            return nil
        }
        if let task = downloads[resource] {
            release(id)
            return await task.value
        }
        // A load that ended during the wait can have stored this cover.
        if let hit = cached(resource) {
            release(id)
            return CoverFile(data: hit.data, cameFromDisk: true, version: hit.version, kind: resource.kind)
        }
        guard canRequest(resource) else {
            release(id)
            return nil
        }

        let (stream, result) = AsyncStream<CoverFile?>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let task = Task {
            var iterator = stream.makeAsyncIterator()
            return await iterator.next() ?? nil
        }
        downloads[resource] = task
        // The download can store a copy after the caller receives nil.
        Task {
            let timeout = startCopyTimeout(resource, id: id) {
                result.yield(nil)
                result.finish()
            }
            let file: CoverFile?
            if let response = await fetch(resource, countsConnectionErrors: hasDemand(for: resource)),
               accepts(response, for: resource) {
                let version = store(response, for: resource)
                file = CoverFile(data: response.body, cameFromDisk: false, version: version, kind: resource.kind)
            } else {
                file = nil
            }
            timeout?.cancel()
            downloads[resource] = nil
            release(id)
            result.yield(file)
            result.finish()
        }
        return await task.value
    }

    private func startCopyTimeout(_ resource: Resource, id: UInt64, expire: @escaping @Sendable () -> Void = {})
        -> Task<Void, Never>? {
        guard resource.imageCache != nil else { return nil }
        let deadline = ContinuousClock().now.advanced(by: .seconds(2))
        return Task {
            do { try await wait(deadline) }
            catch { return }
            guard !Task.isCancelled else { return }
            expire()
            leaveLimit(id)
        }
    }

    private func check(_ resource: Resource, hit: CoverDiskCache.Hit) async {
        serial += 1
        let id = serial
        guard await acquire(resource, id: id, isCheck: true) else {
            checking.remove(resource)
            return
        }
        defer {
            release(id)
            checking.remove(resource)
        }
        guard canRequest(resource) else { return }
        let url = resource.url
        var headers: [String: String] = [:]
        if let etag = hit.entry.etag { headers["If-None-Match"] = etag }
        else if let modified = hit.entry.lastModified { headers["If-Modified-Since"] = modified }
        let timeout = startCopyTimeout(resource, id: id)
        defer { timeout?.cancel() }
        guard let response = await fetch(resource, headers: headers) else {
            if resource.imageCache == nil { retryAfter[resource] = now().addingTimeInterval(3600) }
            return
        }
        // A download can store a newer cover while this check runs.
        let current = disk.version(of: url, kind: resource.kind)
        guard current == hit.version || (current == nil && response.status != 304) else { return }
        if response.status == 304 {
            if noStore(response) { disk.remove(url, kind: resource.kind) }
            else {
                disk.confirm(url, version: hit.version, etag: response.etag ?? hit.entry.etag,
                             lastModified: response.lastModified ?? hit.entry.lastModified, checkedAt: now(),
                             kind: resource.kind)
            }
            retryAfter[resource] = nil
        } else if accepts(response, for: resource) {
            store(response, for: resource)
            retryAfter[resource] = nil
        } else if resource.imageCache == nil {
            retryAfter[resource] = now().addingTimeInterval(3600)
        }
    }

    private func canRequest(_ resource: Resource) -> Bool {
        guard let base = resource.imageCache else { return true }
        let time = now()
        if let expiry = missingCopies[resource.url], expiry <= time {
            missingCopies[resource.url] = nil
        }
        return base == imageCache && missingCopies[resource.url] == nil
            && time >= (connections[base]?.pausedUntil ?? .distantPast)
    }

    private func hasDemand(for resource: Resource) -> Bool {
        viewCallers[resource] != nil || playbackCallers[resource] != nil
    }

    private func fetch(_ resource: Resource, headers: [String: String] = [:],
                       countsConnectionErrors: Bool = true) async -> CoverHTTPResponse? {
        guard canRequest(resource) else { return nil }
        do {
            let response = try await http.get(resource.url, headers: headers, maximumBytes: ArtworkPolicy.urlMaximumBytes)
            receivedStatus(response.status, for: resource)
            return response
        } catch let error as CoverHTTPBodyError {
            receivedStatus(error.status, for: resource)
        } catch {
            if countsConnectionErrors || hasDemand(for: resource),
               let base = resource.imageCache, !(error is CancellationError),
               (error as? URLError)?.code != .cancelled, (error as? URLError)?.code != .dataLengthExceedsMaximum {
                let time = now()
                var state = connections[base, default: ConnectionState()]
                if time >= state.pausedUntil {
                    state.errors += 1
                    if state.errors == 3 {
                        state.errors = 0
                        state.pausedUntil = time.addingTimeInterval(300)
                    }
                    connections[base] = state
                }
            }
        }
        return nil
    }

    private func receivedStatus(_ status: Int, for resource: Resource) {
        guard let base = resource.imageCache else { return }
        connections[base]?.errors = 0
        if status == 404 {
            let time = now()
            missingCopies = missingCopies.filter { $0.value > time }
            missingCopies[resource.url] = time.addingTimeInterval(3600)
        }
    }

    private func accepts(_ response: CoverHTTPResponse, for resource: Resource) -> Bool {
        response.status == 200 && response.body.count <= ArtworkPolicy.urlMaximumBytes
            && (resource.imageCache == nil || ArtworkPolicy.acceptsCopy(response.body)) && isImage(response.body)
    }

    private func noStore(_ response: CoverHTTPResponse) -> Bool {
        (response.cacheControl ?? "").split(separator: ",").contains {
            $0.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)[0].trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() == "no-store"
        }
    }

    @discardableResult
    private func store(_ response: CoverHTTPResponse, for resource: Resource) -> UInt64? {
        if noStore(response) {
            disk.remove(resource.url, kind: resource.kind)
            return nil
        }
        return disk.write(response.body, for: resource.url, etag: response.etag,
                          lastModified: response.lastModified, checkedAt: now(), kind: resource.kind)
    }

    private func acquire(_ resource: Resource, id: UInt64, isCheck: Bool) async -> Bool {
        if Task.isCancelled { return false }
        if !isCheck && playbackCallers[resource, default: 0] > 0 { return true }
        if occupied.count < maximumLoads && (!isCheck || occupiedByChecks.count < Self.maximumChecks) {
            occupy(id, isCheck: isCheck)
            return true
        }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled { continuation.resume(returning: false) }
                else { waiting.append(Waiting(id: id, resource: resource, isCheck: isCheck, continuation: continuation)) }
            }
        } onCancel: {
            Task { await self.cancelWaiting(id) }
        }
    }

    private func cancelWaiting(_ id: UInt64) {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: index).continuation.resume(returning: false)
    }

    private func promote(_ resource: Resource) {
        // More than one can wait, because a load that was canceled can still be in the list.
        while let index = waiting.firstIndex(where: { $0.resource == resource && !$0.isCheck }) {
            waiting.remove(at: index).continuation.resume(returning: true)
        }
    }

    private func occupy(_ id: UInt64, isCheck: Bool) {
        occupied.insert(id)
        if isCheck { occupiedByChecks.insert(id) }
    }

    private func release(_ id: UInt64) {
        occupiedByChecks.remove(id)
        leaveLimit(id)
    }

    /// ADR 0049 item 22: a slow copy leaves the limit of 6. A slow check stays in the limit of 2 until its request ends.
    private func leaveLimit(_ id: UInt64) {
        occupied.remove(id)
        while occupied.count < maximumLoads, let index = nextWaiting() {
            let next = waiting.remove(at: index)
            occupy(next.id, isCheck: next.isCheck)
            next.continuation.resume(returning: true)
        }
    }

    private func nextWaiting() -> Int? {
        var firstView: (index: Int, order: UInt64)?
        var firstEarly: Int?
        for (index, load) in waiting.enumerated() where !load.isCheck {
            if let order = viewCallers[load.resource]?.order {
                if order < (firstView?.order ?? .max) { firstView = (index, order) }
            } else if firstEarly == nil {
                firstEarly = index
            }
        }
        if let ready = firstView?.index ?? firstEarly { return ready }
        return occupiedByChecks.count < Self.maximumChecks ? waiting.indices.first : nil
    }
}
