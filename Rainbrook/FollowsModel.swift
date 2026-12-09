#if os(iOS)
import Foundation
import Combine
import OSLog
import MusicIndexFFI
import RainbrookCore

@MainActor
final class FollowsModel: ObservableObject {
    private static let log = Logger(subsystem: "org.rainbrook.Rainbrook", category: "musicindex")
    @Published private(set) var list = FollowList()
    @Published private(set) var isLoaded = false
    @Published private(set) var liveTab: LiveTabView
    let liveRunner: ListRunner<LiveTabList>
    private var followedFeeds = FollowedFeeds()
    private var feedsList: FollowList?
    private var feedsFilter: ListFilter?
    private var reading = false
    let client: MusicIndexClient
    private let store: FollowFileStore
    private var loading: Task<FollowList, Never>?
    private var saving: Task<Void, Never>?

    init() {
        // Only a debug build reads the test argument for the base address. A release build uses defaultBase.
        #if DEBUG
        let choice = MusicIndexClient.base(
            argument: UserDefaults.standard.string(forKey: MusicIndexClient.baseArgumentKey), debugBuild: true)
        #else
        let choice = MusicIndexClient.base(argument: nil, debugBuild: false)
        #endif
        if let rejected = choice.rejected {
            Self.log.error("Rejected musicindex API base \(rejected, privacy: .public). The app uses the default.")
        }
        let client = MusicIndexClient(http: BrowserHTTP(), base: choice.base)
        self.client = client
        let live = LiveTabList(baseUrl: client.base.absoluteString)
        liveTab = live.view()
        liveRunner = ListRunner(list: live, http: client.http)
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        store = FollowFileStore(fileURL: folder.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("follows.json"))
    }

    func load() async {
        guard !isLoaded else { return }
        if loading == nil { loading = Task { await store.load() } }
        guard let loading else { return }
        let saved = await loading.value
        guard !isLoaded else { return }
        list = saved
        isLoaded = true
        self.loading = nil
    }

    /// Reads the followed feeds when the follows change.
    func refreshLiveFollows() async {
        await load()
        await sendLiveFollows()
        while reading {
            do { try await Task.sleep(for: .milliseconds(50)) }
            catch { return }
        }
        guard !Task.isCancelled else { return }
        reading = true
        defer { reading = false }
        let snapshot = list
        let now = ProcessInfo.processInfo.systemUptime
        let filter = SavedCatalogFilter.shared.filter
        if feedsList != snapshot || feedsFilter != filter || followedFeeds.isDue(now: now) {
            var feeds = followedFeeds
            await feeds.read(snapshot, client: client, now: now)
            guard !Task.isCancelled, list == snapshot, SavedCatalogFilter.shared.filter == filter else { return }
            followedFeeds = feeds
            feedsList = snapshot
            feedsFilter = filter
        }
        await sendLiveFollows()
    }

    private var liveFeeds: [String] {
        Array(followedFeeds.feeds.filter { list.follows.contains($0.key) }.values.flatMap { $0 })
    }

    private var artistKeys: [String] { list.follows.filter { $0.kind == .artistName }.map(\.key) }

    func openLive(isActive: Bool) async {
        _ = await client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
        await liveRunner.bindFilter(SavedCatalogFilter.shared)
        if !isActive { await liveRunner.send(.appPaused) }
        else {
            await liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                              unixSecs: Int64(Date().timeIntervalSince1970)))
        }
        await liveRunner.send(.open(feeds: liveFeeds, artistKeys: artistKeys,
                                    nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    private func sendLiveFollows() async {
        await liveRunner.send(.follows(feeds: liveFeeds, artistKeys: artistKeys,
                                       nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    func receiveLive(_ view: LiveTabView) { liveTab = view }

    func contains(_ follow: Follow) -> Bool {
        list.contains(kind: follow.kind, key: follow.key)
    }

    /// ADR 0037 §The pages item 1: gives the live rows of a followed artist.
    func liveRows(for follow: Follow) -> [LiveTabRow] {
        guard contains(follow), let feeds = followedFeeds.feeds.first(where: {
            $0.key.kind == follow.kind && $0.key.key == follow.key
        })?.value else { return [] }
        let guids = Set(feeds)
        return (liveTab.liveNow + liveTab.startingSoon).filter { guids.contains($0.feedGuid) }
    }

    func toggle(_ follow: Follow) {
        guard isLoaded else { return }
        if contains(follow) { list.remove(kind: follow.kind, key: follow.key) }
        else { list.add(follow) }
        let snapshot = list
        let previous = saving
        saving = Task {
            await previous?.value
            await store.save(snapshot)
        }
    }
}

private struct BrowserHTTP: MusicIndexHTTP {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        let (body, response) = try await URLSession.shared.data(from: url)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (response.statusCode, response.value(forHTTPHeaderField: "Retry-After"), body)
    }
}
#endif
