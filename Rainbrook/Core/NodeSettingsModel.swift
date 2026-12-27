import Foundation
import MusicIndexFFI
import Observation

public struct NodeSettingsDraft: Codable, Equatable, Sendable {
    public var address = defaultNode()
    public var index = ""
    public var imageCache = ""

    public init() {}

    fileprivate var overrides: Overrides {
        Overrides(index: index.isEmpty ? nil : index,
                  imageCache: imageCache.isEmpty ? nil : imageCache,
                  lyrics: nil, relay: nil)
    }
}

struct NodeSettingsStore {
    /// The lyrics base is not kept (musicindex ADR 0157 R-NODE-4 item 5). A snapshot from an earlier build can have
    /// one, and the decoder ignores it.
    struct Bases: Codable {
        let index: String
        let imageCache: String?
        /// A snapshot from before musicindex ADR 0157 R-NODE-8 has no relay base. Then the relay base is the index base
        /// (R-NODE-8 item 2).
        let relay: String?
        /// The base of the push sender. A snapshot from before musicindex ADR 0172 R-PUSH-2 has none.
        let push: String?

        init(_ services: Services) {
            index = services.index
            imageCache = services.imageCache
            relay = services.relay
            push = services.push
        }

        var services: Services {
            Services(index: index, imageCache: imageCache, lyrics: nil, relay: relay ?? index, push: push)
        }
    }

    struct Snapshot: Codable {
        var settings = NodeSettingsDraft()
        var services: Bases?
        var advertised: Bases?
        var lastGoodRead: Date?
    }

    private static let key = "rainbrook.nodeSettings"
    let defaults: UserDefaults

    func read() -> Snapshot {
        guard let bytes = defaults.data(forKey: Self.key),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: bytes) else { return Snapshot() }
        return snapshot
    }

    func write(_ snapshot: Snapshot) {
        defaults.set(try? JSONEncoder().encode(snapshot), forKey: Self.key)
    }
}

@MainActor
@Observable
public final class NodeSettingsModel {
    public enum Result: Equatable {
        case saved
        case invalidAddress(NodeAddressError)
        case invalidList
        case connectionFailed
        case indexStatus(Int)

        public var text: String {
            switch self {
            case .saved: appText("Saved.")
            case .invalidAddress(.Scheme): appText("The address is not valid: Use the https or http scheme.")
            case .invalidAddress(.Form): appText("The address is not valid: The base has an invalid form.")
            case .invalidAddress(.NotPrivate): appText("The address is not valid: Use a private IP address with http.")
            case .invalidList: appText("The node gave a list that is not valid.")
            case .connectionFailed: appText("Rainbrook cannot connect to the node.")
            case .indexStatus(let status): appText("The index answered with status %@.", String(status))
            }
        }
    }

    private static let noOverrides = Overrides(index: nil, imageCache: nil, lyrics: nil, relay: nil)
    private static let refreshAge: TimeInterval = 24 * 60 * 60
    private let http: any MusicIndexHTTP
    private let debugIndexBase: URL?
    private let now: () -> Date
    private let store: NodeSettingsStore
    private var snapshot: NodeSettingsStore.Snapshot
    private var checkedAtStart = false
    private var changeNumber = 0
    private var pendingApplication: Task<Void, Never>?

    public var applyImageCache: (String?) -> Void = { _ in }
    public var applyIndexBase: (URL) async -> Void = { _ in }
    public private(set) var services: Services
    public private(set) var advertised: Services
    public private(set) var isChecking = false
    public private(set) var result: Result?
    public var settings: NodeSettingsDraft { snapshot.settings }
    /// The stored addresses come from a read of the node, and not from the defaults of the app.
    public var isNodeRead: Bool { snapshot.lastGoodRead != nil }
    public var host: String { URL(string: settings.address)?.host ?? settings.address }
    public var indexBase: URL { debugIndexBase ?? URL(string: services.index) ?? URL(string: defaultNode())! }

    public init(http: any MusicIndexHTTP, defaults: UserDefaults = .standard,
                debugIndexBase: URL? = nil, now: @escaping () -> Date = Date.init) {
        self.http = http
        self.debugIndexBase = debugIndexBase
        self.now = now
        let store = NodeSettingsStore(defaults: defaults)
        let snapshot = store.read()
        self.store = store
        self.snapshot = snapshot
        let settings = snapshot.settings
        advertised = snapshot.advertised?.services ?? Self.fallback(settings.address, overrides: Self.noOverrides)
        services = snapshot.services?.services ?? Self.fallback(settings.address, overrides: settings.overrides)
    }

