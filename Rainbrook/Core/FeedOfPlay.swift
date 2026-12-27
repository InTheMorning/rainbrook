import MusicIndexFFI

/// Keeps the index answer of one feed: the feed of the source that plays, or the feed of the current live song
/// (musicindex ADR 0173 R-PLAYERLINK-4). Only an answer with the status 200 gives a value.
@MainActor
public final class FeedOfPlay {
    public typealias Read = @Sendable (_ source: PlayerSongFeed) async -> PlayFeed?

    public private(set) var source: PlayerSongFeed?
    public private(set) var feed: PlayFeed?
    private var title: String?
    private var task: Task<Void, Never>?
    /// The title changed while a read was open, so a failure of that read does not end the reads of the new title.
    private var readsAgainAfterFailure = false
    private let read: Read
    private let changed: @MainActor () -> Void

    /// `changed` runs before each change of `feed`.
    public init(read: @escaping Read, changed: @escaping @MainActor () -> Void) {
        self.read = read
        self.changed = changed
    }

    deinit { task?.cancel() }

    /// Reads the feed one time for each new source. After a failed read, a new title of the same source reads again.
    public func show(_ source: PlayerSongFeed?, title: String) {
        let isNewTitle = title != self.title
        self.title = title
        if source == self.source {
            guard isNewTitle, feed == nil else { return }
            guard task == nil else {
                readsAgainAfterFailure = true
                return
            }
        }
        start(source)
    }

    /// Reads the feed again from a different index node. An answer of the earlier node gives no value.
    public func readAgain() { start(source) }

    private func start(_ source: PlayerSongFeed?) {
        task?.cancel()
        task = nil
        readsAgainAfterFailure = false
        self.source = source
        set(nil)
        guard let source, !source.feedGuid.isEmpty else { return }
        task = Task { [weak self, read] in
            let answer = await read(source)
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            if answer == nil, self.readsAgainAfterFailure {
                self.start(source)
            } else {
                self.set(answer)
            }
        }
    }

    private func set(_ value: PlayFeed?) {
        guard value != feed else { return }
        changed()
        feed = value
    }
}
