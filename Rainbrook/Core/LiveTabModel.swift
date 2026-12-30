import Foundation
import Observation
import MusicIndexFFI

/// The state of the Live tab (musicindex ADR 0140 R-LIVETAB-1). The crate list owns the rules of the segments.
@MainActor @Observable
public final class LiveTabModel {
    public private(set) var view: LiveTabView
    public let runner: ListRunner<LiveTabList>
    private let client: MusicIndexClient
    private let filter: SavedCatalogFilter
    private let preferences: ListPreferences
    private let scene: SceneActivity
    private let fixedSegment: LiveSegment?

    /// A list with a `fixedSegment` does not use the stored segment of the Live tab.
    public init(client: MusicIndexClient, http: any MusicIndexHTTP, base: URL, filter: SavedCatalogFilter = .shared,
                preferences: ListPreferences = ListPreferences(), scene: SceneActivity = .shared,
                fixedSegment: LiveSegment? = nil) {
        let list = LiveTabList(baseUrl: base.absoluteString)
        view = list.view(language: appLanguage)
        runner = ListRunner(list: list, http: http)
        self.client = client
        self.filter = filter
        self.preferences = preferences
        self.scene = scene
        self.fixedSegment = fixedSegment
    }

    /// Shows each view of the list until the task stops. The views and the stored segment come before the read of the
    /// node options. Thus a segment tap shows at once, also when the node gives no answer.
    public func run(feeds: @escaping @MainActor () -> [String], stationFeeds: @escaping @MainActor () -> [String],
                    received: @MainActor (LiveTabView) -> Void) async {
        let views = await runner.views
        if let fixedSegment {
            await runner.send(.segment(segment: fixedSegment, nowMs: Self.nowMs, unixSecs: Self.unixSecs))
        } else if let event = preferences.liveSegmentEvent(nowMs: Self.nowMs, unixSecs: Self.unixSecs) {
            await runner.send(event)
        }
        guard !Task.isCancelled else { return }
        async let opened: Void = open(feeds: feeds, stationFeeds: stationFeeds)
        for await view in views {
            guard !Task.isCancelled else { break }
            self.view = view
            received(view)
        }
        await opened
    }

    /// The first request of the list needs the filter fields of the node, so the list opens after the node options.
    private func open(feeds: @MainActor () -> [String], stationFeeds: @MainActor () -> [String]) async {
        _ = await client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
        guard !Task.isCancelled else { return }
        await runner.bindFilter(filter)
        await runner.sendState(of: scene)
        await runner.send(.open(feeds: feeds(), nowMs: Self.nowMs, unixSecs: Self.unixSecs))
        await runner.send(.stations(feedGuids: stationFeeds()))
    }

    public func select(_ segment: LiveSegment) async {
        preferences.setLiveSegment(segment)
        await runner.send(.segment(segment: segment, nowMs: Self.nowMs, unixSecs: Self.unixSecs))
    }

    /// The empty text shows only after a read ended with no item (ADR 0058 item 79). Before the first read ends and
    /// after a failed read, the app does not know if an item is live.
    public static func showsEmptyText(_ segment: LiveSegmentView) -> Bool {
        segment.state == .idle && segment.readAtMs != nil && segment.liveNow.isEmpty && segment.startingSoon.isEmpty
    }

    private static var nowMs: UInt64 { ListRunner<LiveTabList>.nowMs() }
    private static var unixSecs: Int64 { Int64(Date().timeIntervalSince1970) }
}