    public func save(_ draft: NodeSettingsDraft) async {
        await check(draft, reset: false)
    }

    public func reset() async {
        await check(NodeSettingsDraft(), reset: true)
    }

    public func refreshAtStart() async {
        guard !checkedAtStart, !isChecking, debugIndexBase == nil else { return }
        checkedAtStart = true
        if let lastGoodRead = snapshot.lastGoodRead, now().timeIntervalSince(lastGoodRead) <= Self.refreshAge {
            return
        }
        let number = changeNumber
        let settings = settings
        guard let bases = try? await readServices(settings),
              number == changeNumber, !Task.isCancelled else { return }
        await keep(settings, services: bases.services, advertised: bases.advertised, readAt: now())
    }

    private func check(_ draft: NodeSettingsDraft, reset: Bool) async {
        guard !isChecking else { return }
        changeNumber += 1
        isChecking = true
        result = nil
        defer { isChecking = false }
        if reset {
            // R-NODE-6 item 3: Reset applies the default node at once. A failed check then does not keep the
            // bases of the old node. The start read gets the list later.
            let fallback = Self.fallback(draft.address, overrides: Self.noOverrides)
            await keep(draft, services: fallback, advertised: fallback, readAt: nil)
        }
        do {
            _ = try checkNodeAddress(text: draft.address)
            for base in [draft.overrides.index, draft.overrides.imageCache].compactMap({ $0 }) {
                _ = try checkNodeAddress(text: base)
            }
            let bases = try await readServices(draft)
            let readAt = debugIndexBase == nil ? now() : nil
            let index = debugIndexBase?.absoluteString ?? bases.services.index
            guard let url = URL(string: nodeOptionsUrl(baseUrl: index)) else { throw URLError(.badURL) }
            let reply = try await http.get(url)
            guard reply.status == 200 else {
                result = .indexStatus(reply.status)
                return
            }
            try Task.checkCancellation()
            await keep(draft, services: bases.services, advertised: bases.advertised, readAt: readAt)
            result = .saved
        } catch let error as NodeAddressError {
            result = .invalidAddress(error)
        } catch let error as ServicesError {
            switch error {
            case .List: result = .invalidList
            case .Request: result = .connectionFailed
            case .Node(let cause), .Override(_, let cause): result = .invalidAddress(cause)
            }
        } catch {
            result = .connectionFailed
        }
    }

    private func readServices(_ draft: NodeSettingsDraft) async throws -> (services: Services, advertised: Services) {
        let response: ListResponse
        if debugIndexBase != nil {
            response = .notFound
        } else {
            let address = try serviceListUrl(node: draft.address)
            response = await listResponse(address)
        }
        let services = try nodeServices(node: draft.address, response: response, overrides: draft.overrides)
        guard URL(string: services.index) != nil else { throw URLError(.badURL) }
        let advertised = try nodeServices(node: draft.address, response: response, overrides: Self.noOverrides)
        return (services, advertised)
    }

    private func listResponse(_ address: String) async -> ListResponse {
        guard let url = URL(string: address), let reply = try? await http.get(url) else { return .failed }
        switch reply.status {
        case 200: return .body(bytes: reply.body)
        case 404: return .notFound
        default: return .failed
        }
    }

    private func keep(_ settings: NodeSettingsDraft, services: Services, advertised: Services, readAt: Date?) async {
        let previousBase = indexBase
        let kept = NodeSettingsStore.Bases(services)
        let keptAdvertised = NodeSettingsStore.Bases(advertised)
        snapshot = .init(settings: settings, services: kept, advertised: keptAdvertised, lastGoodRead: readAt)
        store.write(snapshot)
        self.services = kept.services
        self.advertised = keptAdvertised.services
        applyImageCache(services.imageCache)
        let base = indexBase
        guard base != previousBase else {
            await pendingApplication?.value
            return
        }
        let previous = pendingApplication
        let apply = applyIndexBase
        let task = Task {
            await previous?.value
            await apply(base)
        }
        pendingApplication = task
        await task.value
    }

    private static func fallback(_ address: String, overrides: Overrides) -> Services {
        (try? nodeServices(node: address, response: .notFound, overrides: overrides))
            ?? Services(index: defaultNode(), imageCache: nil, lyrics: nil, relay: defaultNode(), push: nil)
    }
}
