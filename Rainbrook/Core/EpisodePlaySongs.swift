import Foundation
import MusicIndexFFI

private struct EpisodeSongsIO: ResumableList {
    let model: EpisodeSongs

    func update(event: EpisodeSongsEvent) -> [ListEffect] { model.update(event: event) }
    func view(language: String) {}

    static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                         unixSecs: Int64) -> EpisodeSongsEvent {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }

    static func networkFailed(request: UInt64) -> EpisodeSongsEvent { .networkFailed(request: request) }
    static func clock(nowMs: UInt64, unixSecs: Int64) -> EpisodeSongsEvent { .clock(nowMs: nowMs) }
    static func appResumed(nowMs: UInt64, unixSecs: Int64) -> EpisodeSongsEvent { .appResumed(nowMs: nowMs) }
    static func filter(_ filter: ListFilter) -> EpisodeSongsEvent? { nil }
    // The episode model has no `.closed` input. The runner stops when the play releases it.
    static var closed: EpisodeSongsEvent { .clock(nowMs: 0) }
    static func isClosed(_ event: EpisodeSongsEvent) -> Bool { false }
}

/// The songs of one episode play, for the player (ADR 0035 §The songs of an episode).
@MainActor
public protocol EpisodePlayerSongs: AnyObject {
    var ranges: [EpisodeSongRange] { get }
    /// Each song of the episode, with what the reads know now.
    func rows(language: String) -> [EpisodeSongRow]
    /// The index in `rows` of the current song, or nil before the first song.
    func currentIndex(at position: Double) -> Int?
    /// The text of the button that opens the song list.
    func buttonText(at position: Double, language: String) -> String
    /// The start of each song as a part of the duration.
    func marks(duration: Double?) -> [Double]
    /// The song to show at `position`, or nil to show the episode.
    func shownSong(at position: Double) -> EpisodeSongDisplay?
    /// The target of **Previous**.
    func previousPosition(from position: Double) -> Double
    /// The target of **Next**, or nil for the next item of the queue.
    func nextPosition(from position: Double, duration: Double?) -> Double?
}

/// Keeps the song model and the visits that wait for a read (ADR 0047).
@MainActor
public final class EpisodePlaySongs<VisitContext>: EpisodePlayerSongs {
    public struct Payment {
        public let moment: PlayMoment
        public let payload: RelayValuePayload
        public let show: BoostShow?
        public let artist: String?
        public let context: VisitContext
    }

    public struct HeartInputs: Equatable {
        public let song: CurrentSong?
        public let isKnownSong: Bool
        public let hasValue: Bool?
    }

    private struct Visit {
        let split: UInt32
        let moment: PlayMoment
        let context: VisitContext
    }

    private let playID: String
    private let episode: RelayTrackPlay
    private let client: MusicIndexClient
    private let model: EpisodeSongs
    private let runner: ListRunner<EpisodeSongsIO>
    public let ranges: [EpisodeSongRange]
    public private(set) var position: Double = 0
    private var waiting: [Visit] = []
    private var ended = false
    private var reads: Task<Void, Never>?

    public init?(client: MusicIndexClient, value: BoostTrackValue, playID: String) {
        guard let model = newEpisodeSongs(baseUrl: client.base.absoluteString, value: value) else { return nil }
        self.playID = playID
        episode = value.play
        self.client = client
        self.model = model
        ranges = model.ranges()
        runner = ListRunner(list: EpisodeSongsIO(model: model), http: client.http)
    }

    deinit {
        reads?.cancel()
        Task { [runner] in await runner.stop() }
    }

    public func start(onUpdate: @escaping @MainActor () -> Void) {
        guard reads == nil else { return }
        reads = Task { [client, runner] in
            let views = await runner.views
            let scene = await client.sceneActivity()
            await runner.followResume(of: scene)
            let options = await Self.options(of: client, scene: scene)
            guard !Task.isCancelled else { return }
            await runner.send(.nodeOptions(options: options))
            await runner.send(.open)
            for await _ in views {
                guard !Task.isCancelled else { return }
                onUpdate()
            }
        }
    }

    /// The songs of a play open also in the background, so they do not wait for the options there. They then use the
    /// known options or the default options.
    private static func options(of client: MusicIndexClient, scene: SceneActivity) async -> NodeOptions {
        let opened = await withTaskGroup(of: NodeOptions?.self) { group in
            group.addTask { await client.openNodeOptions()?.options }
            group.addTask {
                await scene.waitUntilInactive()
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        if let opened { return opened }
        return await client.knownNodeOptions() ?? MusicIndexClient.defaultNodeOptions
    }

    public func move(to position: Double) {
        guard position.isFinite else { return }
        self.position = position
        apply(.position(position: position))
    }

    public func shownSong(at position: Double) -> EpisodeSongDisplay? {
        model.shownSong(position: position)
    }

    public func rows(language: String) -> [EpisodeSongRow] { model.songs(language: language) }

    public func currentIndex(at position: Double) -> Int? {
        model.currentIndex(position: position).map(Int.init)
    }

    public func buttonText(at position: Double, language: String) -> String {
        model.buttonText(position: position, language: language)
    }

    public func marks(duration: Double?) -> [Double] { model.marks(duration: duration) }

    public func previousPosition(from position: Double) -> Double {
        model.previous(position: position)
    }

    public func nextPosition(from position: Double, duration: Double?) -> Double? {
        model.next(position: position, duration: duration)
    }

    public func sheetOpened(at position: Double) {
        apply(.sheetOpened(position: position))
    }

    private func apply(_ event: EpisodeSongsEvent) {
        // Read the new position before the next player update.
        let effects = model.update(event: event)
        guard !effects.isEmpty else { return }
        Task { await runner.perform(effects) }
    }

    public func manualBoost(at position: Double, language: String) -> EpisodeBoost {
        model.boost(position: position, playId: playID, language: language)
    }

    /// True for the payload of a song, and false for the payload of the episode itself.
    public func isSong(_ payload: RelayValuePayload) -> Bool {
        payload.feedGuid != episode.feedGuid || payload.itemGuid != episode.itemGuid
    }

    public func heartInputs(for song: CurrentSong?) -> HeartInputs {
        guard let song else { return HeartInputs(song: nil, isKnownSong: false, hasValue: false) }
        switch model.songPayment(split: song.split, playId: song.playId) {
        case .known: return HeartInputs(song: song, isKnownSong: true, hasValue: true)
        case .reading: return HeartInputs(song: song, isKnownSong: false, hasValue: nil)
        case .unknown, .failed: return HeartInputs(song: song, isKnownSong: false, hasValue: false)
        }
    }

    public func songLeft(split: UInt32, moment: PlayMoment, context: VisitContext) {
        waiting.append(Visit(split: split, moment: moment, context: context))
    }

    public func takePayments() -> [Payment] {
        var payments: [Payment] = []
        waiting.removeAll { visit in
            switch model.songPayment(split: visit.split, playId: visit.moment.playId) {
            case .reading: return false
            case .unknown, .failed: return true
            case .known(let payload, let show):
                let artist = ranges.first { $0.split == visit.split }
                    .flatMap { model.shownSong(position: $0.start)?.artist }
                payments.append(Payment(moment: visit.moment, payload: payload, show: show, artist: artist,
                                        context: visit.context))
                return true
            }
        }
        return payments
    }

    public func end() { ended = true }

    public var canRemove: Bool { ended && waiting.isEmpty }
}
