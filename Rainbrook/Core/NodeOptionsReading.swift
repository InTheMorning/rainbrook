import Foundation
import MusicIndexFFI

/// The options read of one node, for many subscribers (musicindex ADR 0125 R-API-4). The crate owns the rules.
/// The list runner has one view stream, so this type gives each view to its subscribers.
@MainActor
final class NodeOptionsReading {
    nonisolated let runner: ListRunner<NodeOptionsRead>
    private let updates: ValueUpdates<NodeOptionsView>
    private let filter: SavedCatalogFilter
    private let scene: SceneActivity
    private var relay: Task<Void, Never>?
    private var isStopped = false

    init(base: URL, http: any MusicIndexHTTP, filter: SavedCatalogFilter, scene: SceneActivity) {
        let list = NodeOptionsRead(baseUrl: base.absoluteString)
        updates = ValueUpdates(list.view(language: appLanguage))
        runner = ListRunner(list: list, http: http)
        self.filter = filter
        self.scene = scene
    }

    isolated deinit { relay?.cancel() }

    /// The runner follows the scene before the first open event, so a read in the background sends no request.
    func start() async {
        let views = await runner.views
        await runner.follow(scene)
        relay = Task { [weak self] in
            for await view in views {
                guard !Task.isCancelled else { break }
                self?.receive(view)
            }
        }
    }

    /// The node changed. The saved filter gets the default fields, and each stream and wait ends.
    func stop() async {
        isStopped = true
        relay?.cancel()
        filter.setFields(MusicIndexClient.defaultNodeOptions.filterFields)
        updates.finish()
        await runner.stop()
    }

    func view() -> NodeOptionsView { updates.value }

    func subscription() -> (NodeOptionsView, AsyncStream<NodeOptionsView>) { updates.subscription() }

    func views() -> AsyncStream<NodeOptionsView> { updates.values() }

    func open() async -> NodeOptionsView? {
        let (_, changes) = updates.subscription()
        await runner.send(.open)
        // The stream only tells of a change. The view of the runner is the one that includes the open event.
        var view = await runner.view
        if !Self.isSettled(view) {
            for await _ in changes {
                view = await runner.view
                if Self.isSettled(view) { break }
            }
        }
        guard !isStopped, !Task.isCancelled, Self.isSettled(view) else { return nil }
        // The caller can open a list at once, so the filter must have the fields now.
        apply(view)
        return view
    }

    private static func isSettled(_ view: NodeOptionsView) -> Bool {
        switch view.state {
        case .known, .failed: true
        case .idle, .loading: false
        }
    }

    private func receive(_ view: NodeOptionsView) {
        guard !isStopped else { return }
        apply(view)
        updates.send(view)
    }

    /// The saved filter gets the fields of the node. A failed read with no known options gives the default fields.
    private func apply(_ view: NodeOptionsView) {
        if let options = view.options {
            filter.setFields(options.filterFields)
        } else if case .failed = view.state {
            filter.setFields(MusicIndexClient.defaultNodeOptions.filterFields)
        }
    }
}
