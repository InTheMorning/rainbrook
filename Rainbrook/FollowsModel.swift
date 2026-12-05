#if os(iOS)
import Foundation
import Combine
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
final class FollowsModel: ObservableObject {
    @Published private(set) var list = FollowList()
    @Published private(set) var isLoaded = false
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

    func contains(_ follow: Follow) -> Bool {
        list.contains(kind: follow.kind, key: follow.key)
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
