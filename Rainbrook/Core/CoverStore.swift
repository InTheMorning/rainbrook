import Foundation

public protocol CoverHTTP: Sendable {
    /// Throws when the response body exceeds maximumBytes. With allowsConstrained false, the request does not use a
    /// network in Low Data Mode and throws CoverHTTPConstrainedError.
    func get(_ url: URL, headers: [String: String], maximumBytes: Int, allowsConstrained: Bool) async throws
        -> CoverHTTPResponse
}

public struct CoverHTTPConstrainedError: Error {
    public init() {}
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

    /// Shows a cancellation at once. The cancellation of the shared load comes later, in its own task.
    private final class EarlyCaller: @unchecked Sendable {
        private let lock = NSLock()
        private var canceled = false

        var isCanceled: Bool { lock.withLock { canceled } }
        func cancel() { lock.withLock { canceled = true } }
    }

    private struct Transfer {
        let id: UInt64
        let task: Task<CoverFile?, Never>
        /// True after a view or the player asked for the cover. The request then runs to its end.
        var isWanted: Bool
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
    private var earlyCallers: [Resource: [EarlyCaller]] = [:]
    /// The requests that run. A copy can arrive after the timeout of its load.
    private var transfers: [Resource: Transfer] = [:]
    /// The value is false while only early loads asked for the check.
    private var checking: [Resource: Bool] = [:]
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
            if checking[resource] != nil {
                if use != .early { checking[resource] = true }
            } else if time.timeIntervalSince(hit.entry.checkedAt) >= 7 * 24 * 60 * 60,
                      time >= (retryAfter[resource] ?? .distantPast), canRequest(resource) {
                checking[resource] = use != .early
                Task { await self.check(resource, hit: hit) }
            }
            return CoverFile(data: hit.data, cameFromDisk: true, version: hit.version, kind: resource.kind)
        }
        guard canRequest(resource) else { return nil }
        let early = use == .early ? EarlyCaller() : nil
        if use == .playback {
            playbackCallers[resource, default: 0] += 1
            promote(resource)
        } else if use == .view {
            serial += 1
            viewCallers[resource, default: (0, serial)].count += 1
        } else if let early {
            earlyCallers[resource, default: []].append(early)
        }
        if use != .early { transfers[resource]?.isWanted = true }
        // The new caller can need a load that waits only because its early callers stopped.
        startWaiting()
        var result = await withTaskCancellationHandler {
            await loads.value(for: resource, keepsRunning: use == .playback) {
                await self.download(resource)
            }
        } onCancel: {
            early?.cancel()
        }
        if use == .playback {
            playbackCallers[resource, default: 0] -= 1
            if playbackCallers[resource] == 0 { playbackCallers[resource] = nil }
        } else if use == .view {
            viewCallers[resource]?.count -= 1
            if viewCallers[resource]?.count == 0 { viewCallers[resource] = nil }
        } else if let early {
            // ADR 0049 item 28: a visible row uses the original after the timeout, but an early load waits for the copy.
            if result == nil, !Task.isCancelled {
                if let transfer = transfers[resource] {
                    result = await withTaskCancellationHandler {
                        await transfer.task.value
                    } onCancel: {
                        early.cancel()
                        Task { await self.remove(early, for: resource) }
                    }
                } else {
                    result = storedFile(resource)
                }
            }
            remove(early, for: resource)
        }
        return use != .playback && Task.isCancelled ? nil : result
    }

    /// ADR 0049 item 30: the last early caller stops a request that no view and no player asked for. Call this after the
    /// caller left `loads`. A view that comes later then starts a new request and does not join the stopped one.
    private func remove(_ early: EarlyCaller, for resource: Resource) {
        earlyCallers[resource]?.removeAll { $0 === early }
        guard earlyCallers[resource]?.isEmpty != false else { return }
        earlyCallers[resource] = nil
        guard let transfer = transfers[resource], !transfer.isWanted else { return }
        transfers[resource] = nil
        downloads[resource] = nil
        transfer.task.cancel()
        release(transfer.id)
    }

    private func storedFile(_ resource: Resource) -> CoverFile? {
        cached(resource).map {
            CoverFile(data: $0.data, cameFromDisk: true, version: $0.version, kind: resource.kind)
        }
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
        repeat {
            guard await acquire(resource, id: id, isCheck: false) else { return nil }
            if hasCaller(for: resource) { break }
            release(id)
        } while true
        guard !Task.isCancelled else {
            release(id)
            return nil
        }
        if let task = downloads[resource] {
            release(id)
            return await task.value
        }
        // A load that ended during the wait can have stored this cover.
        if let file = storedFile(resource) {
            release(id)
            return file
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
        let transfer = Task {
            let timeout = startCopyTimeout(resource, id: id) {
                result.yield(nil)
                result.finish()
            }
            let file: CoverFile?
            if let response = await fetch(resource, isCheck: false),
               accepts(response, for: resource) {
                let version = store(response, for: resource)
                file = CoverFile(data: response.body, cameFromDisk: false, version: version, kind: resource.kind)
            } else {
                file = nil
            }
            timeout?.cancel()
            // A new request for this cover can run after a stop of this one.
            if transfers[resource]?.id == id {
                downloads[resource] = nil
                transfers[resource] = nil
            }
            release(id)
            result.yield(file)
            result.finish()
            return file
        }
        transfers[resource] = Transfer(id: id, task: transfer, isWanted: hasDemand(for: resource))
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
            checking[resource] = nil
            return
        }
        defer {
            release(id)
            checking[resource] = nil
        }
        guard canRequest(resource) else { return }
        let url = resource.url
        var headers: [String: String] = [:]
        if let etag = hit.entry.etag { headers["If-None-Match"] = etag }
        else if let modified = hit.entry.lastModified { headers["If-Modified-Since"] = modified }
        let timeout = startCopyTimeout(resource, id: id)
        defer { timeout?.cancel() }
        guard let response = await fetch(resource, headers: headers, isCheck: true) else {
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

    private func hasCaller(for resource: Resource) -> Bool {
        hasDemand(for: resource) || earlyCallers[resource]?.contains { !$0.isCanceled } == true
    }

    /// False while only early loads need the request. ADR 0049 items 31 and 32 apply to such a request.
    private func isWanted(_ resource: Resource, isCheck: Bool) -> Bool {
        isCheck ? checking[resource] == true : hasDemand(for: resource)
    }

    private func fetch(_ resource: Resource, headers: [String: String] = [:], isCheck: Bool) async -> CoverHTTPResponse? {
        guard !Task.isCancelled, canRequest(resource) else { return nil }
        let wanted = isWanted(resource, isCheck: isCheck)
        do {
            let response = try await http.get(resource.url, headers: headers, maximumBytes: ArtworkPolicy.urlMaximumBytes,
                                              allowsConstrained: wanted)
            receivedStatus(response.status, for: resource)
            return response
        } catch is CoverHTTPConstrainedError {
            // A visible row can join an early request that Low Data Mode does not permit.
            guard !Task.isCancelled, !wanted, isWanted(resource, isCheck: isCheck) else { return nil }
            return await fetch(resource, headers: headers, isCheck: isCheck)
        } catch let error as CoverHTTPBodyError {
            receivedStatus(error.status, for: resource)
        } catch {
            if !Task.isCancelled, wanted || isWanted(resource, isCheck: isCheck),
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
        if occupied.count < maximumLoads && (isCheck ? occupiedByChecks.count < Self.maximumChecks : hasCaller(for: resource)) {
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
        startWaiting()
    }

    private func startWaiting() {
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
            } else if firstEarly == nil, hasCaller(for: load.resource) {
                firstEarly = index
            }
        }
        if let ready = firstView?.index ?? firstEarly { return ready }
        return occupiedByChecks.count < Self.maximumChecks ? waiting.firstIndex { $0.isCheck } : nil
    }
}
