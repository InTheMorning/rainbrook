#if os(iOS)
import Foundation
import Combine
#if SWIFT_PACKAGE
import RainbrookCore
#endif

struct FollowReadID: Hashable {
    let follows: [Follow]
    let isActive: Bool
}

@MainActor
final class FollowsModel: ObservableObject {
    @Published private(set) var list = FollowList()
    @Published private(set) var isLoaded = false
    @Published private(set) var liveTab = LiveTab()
    private var followedFeeds = FollowedFeeds()
    private var feedsList: FollowList?
    private var liveList: FollowList?
    private var reading = false
    let client = MusicIndexClient(http: BrowserHTTP())
    private let store: FollowFileStore
    private var loading: Task<FollowList, Never>?
    private var saving: Task<Void, Never>?

    init() {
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

    /// ADR 0037 §Follows item 5 and §The Live tab item 5: reads only while the tab shows.
    func refresh(includeLive: Bool) async {
        await load()
        while reading {
            do { try await Task.sleep(for: .milliseconds(50)) }
            catch { return }
        }
        guard !Task.isCancelled else { return }
        reading = true
        defer { reading = false }
        let snapshot = list
        // MusicIndexClient keeps its Retry-After stop on the uptime clock, as SearchView gives it.
        // The wall clock gives only the Unix time of the Live tab.
        let now = ProcessInfo.processInfo.systemUptime
        let unixNow = Int(Date().timeIntervalSince1970)
        if feedsList != snapshot || followedFeeds.isDue(now: now) {
            var feeds = followedFeeds
            await feeds.read(snapshot, client: client, now: now)
            guard !Task.isCancelled, list == snapshot else { return }
            followedFeeds = feeds
            feedsList = snapshot
        }
        guard includeLive, liveList != snapshot || liveTab.isDue(now: now) else { return }
        var tab = liveTab
        await tab.refresh(
            feeds: followedFeeds.allFeeds,
            artistKeys: snapshot.follows.filter { $0.kind == .artistName }.map(\.key),
            client: client, now: now, unixNow: unixNow
        )
        guard !Task.isCancelled, list == snapshot else { return }
        liveTab = tab
        liveList = snapshot
    }

    func contains(_ follow: Follow) -> Bool {
        list.contains(kind: follow.kind, key: follow.key)
    }

    /// ADR 0037 §The pages item 1: gives the live rows of a followed artist.
    func liveRows(for follow: Follow) -> [LiveTab.Row] {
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
