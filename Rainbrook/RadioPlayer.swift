#if os(iOS)
import AVFoundation
import Combine
import MediaPlayer
import MusicIndexFFI
import UIKit
import RainbrookCore

/// ADR 0020 §Stream quality: the read of one source of a station or a live item.
private struct SourceReading: Sendable {
    /// The variants of a master playlist. Empty for each other source.
    var variants: [HlsVariant] = []
    var isHLS = false
    /// The target duration of a source that is a media playlist.
    var targetDuration: Double?
    /// The URL that gives the ICY titles, or nil for the source URL (`IcecastRange`).
    var icecastURL: URL?
}

/// ADR 0020 §Stream quality: what the player plays for one source.
private struct PlaybackStream: Sendable {
    /// The media playlist of the variant, the master playlist when the variant has a separate audio playlist, or the
    /// source URL as it is.
    let url: URL
    /// The variant, or nil when the app plays the URL as it is.
    let variant: HlsVariant?
    /// The maximum bitrate. 0 means no maximum.
    let peakBitRate: Double
    /// ADR 0035 §Pause and Stop: true when the station URL gave a playlist. Else the stream is Icecast.
    let isHLS: Bool
    /// ADR 0035 §The HLS window item 2: the target duration of the media playlist, or nil when the read failed.
    var targetDuration: Double?

    /// A URL that the app plays as it is, with no read of a playlist.
    static func plain(_ url: URL) -> PlaybackStream {
        PlaybackStream(url: url, variant: nil, peakBitRate: 0, isHLS: false, targetDuration: nil)
    }
}

/// The values that change each second while audio plays. A view that observes only `RadioPlayer` does not draw again for
/// them, so a list keeps its frame rate and an open menu does not pulse (operator report of 2026-12-29).
@MainActor
final class PlaybackProgress: ObservableObject {
    /// ADR 0035 §The HLS window: the seek range of the item, or nil when the item has no window.
    @Published fileprivate(set) var window: HlsWindow?
    /// The play position in seconds, or nil when the source has no seek range.
    @Published fileprivate(set) var position: Double?
    @Published fileprivate(set) var plays = OnDemandPlays().view()
}

@MainActor
final class RadioPlayer: ObservableObject {
    static let shared = RadioPlayer()

    struct PlaybackError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @Published private(set) var state: PlaybackState = .stopped {
        didSet { updateChime() }
    }
    /// The raw ICY text from the stream, with the ID3 title alone (ADR 0027). Nil means no ICY text in this session.
    @Published private(set) var icyText: IcyText?
    @Published private(set) var sourceMenu: SourceSelection?
    let liveSourceChanges = PassthroughSubject<Void, Never>()
    /// ADR 0021 §The status: true during a drop while the network path is not satisfied.
    @Published private(set) var waitingForNetwork = false
    /// ADR 0035 §The sources: the source of the stream that plays. It sets the main control and the lock screen.
    @Published private(set) var transport = TransportSource.icecastStation {
        didSet {
            updateRemoteCommands()
            updateShownSong()
        }
    }
    /// ADR 0035 §The songs of an episode item 8: the song that plays, or nil to show the episode.
    @Published private(set) var shownSong: EpisodeSongDisplay?
    /// ADR 0035 §The songs of an episode items 7 and 11 to 13: the song list of the episode that plays.
    @Published private(set) var songList = EpisodeSongList()
    /// The songs of the current queue item, with its ID. A different current item removes them.
    private var episodeSongs: (itemID: String, songs: any EpisodePlayerSongs)?
    /// A view that shows one of these values observes this object.
    let progress = PlaybackProgress()
    private(set) var window: HlsWindow? {
        get { progress.window }
        set { progress.window = newValue }
    }
    private(set) var position: Double? {
        get { progress.position }
        set {
            progress.position = newValue
            updateShownSong()
        }
    }
    /// ADR 0035 and ADR 0047: the clock of the audio. A pause stops it, and a seek moves it.
    /// `audioClockChanges` sends each new value after the change.
    private(set) var audioClock = AudioClock() {
        didSet { audioClockChanges.send(audioClock) }
    }
    let audioClockChanges = PassthroughSubject<AudioClock, Never>()
    /// The audio time now. The display states and the relay payloads wait on this time.
    var audioTime: Double { audioClock.time(at: Self.uptime) }

    /// ADR 0034 §Persistence: queue changes are saved in their sequence.
    private var queue = PlaybackQueue()
    @Published private(set) var queueView = PlaybackQueue().view()
    /// The rows of **Queue**, **Next from** and **History** in the sequence of the queue screen. Each row has an ID that
    /// stays the same while the row is in its section (musicindex ADR 0171 R-QUEUESELECT-3 item 2).
    @Published private(set) var queueRows: [QueueRow] = []
    /// The rows of **History**, or the reason why the tool **History** has none (musicindex ADR 0171 R-QUEUELOOK-3).
    @Published private(set) var queueHistory = PlaybackQueue().history()
    @Published private(set) var queueFeedGuids: [String] = []
    private let playCounter = OnDemandPlays()
    private(set) var plays: OnDemandView {
        get { progress.plays }
        set { progress.plays = newValue }
    }
    let boostMoments = PassthroughSubject<(OnDemandResult, String, QueueItem), Never>()
    let episodePositions = PassthroughSubject<(String, Double), Never>()

    @discardableResult
    private func updateQueue(_ event: QueueEvent) -> QueueResult {
        let result = queue.update(event: event)
        let view = queue.view()
        if let held = episodeSongs, held.itemID != view.current?.id {
            episodeSongs = nil
            updateShownSong()
        }
        let previous = queueView
        queueView = view
        // The playback position does not change the rows.
        if case .setResumeSeconds = event {} else { updateQueueRows(previous: previous) }
        updateOnDemandTransport()
        queueRevision &+= 1
        saveQueue()
        switch event {
        // `startTrack()` uses the preload after `next`, or drops it.
        case .setResumeSeconds, .next: break
        default: dropPreloadIfNextItemChanged()
        }
        return result
    }

    private func updateQueueRows(previous: MusicIndexFFI.QueueView) {
        let rows = queue.rows()
        if rows != queueRows {
            queueRows = rows
            let history = queue.history()
            if history != queueHistory { queueHistory = history }
        } else if previous.current == queueView.current && previous.context == queueView.context {
            return
        }
        let guids = queue.feedGuids()
        if guids != queueFeedGuids { queueFeedGuids = guids }
    }

    private func updatePlays(_ event: OnDemandEvent) {
        let previous = plays.current
        let previousItem = playItem
        let results = playCounter.update(event: event)
        let next = playCounter.view()
        plays = next
        if let previous, let previousItem {
            for result in results {
                switch result {
                case .songLeft, .left: boostMoments.send((result, previous.playId, previousItem))
                case .boostMoment: break
                }
            }
        }
        guard let play = next.current else { return }
        switch event {
        case .start(_, _, _, let position), .played(let position), .seek(let position):
            episodePositions.send((play.playId, position))
        default: break
        }
    }

    /// Keeps the songs of the play and gives their ranges to the play counter. Gives the position of the play, or nil
    /// when the play is not current.
    func setEpisodeSongs(playID: String, itemID: String, songs: any EpisodePlayerSongs) -> Double? {
        guard plays.current?.playId == playID, plays.current?.itemId == itemID,
              queueView.current?.id == itemID else { return nil }
        episodeSongs = (itemID, songs)
        updatePlays(.songs(itemId: itemID, ranges: songs.ranges))
        updateOnDemandTransport()
        updateShownSong()
        return currentTrackPosition
    }

    /// ADR 0035 §The songs of an episode: calculates the song list again and publishes only a changed value.
    private func updateSongList() {
        var next = EpisodeSongList()
        // A station and a live item have no songs.
        if lastSource == .track, let songs = episodeSongs?.songs {
            next = songList
            next.update(from: songs, position: currentTrackPosition, duration: trackDuration, language: appLanguage)
        }
        if next != songList { songList = next }
    }

    /// ADR 0035 §The songs of an episode: calculates the song list and the shown song again, and publishes only a
    /// changed value.
    func updateShownSong() {
        updateSongList()
        // A station and a live item have their own position and their own names.
        let next = lastSource == .track ? episodeSongs?.songs.shownSong(at: currentTrackPosition) : nil
        guard next != shownSong else { return }
        shownSong = next
        if lastSource == .track { updateNowPlaying() }
    }

    private(set) var playItem: QueueItem?
    private var trackPlayPaused = true
    private var trackTimeObserver: Any?
    private var trackTimePlayer: AVPlayer?

    @Published private(set) var trackDuration: Double? {
        // The song marks are parts of the duration.
        didSet { if trackDuration != oldValue { updateSongList() } }
    }
    @Published private(set) var liveItem: LiveTabRow?
    @Published private(set) var liveItemIsLiveNow = false

    func updateLiveItemStatus(_ rows: [LiveTabRow]) {
        if let id = pendingLaunchLiveID {
            pendingLaunchLiveID = nil
            if playbackID == launchPlaybackID {
                let shown = launchShown(
                    stored: .liveItem(id: id), stationIds: StationsModel.shared.view.rows.map(\.id),
                    liveNowIds: rows.filter(\.canPlay).map(\.id), queueHasCurrent: queueView.current != nil
                )
                if case .liveItem(let liveID) = shown, let row = rows.first(where: { $0.id == liveID && $0.canPlay }) {
                    liveItem = row
                    liveItemIsLiveNow = true
                    lastSource = .icecastStation
                    transport = .icecastStation
                    trackDuration = nil
                    updateNowPlaying()
                }
            }
        }
        liveItemIsLiveNow = rows.contains { $0.id == liveItem?.id }
    }

    /// ADR 0057 §A live item item 1: uses the station playback path.
    func playLiveItem(_ row: LiveTabRow) {
        guard row.canPlay else { return }
        endStationRequest()
        // ADR 0053 §The pause limit item 7: a deadline in the past applies before Play.
        limits.beforePlay()
        if paused, liveItem?.id == row.id, activeURL == row.streamURL {
            resume()
            return
        }
        do {
            try play(liveRow: row)
        } catch {
            fail(error.localizedDescription)
        }
    }

    /// `.track` is each queue item, also an episode. `transport` gives the controls of the item.
    private var lastSource: TransportSource = .icecastStation
    private var queueRevision = 0
    private let queueStore = PlaybackQueueFileStore(fileURL: PlaybackQueueFileStore.defaultFileURL())
    private var queueSaveTask: Task<Void, Never>?
    private let launchSourceStore = PlaybackLaunchSourceFileStore(
        fileURL: PlaybackLogStore.defaultFileURL().deletingLastPathComponent().appendingPathComponent("last-source.json")
    )
    private var launchSource: LastSource?
    private var launchSourceSaveTask: Task<Void, Never>?
    private var pendingLaunchLiveID: String?
    private var launchPlaybackID: UUID?
    private var queueEnded = false

    private let audioCache = AudioCachePlayback.shared
    private var earlyLoad: (itemID: String, url: URL)?
    private var earlyLoadRevision: Int?
    private var usesDirectTrackSource = false
    @Published private var trackMoodbarSource: MoodbarSource?

    var moodbarSource: MoodbarSource? {
        guard !hasPicture, PlayerLayout.SeekSlot(source: transport) == .track else { return nil }
        if let trackMoodbarSource { return trackMoodbarSource }
        // Before the first play, the bar shows the colors of a downloaded track.
        guard player?.currentItem == nil, let item = queueView.current, let source = URL(string: item.audioUrl),
              DownloadModel.shared.playsFromFile(item.trackGuid),
              let file = DownloadStore.standard.file(trackGuid: item.trackGuid) else { return nil }
        return .file(file, source: source)
    }

    private let audioSession = AVAudioSession.sharedInstance()
    private var player: AVQueuePlayer?
    /// The item that `installPlayerItem` started. `AVQueuePlayer` can leave a failed item without a call of this class,
    /// so its own current item is not always the item of this session.
    private var currentItem: AVPlayerItem?
    /// ADR 0034 §The preload of the next item: the item that waits in `player` after `currentItem`.
    private var preload: (itemID: String, url: URL, item: AVPlayerItem)?
    /// The queue revision of the last search for a next item, so that each second does not search again.
    private var preloadRevision: Int?
    /// The player for the picture layer of the player screen (ADR 0058 item 97). A view does not control it.
    var videoPlayer: AVPlayer? { player }
    /// The source that plays has a picture track. A drop and a change of the item keep the value until the new item
    /// is ready, so the full screen stays open.
    var hasPicture: Bool { pictureAspect != nil }
    /// The width of the picture divided by its height.
    @Published private(set) var pictureAspect: Double?
    /// The Library gives the medium of a private item, which sets the controls.
    weak var library: LibraryModel? {
        didSet {
            // A feed read can change the medium of the current item. `contents` publishes before it changes.
            libraryObservation = library?.$contents.sink { [weak self] contents in
                self?.updateOnDemandTransport(tracks: contents.allTracks)
            }
        }
    }
    private var libraryObservation: AnyCancellable?
    private var trackPlayTime = TrackPlayTime()
    /// The station and its primary stream for the same-station check at the start of `play()`.
    private var activeStationID: String?
    private var stationRequestTask: Task<Void, Never>?
    @Published private(set) var stationPlay: StationPlay?
    private var activeURL: URL?
    /// The stream that plays. Each new item of ADR 0021 and ADR 0035 uses it.
    private var currentStream: PlaybackStream?
    /// ADR 0020 §Stream quality: the read of each source of the station at Play, for this playback session. The next
    /// source of the trial and a selected quality use it.
    private var sourceReadings: [URL: SourceReading] = [:]
    /// The target duration of each variant that played in this session, by the URL of the variant.
    private var targetDurations: [String: Double] = [:]
    /// The setting at Play. A change of the setting applies at the next Play.
    private var usualQuality = StreamQualitySetting().quality
    private var request = PlaybackRequest()
    /// Changes at each Play, Stop and interruption. `playAndWait()` waits on this value.
    private var playbackID = UUID()
    /// Changes at each new player item, also at a fallback. Each item callback examines this value.
    private var sessionID = UUID()
    private var itemObservation: NSKeyValueObservation?
    private var playbackObservation: NSKeyValueObservation?
    private var sessionSubscriptions = Set<AnyCancellable>()
    private var itemSubscriptions = Set<AnyCancellable>()
    private var connectionTimeout: Task<Void, Never>?
    private var connectionDeadline: ContinuousClock.Instant?
    private var targetDurationTask: Task<Void, Never>?
    private var resumeDurationTask: Task<Void, Never>?
    /// The time that a connection or a stall can take before playback stops with an error.
    private static let connectionTimeoutSeconds = 20
    /// musicindex ADR 0150 R-SOURCEORDER-2: the trial of the sources of the track, the station or the live item, and the
    /// time limit for the first audio of the current source. Both are nil for a file.
    private var sourceTrial: SourceTrial?
    private var playerSources = PlayerSources()
    private var noAudioSeconds: Int?
    private var currentOutputIDs = Set<String>()
    private var interruptedOutputIDs = Set<String>()
    private var remoteTargets: [(MPRemoteCommand, Any)] = []
    private var chime: AVAudioPlayer?
    private var icyReader: IcyMetadataReader?
    // Audio session activation can block, so it never runs on the main thread.
    private let sessionQueue = DispatchQueue(label: "org.musicindex.rainbrook.audio-session")
    private var sessionActive = false
    private var nowPlayingTitle = StationLines.unknownTitle
    private var nowPlayingArtist = trackLinesDefaultNowPlayingArtist(language: appLanguage)
    /// ADR 0019: the album for Now Playing, or nil when the track has no album.
    private var nowPlayingAlbum: String?
    private var nowPlayingImage: UIImage? {
        didSet { nowPlayingArtworkVersion &+= 1 }
    }
    /// Energy audit item E4: changes with the artwork, so that `nowPlayingGate` sees a new image.
    private var nowPlayingArtworkVersion = 0
    /// Energy audit item E4: sends the Now Playing values only on a change.
    private var nowPlayingGate = NowPlayingGate()
    /// ADR 0021: the last `isSatisfied` value of the network path. The start value is true.
    private var pathSatisfied = true
    /// ADR 0021: the subscription to the network path. It stays for the life of the player.
    private var pathTask: Task<Void, Never>?
    /// ADR 0021 §Two phases: true after the stream that plays gives its first `.playing`.
    /// A new Play, Stop and a fallback set it to false.
    private var hasPlayed = false
    /// ADR 0021 §The stall budget: the task of the drop that runs, or nil when no drop runs.
    private var dropTask: Task<Void, Never>?
    /// ADR 0021 §The stall budget: the seconds since the drop started, or nil when no drop runs. It times the new
    /// items of a drop. The lib model of ADR 0053 counts the budget and gives the chime.
    private var dropSeconds: Int?
    /// ADR 0053: the clock and the lib limits. `limitsTimer` is the one timer at the next deadline.
    private let limitsClock = LimitsClock()
    private lazy var limits = PlaybackLimitsDriver(now: { [limitsClock] in limitsClock.seconds() })
    private var limitsTimer: Task<Void, Never>?
    /// True while `endDrop()` sends its event. See `limitAction`.
    private var deferLimitActions = false
    /// True while the end of a drop comes from the start of a different source.
    private var discardLimitActions = false
    /// ADR 0053 §The offline drop limit item 1: `LimitsView.chimeAllowed` of the drop that runs.
    private var dropChimeAllowed = false {
        didSet { updateChime() }
    }
    /// ADR 0021 §The stall budget: true when the new item for the same stream
    /// waits for a satisfied network path.
    private var newItemWaitsForPath = false
    /// ADR 0021 §The stall budget: the `dropSeconds` value when the last new item of the drop started.
    /// A new item starts a minimum of `newItemIntervalSeconds` after the one before it.
    private var lastNewItemSecond: Int?
    private static let newItemIntervalSeconds = 5
    /// ADR 0021 §The stall budget: a stall that lasts this time with a satisfied path also gets a new item.
    /// AVPlayer can stop loading a live HLS item after a network change, with no item failure.
    private static let stalledItemSeconds = 4
    /// ADR 0035 §Pause and Stop item 2: true while the HLS item is paused. The item and its position stay.
    /// The playback request stays, so a pause is not a Stop. The item callbacks do nothing during a pause.
    private var paused = false
    /// ADR 0035 §A seek is not a stall.
    private var seekWait = SeekWait()
    /// The target of a seek that did not end yet, or nil.
    private var seekTarget: Double?
    /// The seek bar state of the last log line. A new item logs again (hls-seek-window-brief part 1).
    private var loggedSeekBar: Bool?
    /// Identifies the last seek. An older seek that ends does not clear the target of a newer seek.
    private var seekToken: UUID?
    /// The task that examines the wait again when the seek grace ends.
    private var seekRecheck: Task<Void, Never>?
    /// The task that reads the HLS window and the position each second while a station item plays.
    /// `PlayerTicks.windowTaskRuns` gives the rule (energy audit item E4).
    private var windowTask: Task<Void, Never>?
    /// Changes at each Play after a pause, and at each pause. A session activation for an earlier Play does nothing.
    private var resumeID = UUID()

    private init() {
        audioCache.start()
        updateOutput()
        observeAudioSession()
        installRemoteCommands()
        observeNetworkPath()
        observeLimits()
        // This event does not go through `updateQueue`, because the queue of the file replaces only an unchanged queue.
        _ = queue.update(event: .explicitItems(show: SavedCatalogFilter.shared.showExplicit, playing: false))
        let initialPlayback = playbackID
        let load = Task { @MainActor [weak self, queueStore, launchSourceStore] in
            let stored = await queueStore.load()
            let source = await launchSourceStore.load()
            guard let self, self.queueRevision == 0 else { return }
            _ = stored.update(event: .explicitItems(show: SavedCatalogFilter.shared.showExplicit, playing: false))
            self.queue = stored
            let previous = self.queueView
            self.queueView = stored.view()
            self.updateQueueRows(previous: previous)
            guard self.playbackID == initialPlayback else { return }
            self.launchSource = source
            self.launchPlaybackID = initialPlayback
            if case .liveItem(let id) = source { self.pendingLaunchLiveID = id }
            let shown = launchShown(
                stored: source, stationIds: StationsModel.shared.view.rows.map(\.id),
                liveNowIds: nil, queueHasCurrent: self.queueView.current != nil
            )
            // While the live rows are not known, the queue item shows.
            guard shown == .queueItem || shown == .waitForLive else { return }
            self.lastSource = .track
            self.position = stored.view().resumeSeconds
            self.trackDuration = self.validDuration(stored.view().current?.durationSeconds)
            self.transport = self.onDemandTransport
            self.updateNowPlaying()
        }
        observeExplicitSetting(after: load)
        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.keepTrackPosition()
                let backgroundID = UIApplication.shared.beginBackgroundTask()
                let save = self.queueSaveTask
                let sourceSave = self.launchSourceSaveTask
                Task { @MainActor in
                    await save?.value
                    await sourceSave?.value
                    if backgroundID != .invalid { UIApplication.shared.endBackgroundTask(backgroundID) }
                }
            }
            .store(in: &sessionSubscriptions)
    }

    /// Gives each change of the explicit setting to the queue, after the queue of the file is loaded.
    private func observeExplicitSetting(after load: Task<Void, Never>) {
        var (filter, changes) = SavedCatalogFilter.shared.subscription()
        Task { @MainActor [weak self] in
            await load.value
            for await next in changes {
                let changed = next.showExplicit != filter.showExplicit
                filter = next
                if changed { self?.explicitSettingChanged(show: next.showExplicit) }
            }
        }
    }

    /// musicindex ADR 0164 R-EXPLICIT-3 item 11: when the setting goes to off, an explicit track that plays stops and the
    /// next track that can play starts.
    private func explicitSettingChanged(show: Bool) {
        let trackIsShown = lastSource == .track && stationRequestTask == nil
        let playing = trackIsShown && (state == .playing || state == .connecting)
        let result = updateQueue(.explicitItems(show: show, playing: playing))
        guard trackIsShown, result != .none else { return }
        leaveTrackPlay(ended: false)
        startAfterQueueMove(result)
    }

    func playFromControls() {
        do {
            try playOrResume()
        } catch {
            fail(error.localizedDescription)
        }
    }

    func playAndWait() async throws {
        try Task.checkCancellation()
        do {
            try playStationOrResume()
        } catch {
            fail(error.localizedDescription)
            throw error
        }
        await stationRequestTask?.value
        try Task.checkCancellation()
        if state == .stopped { throw PlaybackError(message: appText("Playback stopped before the stream started.")) }
        // ADR 0054 §The source sequence: a change of source changes sessionID, so wait on playbackID.
        let expectedID = playbackID
        while playbackID == expectedID {
            if state == .playing { return }
            if let message = state.errorMessage { throw PlaybackError(message: message) }
            do {
                try await Task.sleep(nanoseconds: 100_000_000)
            } catch {
                if playbackID == expectedID { stop() }
                throw error
            }
        }
        if let message = state.errorMessage { throw PlaybackError(message: message) }
        throw PlaybackError(message: appText("Playback stopped before the stream started."))
    }

    func stop() {
        stop(keepingTrackPosition: true)
    }

    /// Ends the wait for the feed read of a station play.
    private func endStationRequest() {
        stationRequestTask?.cancel()
        stationRequestTask = nil
        StationsModel.shared.cancelPlay()
    }

    private func stop(keepingTrackPosition: Bool) {
        endStationRequest()
        stopSource(keepingTrackPosition: keepingTrackPosition)
    }

    /// Stops the source that plays. A station play that waits continues.
    private func stopSource(keepingTrackPosition: Bool) {
        pauseTrackPlay()
        if keepingTrackPosition { keepTrackPosition() }
        if playerSources.versionPosition != nil {
            trackDuration = validDuration(queueView.current?.durationSeconds)
        }
        request.stop()
        interruptedOutputIDs.removeAll()
        releasePlayer()
        if hasPicture { pictureAspect = nil }
        state = .stopped
        if lastSource == .track {
            position = queueView.resumeSeconds
            audioClock.pause(at: Self.uptime)
            updateNowPlaying()
        } else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            nowPlayingGate.reset()
        }
        deactivateSession()
    }

    /// ADR 0034 §Start, add and remove item 1: starts the selected context item, or the next item that the explicit
    /// setting lets play. `.notPlayable` changes nothing, and the audio continues.
    @discardableResult
    func playContext(_ items: [QueueItem], at index: Int, title: String? = nil, page: QueuePage?,
                     clearUpNext: Bool = false) -> QueueResult {
        guard items.indices.contains(index) else { return .none }
        let result = updateQueue(.startContext(items: items, index: UInt32(index), title: title, clearUpNext: clearUpNext,
                                               page: page))
        if case .notPlayable = result { return result }
        if let current = queueView.current { startQueueItem(current) }
        return result
    }

    @discardableResult
    func playNext(_ items: [QueueItem], startIfIdle: Bool = false) -> QueueResult {
        addQueueItems(.playNext(items: items, startIfIdle: startIfIdle ? state : nil))
    }

    /// ADR 0034 §Add more from the album or the artist.
    func queueMore(in library: LibraryModel, albumTitle: String?) -> QueueMore {
        library.queueMore(queue: queue, albumTitle: albumTitle)
    }

    /// The tracks of `release` that **More from “ALBUM”** adds (musicindex ADR 0171 R-QUEUELOOK-3 item 12).
    func queueTracksToAdd(of release: LibraryRelease) throws -> [LibraryTrack] {
        try queueMoreTracks(tracks: release.tracks, queue: queue)
    }

    @discardableResult
    func addToQueue(_ items: [QueueItem], startIfIdle: Bool = false) -> QueueResult {
        addQueueItems(.addToQueue(items: items, startIfIdle: startIfIdle ? state : nil))
    }

    private func addQueueItems(_ event: QueueEvent) -> QueueResult {
        let result = updateQueue(event)
        if case .play(let item) = result { startQueueItem(item) }
        return result
    }

    func shuffleUpNext() {
        updateQueue(.shuffleUpNext(seed: UInt64.random(in: .min ... .max)))
    }

    func moveUpNext(from source: IndexSet, to destination: Int) {
        updateQueue(.moveUpNext(from: source.map { UInt32($0) }, to: UInt32(clamping: destination)))
    }

    /// The list menu of **Queue** (musicindex ADR 0181 R-PHONEMENU-4). `queueRows` tells the screen to read it again.
    func queueListMenu(selecting: Bool) -> ListMenu? {
        queue.listMenu(selecting: selecting, language: appLanguage)
    }

    /// The selected rows that are still in their section, the count text and the batch actions (musicindex ADR 0171
    /// R-QUEUESELECT-3 item 6).
    func queueSelection(_ rows: [QueueSelectedRow]) -> QueueSelection {
        queue.selection(rows: rows, language: appLanguage)
    }

    /// Does a batch action. The crate makes the ID of each copy from `copyId`, so each call has a new one.
    func batch(_ action: QueueBatchAction, rows: [QueueSelectedRow]) -> QueueResult {
        updateQueue(.batch(action: action, rows: rows, copyId: UUID().uuidString))
    }

    func removeUpNext(at offsets: IndexSet) {
        updateQueue(.removeUpNext(at: offsets.map { UInt32($0) }))
    }

    func restoreUpNext(_ items: [IndexedQueueItem]) {
        updateQueue(.restoreUpNext(items: items))
    }

    /// Takes back the added items that are still in **Queue**.
    func removeAdded(_ ids: [String]) {
        updateQueue(.removeAdded(ids: ids))
    }

    /// musicindex ADR 0170 R-QUEUEROW-1: plays a tapped row of the queue. `index` is the index in the full list of
    /// `queueView` for the section. The crate changes the queue. A source that is not the queue stops here.
    @discardableResult
    func playRow(section: QueueSection, index: Int) -> QueueResult {
        let result = updateQueue(.playRow(section: section, index: UInt32(clamping: index)))
        if case .play(let item) = result { startQueueItem(item) }
        return result
    }

    private func startQueueItem(_ item: QueueItem) {
        // ADR 0047: a new start of the same item continues its play, as in `playContext`.
        if plays.current?.itemId != item.id { leaveTrackPlay(ended: false) }
        stop(keepingTrackPosition: false)
        updatePlays(.seek(position: 0))
        startTrack()
    }

    /// ADR 0035 §Previous and Next of a track items 1, 2 and 4.
    func previousTrack() {
        guard queueView.current != nil else { return }
        if transportPreviousNext(source: transport) == .episodeSongs {
            // ADR 0035 §The songs of an episode item 5: the queue does not change.
            guard let songs = episodeSongs?.songs else { return }
            seekTrack(to: songs.previousPosition(from: currentTrackPosition))
            return
        }
        guard transportPreviousNext(source: transport) == .queueTracks else { return }
        switch updateQueue(.previous(positionSeconds: currentTrackPosition)) {
        case .restart: seekTrack(to: 0)
        case .play:
            leaveTrackPlay(ended: false)
            startTrack()
        default: break
        }
    }

    /// ADR 0035 §Previous and Next of a track item 3.
    func nextTrack() {
        if transportPreviousNext(source: transport) == .episodeSongs {
            // ADR 0035 §The songs of an episode item 6.
            guard let songs = episodeSongs?.songs else { return }
            if let target = songs.nextPosition(from: currentTrackPosition, duration: trackDuration) {
                seekTrack(to: target)
            } else {
                startNextItem()
            }
            return
        }
        guard transportPreviousNext(source: transport) == .queueTracks else { return }
        startNextItem()
    }

    /// ADR 0034 §The end of the queue item 1. An item of each kind that ends goes here, also an episode.
    private func startNextItem() {
        guard queueView.current != nil else { return }
        leaveTrackPlay(ended: false)
        startAfterQueueMove(updateQueue(.next(endAction: QueueSettings().endAction,
                                              hasStation: StationsModel.shared.selected != nil)))
    }

    /// Does the result of a queue event that left the current item.
    private func startAfterQueueMove(_ result: QueueResult) {
        switch result {
        case .play:
            startTrack()
        case .cue(let item):
            trackDuration = validDuration(item.durationSeconds)
            nowPlayingImage = nil
            nowPlayingGate.reset()
            stop(keepingTrackPosition: false)
        case .playStation:
            queueEnded = true
            playStationFromControls()
        case .endOfQueue:
            let end = playerSources.versionPosition == nil
                ? trackDuration ?? position ?? queueView.resumeSeconds : queueView.resumeSeconds
            stop()
            queueEnded = true
            updateQueue(.setResumeSeconds(seconds: end))
            position = end
            updateNowPlaying()
        default: break
        }
    }

    /// ADR 0035 §The seek of an on-demand item item 2: keeps the playback state.
    func seekTrack(to seconds: Double) {
        guard transportSeekRange(source: transport) == .item, queueView.current != nil, seconds.isFinite else { return }
        let target = min(max(0, seconds), trackDuration ?? max(0, seconds))
        // The audio since the last sample can end a song visit before the seek.
        if lastSource == .track, seekTarget == nil { updatePlays(.played(position: currentTrackPosition)) }
        updatePlays(.seek(position: target))
        queueEnded = false
        if currentItem != nil {
            seekItem(to: target)
        } else {
            position = target
            storeTrackPosition(target)
            updateNowPlaying()
        }
    }

    private func startTrackPlayTime() {
        guard lastSource == .track, seekTarget == nil, !paused,
              let item = currentItem else { return }
        trackPlayTime.start(trackGuid: queueView.current?.trackGuid, position: item.currentTime().seconds)
    }

    private func finishTrackPlayTime() {
        if let event = trackPlayTime.finish(position: currentItem?.currentTime().seconds,
                                            duration: trackDuration) {
            library?.send(event)
        }
    }

    private func pauseTrackPlay() {
        finishTrackPlayTime()
        if lastSource == .track, seekTarget == nil { updatePlays(.played(position: currentTrackPosition)) }
        updatePlays(.pause)
        trackPlayPaused = true
    }

    private func leaveTrackPlay(ended: Bool) {
        finishTrackPlayTime()
        if lastSource == .track, seekTarget == nil { updatePlays(.played(position: currentTrackPosition)) }
        updatePlays(.leave(ended: ended))
        playItem = nil
    }

    private func validDuration(_ duration: Double?) -> Double? {
        TrackTimes.validDuration(duration)
    }

    /// ADR 0034 §Persistence: saves each snapshot after the preceding write.
    private func saveQueue() {
        let snapshot = queue.toJson()
        let preceding = queueSaveTask
        queueSaveTask = Task { [queueStore] in
            await preceding?.value
            await queueStore.save(snapshot)
        }
    }

    /// Saves each source change after the preceding write (ADR 0034 §Persistence).
    private func saveLaunchSource(_ source: LastSource) {
        guard launchSource != source else { return }
        launchSource = source
        let preceding = launchSourceSaveTask
        launchSourceSaveTask = Task { [launchSourceStore] in
            await preceding?.value
            await launchSourceStore.save(source)
        }
    }

    /// ADR 0034 §A station and a live item item 2 and §Persistence: keeps the track position.
    private func keepTrackPosition() {
        guard lastSource == .track, queueView.current != nil else { return }
        storeTrackPosition(currentTrackPosition)
    }

    private func storeTrackPosition(_ seconds: Double) {
        if playerSources.versionPosition != nil {
            playerSources.keepVersionPosition(seconds)
        } else {
            updateQueue(.setResumeSeconds(seconds: seconds))
        }
    }

    private var trackResumePosition: Double {
        playerSources.resumePosition(storedPosition: queueView.resumeSeconds)
    }

    var episodeBoostPosition: Double? { plays.current == nil ? nil : currentTrackPosition }

    private var currentTrackPosition: Double {
        let current = [seekTarget, currentItem?.currentTime().seconds, position, trackResumePosition]
            .compactMap { $0 }.first { $0.isFinite }
        return max(0, current ?? 0)
    }

    private func startTrack() {
        guard let current = queueView.current else { return }
        let start = trackStart(of: current)
        guard let audioURL = start.url else {
            // The previous item stops, so that it does not play with the controls and the position of this item.
            queueEnded = false
            stationPlay = nil
            liveItem = nil
            liveItemIsLiveNow = false
            lastSource = .track
            transport = onDemandTransport
            trackDuration = validDuration(current.durationSeconds)
            nowPlayingImage = nil
            stop(keepingTrackPosition: false)
            state = .failed(message: start.block.map { playBlockText(reason: $0, language: appLanguage) }
                ?? appText("Rainbrook has no audio that it can play for this item."))
            return
        }
        request.stop()
        audioCache.cache.use(current: audioURL.isFileURL ? nil : audioURL)
        if earlyLoad?.url != audioURL { audioCache.cache.loadEarly(nil) }
        earlyLoad = nil
        earlyLoadRevision = nil
        let preloaded = takePreload(itemID: current.id, url: audioURL)
        releasePlayer(keeping: preloaded, startingTrack: true)
        playerSources = start.sources
        sourceTrial = start.trial
        noAudioSeconds = start.first?.noAudioSeconds
        queueEnded = false
        endStationRequest()
        stationPlay = nil
        liveItem = nil
        liveItemIsLiveNow = false
        lastSource = .track
        saveLaunchSource(.queue)
        audioClock.pause(at: Self.uptime)
        position = queueView.resumeSeconds
        trackDuration = validDuration(current.durationSeconds)
        nowPlayingImage = nil
        transport = onDemandTransport
        currentStream = PlaybackStream.plain(audioURL)
        request.play()
        // ADR 0034 §The preload of the next item item 5: a loaded item starts with no `connecting` state and no chime.
        state = preloaded?.isPlaybackLikelyToKeepUp == true && sessionActive ? .playing : .connecting
        updateNowPlaying()
        startConnectionTimeout()
        let expectedID = sessionID
        let begin: @MainActor () -> Void = { [weak self] in
            guard let self, self.sessionID == expectedID, let stream = self.currentStream else { return }
            self.playerSources.started(start.first)
            self.updateSourceMenu()
            if let preloaded {
                self.installPlayerItem(preloaded, stream: stream, expectedID: expectedID)
            } else {
                self.startPlayer(stream: stream, expectedID: expectedID)
            }
        }
        if preloaded != nil, sessionActive { begin() } else { activateSessionThen(begin) }
    }

    /// The first source of a queue item. `trial` and `first` are nil for a downloaded file. `block` is the reason why the
    /// item does not play from any source.
    private func trackStart(
        of item: QueueItem
    ) -> (url: URL?, sources: PlayerSources, trial: SourceTrial?, first: TrialSource?, block: PlayBlock?) {
        let source = playbackSource(item: item, downloaded:
            DownloadModel.shared.playsFromFile(item.trackGuid) ? [item.trackGuid] : [],
            showExplicit: SavedCatalogFilter.shared.showExplicit)
        var sources = playerSources
        sources.begin(item: .track, candidates: item.candidates, versions: item.versions)
        switch source {
        case .file(let guid): return (DownloadStore.standard.file(trackGuid: guid), sources, nil, nil, nil)
        case .notPlayable(let reason): return (nil, sources, nil, nil, reason)
        case .stream:
            // musicindex ADR 0150 R-SOURCEORDER-2: the crate gives the first source and each next source.
            let trial = sources.usualTrial()
            let first = TrackSources.start(trial)
            return (first?.url, sources, trial, first, nil)
        }
    }

    // MARK: - ADR 0034 §The preload of the next item

    private func nextQueueItem() -> QueueItem? {
        QueuePreload.nextItem(in: queue, endAction: QueueSettings().endAction,
                              hasStation: StationsModel.shared.selected != nil,
                              showExplicit: SavedCatalogFilter.shared.showExplicit)
    }

    /// Puts the next queue item after the current item in `player`, near the end of the current item. It changes no
    /// play, no position and no queue.
    private func preloadNextItemIfDue() {
        guard lastSource == .track, state == .playing,
              let player, let currentItem, player.currentItem === currentItem else { return }
        let position = currentTrackPosition
        if earlyLoad == nil, earlyLoadRevision != queueRevision {
            let fullyLoaded: Bool
            if case .cached(let source) = trackMoodbarSource {
                fullyLoaded = audioCache.cache.isFullyLoaded(source)
            } else {
                fullyLoaded = false
            }
            if QueuePreload.startsEarlyLoad(position: position, duration: trackDuration, isFullyLoaded: fullyLoaded) {
                earlyLoadRevision = queueRevision
                if let next = nextQueueItem(), let url = trackStart(of: next).url { loadEarly(url, itemID: next.id) }
            }
        }
        guard preload == nil, preloadRevision != queueRevision,
              QueuePreload.starts(position: position, duration: trackDuration,
                                  bufferedAhead: bufferedAheadSeconds()) else { return }
        preloadRevision = queueRevision
        guard let next = nextQueueItem(), let url = trackStart(of: next).url else { return }
        // The cache loads only the current item and the early item, so a local item needs the early load.
        loadEarly(url, itemID: next.id)
        let item = AVPlayerItem(url: audioCache.itemURL(for: url))
        item.preferredForwardBufferDuration = QueuePreload.forwardBufferSeconds
        guard player.canInsert(item, after: currentItem) else { return }
        player.insert(item, after: currentItem)
        preload = (next.id, url, item)
        PlaybackDiagnostics.record("Preload started")
    }

    private func loadEarly(_ url: URL, itemID: String) {
        guard AudioCache.accepts(url), earlyLoad?.itemID != itemID || earlyLoad?.url != url else { return }
        earlyLoad = (itemID, url)
        audioCache.cache.loadEarly(url)
    }

    /// The end action can change the next item with no change of the queue.
    func endActionChanged() {
        dropPreloadIfNextItemChanged()
        earlyLoadRevision = nil
        preloadRevision = nil
    }

    private func dropPreloadIfNextItemChanged() {
        guard preload != nil || earlyLoad != nil else { return }
        let nextID = nextQueueItem()?.id
        if let preload, preload.itemID != nextID {
            dropPreload()
        } else if let earlyLoad, earlyLoad.itemID != nextID {
            dropPreload()
        }
    }

    private func dropPreload(stopEarlyLoad: Bool = true) {
        if stopEarlyLoad {
            audioCache.cache.loadEarly(nil)
            earlyLoad = nil
            earlyLoadRevision = nil
        }
        preloadRevision = nil
        guard let preload else { return }
        player?.remove(preload.item)
        self.preload = nil
        PlaybackDiagnostics.record("Preload dropped")
    }

    /// Gives the preload when it is the first source of `itemID`. A failed preload gives nil, so the usual source trial
    /// of musicindex ADR 0150 R-SOURCEORDER-2 starts.
    private func takePreload(itemID: String, url: URL) -> AVPlayerItem? {
        guard let preload, preload.itemID == itemID, preload.url == url, preload.item.status != .failed,
              trackResumePosition == 0, player?.items().contains(preload.item) == true else { return nil }
        self.preload = nil
        preloadRevision = nil
        let buffered = LoadedAudio.bufferedAhead(currentTime: 0, loadedRanges: Self.loadedRanges(of: preload.item))
        PlaybackDiagnostics.record("Preload used: status \(preload.item.status.rawValue), buffered \(Int(buffered)) s, likely \(preload.item.isPlaybackLikelyToKeepUp)")
        return preload.item
    }

    /// Gives the seconds of loaded audio after the play position, or 0 without an item.
    func bufferedAheadSeconds() -> Double {
        guard let item = currentItem else { return 0 }
        return LoadedAudio.bufferedAhead(currentTime: item.currentTime().seconds,
                                         loadedRanges: Self.loadedRanges(of: item))
    }

    private static func loadedRanges(of item: AVPlayerItem) -> [ClosedRange<Double>] {
        item.loadedTimeRanges.compactMap { value in
            let start = value.timeRangeValue.start.seconds
            let end = CMTimeRangeGetEnd(value.timeRangeValue).seconds
            return start <= end ? start...end : nil
        }
    }

    /// Stores the track for Now Playing. ADR 0008 §Player screen and Now Playing.
    /// ADR 0019: `album` is nil when the track has no album.
    ///
    /// ADR 0034 §Persistence: a stopped queue item keeps Now Playing.
    /// A station changes Now Playing only while playback is active (ADR 0008).
    func setNowPlayingTrack(title: String, artist: String, album: String?, image: UIImage?) {
        nowPlayingTitle = title
        nowPlayingArtist = artist
        nowPlayingAlbum = album
        nowPlayingImage = image
        guard state.canStop || lastSource == .track else { return }
        updateNowPlaying()
    }

    /// ADR 0035 §Pause and Stop: Play continues the last source, with its paused item when available.
    private func playOrResume() throws {
        // ADR 0053 §The pause limit item 7: a deadline in the past applies before Play.
        limits.beforePlay()
        if lastSource == .track {
            // After the pause limit, a selected source has no item, and resume() makes a new one.
            if paused, currentItem != nil || playerSources.hasSelection {
                resume()
            } else if currentItem == nil, queueView.current != nil,
                      !request.wantsPlayback || state == .interrupted || state == .released {
                let storedPosition = queueView.resumeSeconds
                let resumePosition = queueEnded ? 0 : TrackTimes.resumePosition(storedPosition, duration: trackDuration)
                if resumePosition != storedPosition {
                    updateQueue(.setResumeSeconds(seconds: resumePosition))
                }
                startTrack()
            }
            return
        }
        if let liveItem {
            // ADR 0053 §The pause limit item 4: a released live item has no item, and resume() makes a new one.
            // play(liveRow:) does nothing for the same live item while the playback request stays.
            if paused { resume() }
            else { try play(liveRow: liveItem) }
            return
        }
        if paused, let station = StationsModel.shared.selected, station.id == activeStationID,
           station.candidates.firstSource.flatMap(URL.init(string:)) == activeURL {
            resume()
            return
        }
        try play()
    }

    /// ADR 0035 §Pause and Stop item 2: keeps a track or HLS item and its position. Icecast stops (item 1).
    func pause() {
        guard transportMainControl(source: transport, state: .playing) == .pause else {
            stop()
            return
        }
        guard request.wantsPlayback, !paused, state == .playing || state == .connecting else { return }
        guard let player, currentItem != nil else {
            // The item does not exist yet, so there is no position to keep.
            stop()
            return
        }
        pauseTrackPlay()
        paused = true
        resumeID = UUID()
        audioClock.pause(at: Self.uptime)
        // ADR 0035 §Pause and Stop item 3: a pause is not a connection, so no time limit, no drop and no chime.
        connectionTimeout?.cancel()
        connectionTimeout = nil
        connectionDeadline = nil
        endDrop()
        limits.send(LimitsEvent.pause)
        seekWait.audioPlayed()
        seekRecheck?.cancel()
        seekRecheck = nil
        player.pause()
        state = .paused
        updateWindowTask()
        keepTrackPosition()
        logPosition("Pause")
        updateWindow()
        updateNowPlaying()
    }

    /// ADR 0035 §The HLS window item 10: continues the paused item, or makes a new item when the position
    /// is no longer in the window.
    /// The audio clock starts again when the audio plays (`refreshPlayback`), not at the press of Play.
    private func resume() {
        // ADR 0053 §The pause limit item 1: Play ends the pause limit. Only a resume sends it, so a Play during a drop
        // does not end the drop limits.
        limits.send(LimitsEvent.play)
        paused = false
        guard player != nil, let item = currentItem else {
            newItemAfterPause()
            return
        }
        // The item keeps its window current during the pause (`canUseNetworkResourcesForLiveStreamingWhilePaused`).
        updateWindow()
        updateWindowTask()
        let current = seekTarget ?? item.currentTime().seconds
        // With no target duration there is no window. Then the raw seek range tells if the position left it.
        let rawStart = item.seekableTimeRanges.last?.timeRangeValue.start.seconds
        let left = window.map { !$0.contains(position: current) } ?? rawStart.map { current < $0 } ?? false
        if item.status == .failed || (transportHasWindow(source: transport) && left) {
            if item.status == .failed, !hasPlayed, handleLocalItemFailure() { return }
            newItemAfterPause()
            return
        }
        // ADR 0035 §A seek is not a stall: the wait for audio after a pause is the same as the wait after a seek.
        if hasPlayed {
            seekWait.seekStarted(at: Self.uptime)
        } else {
            startConnectionTimeout()
        }
        state = .connecting
        logPosition("Resume")
        updateNowPlaying()
        activateSessionThen { [weak self] in
            self?.startTrackPlayTime()
            self?.player?.play()
        }
    }

    /// ADR 0035 §The HLS window item 10: a new item for the same stream, with the offset of ADR 0020 (item 4).
    /// ADR 0047 §The trigger item 6: the new position drops the boost candidate.
    private func newItemAfterPause() {
        if lastSource == .track {
            keepTrackPosition()
            if let selected = playerSources.selectedTrial(playID: currentTrackPlayID) {
                sourceTrial = selected.trial
                startNextSource(selected.first)
                return
            }
            startTrack()
            return
        }
        guard currentStream != nil else {
            stop()
            playFromControls()
            return
        }
        PlaybackDiagnostics.record("New item after pause")
        // The trial waits for audio again, so a failure of the new item gives the next source.
        _ = sourceTrial.map { TrackSources.same(in: $0) }
        audioClock.positionLost()
        endDrop()
        hasPlayed = false
        releaseItem()
        state = .connecting
        updateNowPlaying()
        startConnectionTimeout()
        updateSourceMenu()
        let expectedID = sessionID
        activateSessionThen { [weak self] in
            guard let self, self.sessionID == expectedID, let stream = self.currentStream else { return }
            self.startPlayer(stream: stream, expectedID: expectedID)
        }
    }

    /// Activates the audio session, because an interruption during the pause can make it inactive.
    /// A pause, a Stop or a new Play before the activation ends makes `action` and the error do nothing.
    private func activateSessionThen(_ action: @escaping @MainActor () -> Void) {
        let expectedResume = resumeID
        let expectedPlayback = playbackID
        let queue = sessionQueue
        Task { @MainActor [weak self] in
            do {
                try await Self.activateSession(on: queue)
            } catch {
                guard let self, self.resumeID == expectedResume, self.playbackID == expectedPlayback,
                      !self.paused else { return }
                self.fail(error.localizedDescription)
                return
            }
            guard let self, self.resumeID == expectedResume, self.playbackID == expectedPlayback,
                  !self.paused, self.request.wantsPlayback else { return }
            self.sessionActive = true
            self.updateChime()
            action()
        }
    }

    /// ADR 0035 §The HLS window items 5 and 6: moves the position in the window.
    func seek(to target: Double) {
        guard let window, request.wantsPlayback else { return }
        let clamped = window.clamp(position: target)
        seekItem(to: clamped)
    }

    private func seekItem(to clamped: Double) {
        guard let player else { return }
        finishTrackPlayTime()
        // ADR 0053 §The pause limit item 1: a seek during a pause starts the limit again.
        limits.send(LimitsEvent.seek)
        // ADR 0035 §A seek is not a stall. A seek during a pause waits for the next Play.
        if hasPlayed, !paused {
            seekWait.seekStarted(at: Self.uptime)
        }
        if let window {
            PlaybackDiagnostics.record(String(format: "Seek: %.1f s behind live", window.distanceBehind(position: clamped)))
        }
        // ADR 0035 and ADR 0047: the waiting display states and payloads move with the audio.
        // A seek that did not end yet has its target as the position, so a second seek measures from that target.
        let current = seekTarget ?? currentItem?.currentTime().seconds ?? clamped
        audioClock.jump(by: current.isFinite ? clamped - current : 0)
        seekTarget = clamped
        let token = UUID()
        seekToken = token
        // A zero tolerance puts the audio at the target, so the clock moves by the true distance.
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) {
            [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.seekToken == token else { return }
                self.seekTarget = nil
                if self.lastSource == .track, let play = self.plays.current {
                    self.episodePositions.send((play.playId, self.currentTrackPosition))
                }
                self.startTrackPlayTime()
                self.updateWindow()
                self.updateShownSong()
                self.updateNowPlaying()
            }
        }
        position = clamped
        if lastSource == .track { storeTrackPosition(clamped) }
        updateNowPlaying()
    }

    /// ADR 0035 §The sources: the controls of the queue item.
    private var onDemandTransport: TransportSource {
        onDemandTransport(tracks: library?.contents.allTracks ?? [])
    }

    private func onDemandTransport(tracks: [LibraryTrack]) -> TransportSource {
        queueView.current.map { item in
            let hasSongs: Bool? = episodeSongs.flatMap { $0.itemID == item.id && !$0.songs.ranges.isEmpty ? true : nil }
            return .onDemand(item, library: tracks, hasSongs: hasSongs)
        } ?? .track
    }

    private func updateOnDemandTransport(tracks: [LibraryTrack]? = nil) {
        guard lastSource == .track else { return }
        let source = tracks.map { onDemandTransport(tracks: $0) } ?? onDemandTransport
        if transport != source { transport = source }
    }

    /// ADR 0035 §The sources: **Forward 30 s** of an episode.
    func goForward() {
        guard transportPreviousNext(source: transport) == .skipBackForward else { return }
        seekTrack(to: currentTrackPosition + skipForwardSeconds())
    }

    /// ADR 0035 §The sources and §The HLS window item 5: **Back 15 s**.
    func goBack() {
        if transportPreviousNext(source: transport) == .skipBackForward {
            seekTrack(to: currentTrackPosition - skipBackwardSeconds())
            return
        }
        guard let window, let position else { return }
        seek(to: window.backPosition(position: position))
    }

    /// ADR 0035 §The HLS window item 7: **Go live** moves to the effective offset behind the live edge.
    func goLive() {
        guard let window else { return }
        seek(to: window.goLivePosition())
    }

    /// A monotonic time in seconds for `SeekWait`.
    private static var uptime: Double { ProcessInfo.processInfo.systemUptime }

    /// ADR 0035 §The HLS window item 1: reads the last seek range and the position of the item.
    private func updateWindow() {
        if transportSeekRange(source: transport) == .item {
            // Operator finding 10 of 2026-12-07: this runs each second, also while the track is paused.
            // Set a published value only when it changes, so that no tick makes the views compute their body again.
            if window != nil { window = nil }
            if let item = currentItem {
                let times = TrackTimes(duration: trackDuration, position: position).reading(
                    itemDuration: item.duration.seconds,
                    queueDuration: playerSources.versionPosition == nil ? queueView.current?.durationSeconds : nil,
                    currentTime: seekTarget ?? item.currentTime().seconds
                )
                if trackDuration != times.duration { trackDuration = times.duration }
                if position != times.position { position = times.position }
            }
            return
        }
        guard transportHasWindow(source: transport), let target = currentStream?.targetDuration,
              let item = currentItem, item.duration.isIndefinite,
              let range = item.seekableTimeRanges.last?.timeRangeValue else {
            if window != nil { window = nil }
            if position != nil { position = nil }
            if transportHasWindow(source: transport) { logSeekBar(window: nil, range: nil, targetDuration: nil) }
            return
        }
        let start = range.start.seconds
        // The binding gives an error for inputs that give no window.
        let newWindow = try? HlsWindow(
            start: start,
            liveEdge: start + range.duration.seconds,
            targetDuration: target,
            bufferSetting: Double(HLSBufferSetting().buffer.seconds)
        )
        let current = seekTarget ?? item.currentTime().seconds
        logSeekBar(window: newWindow, range: range, targetDuration: target)
        if window != newWindow { window = newWindow }
        let newPosition: Double? = newWindow == nil || !current.isFinite ? nil : current
        if position != newPosition { position = newPosition }
    }

    /// ADR 0035 §A seek is not a stall: true when a seek excuses the wait. Then the state is `.connecting`
    /// with no drop, so no chime plays. When the grace ends, the wait is examined again as a stall.
    private func excusedBySeek(expectedID: UUID) -> Bool {
        let now = Self.uptime
        guard dropTask == nil, seekWait.excusesWait(at: now), let remaining = seekWait.remaining(at: now) else {
            return false
        }
        state = .connecting
        updateNowPlaying()
        seekRecheck?.cancel()
        seekRecheck = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000) + 10_000_000)
            } catch {
                return
            }
            self?.refreshPlayback(expectedID: expectedID)
        }
        return true
    }

    func playStationFromControls() {
        do {
            try playStationOrResume()
        } catch {
            fail(error.localizedDescription)
        }
    }

    private func playStationOrResume() throws {
        if lastSource != .track, liveItem == nil {
            try playOrResume()
        } else {
            try play()
        }
    }

    /// The ID of the station that plays now, or nil. A station that connects or waits does not play yet.
    var playingStation: AnyPublisher<String?, Never> {
        $state.combineLatest($transport, $liveItem, $stationPlay).map { state, transport, liveItem, station in
            state == .playing && !transport.isOnDemand && liveItem == nil ? station?.id : nil
        }
        .removeDuplicates()
        .eraseToAnyPublisher()
    }

    /// The live stream that plays now, from a live item or a station, or nil (musicindex ADR 0140 R-LIVEROW-1 item 4).
    var playingStream: AnyPublisher<PlayingStream?, Never> {
        $state.combineLatest($transport, $liveItem).map { [weak self] state, transport, liveItem in
            guard state == .playing, !transport.isOnDemand else { return nil }
            // A change of the source sets the state to connecting, so this address is current.
            return PlayingStream(liveItem: liveItem, source: self?.playerSources.currentURL,
                                 control: transportMainControl(source: transport, state: state))
        }
        .removeDuplicates()
        .eraseToAnyPublisher()
    }

    func stationUnavailable(_ text: String) {
        endStationRequest()
        fail(text)
    }

    func playStation(_ station: StationPlay) {
        do { try play(station: station) } catch {
            endStationRequest()
            fail(error.localizedDescription)
        }
    }

    private func play(liveRow: LiveTabRow? = nil, station: StationPlay? = nil) throws {
        if liveRow == nil, station == nil {
            guard StationsModel.shared.selected != nil else {
                throw PlaybackError(message: appText("Open Rainbrook and add a station first."))
            }
            stationRequestTask?.cancel()
            stationRequestTask = Task { await StationsModel.shared.playSelected() }
            return
        }
        // musicindex ADR 0150 R-SOURCEORDER-3 item 4: the record gives the candidates in trial order.
        // R-SOURCEORDER-3 item 5: the app keeps only the candidates that it can play.
        let candidates = TrackSources.playable(liveRow?.candidates ?? station?.candidates ?? [])
        guard let primaryURL = candidates.firstSource.flatMap(URL.init(string:)) else {
            throw PlaybackError(message: appText("Open Rainbrook and add a station first."))
        }
        if lastSource == .track {
            stationRequestTask = nil
            stop()
            lastSource = .icecastStation
            transport = TransportSource.icecastStation
            trackDuration = nil
        }
        let isLiveNow = liveItem == liveRow ? liveItemIsLiveNow : liveRow?.showsLiveDot == true
        let stationID = liveRow == nil ? station?.id : nil
        if let liveRow { saveLaunchSource(.liveItem(id: liveRow.id)) }
        else if let stationID { saveLaunchSource(.station(id: stationID)) }
        // ADR 0054 §The station list: a tap on a different station starts it.
        if request.wantsPlayback, activeStationID == stationID, activeURL == primaryURL,
           liveItem?.id == liveRow?.id {
            stationPlay = station
            return
        }
        // A change from a playing station to a different station starts a new session
        // for the track info and the boosts. After an interruption, no station is active.
        if request.wantsPlayback, activeStationID != nil || liveItem != nil {
            stop()
        }

        releasePlayer()
        request.stop()
        request.play()
        liveItem = liveRow
        stationPlay = station
        liveItemIsLiveNow = isLiveNow
        lastSource = .icecastStation
        transport = TransportSource.icecastStation
        trackDuration = nil
        activeStationID = stationID
        activeURL = primaryURL
        // ADR 0020 §Stream quality: no stream plays until the read of the master playlists is complete.
        currentStream = nil
        sourceReadings = [:]
        targetDurations = [:]
        let kind: SelectionItem = station.map { play in
            StationsModel.shared.view.rows.first { $0.id == play.id }?.kind == .typed ? .typedStation : .feedStation
        } ?? .liveItem
        usualQuality = StreamQualitySetting().quality
        playerSources.begin(
            item: kind, candidates: candidates, versions: liveRow?.versions ?? station?.versions ?? [],
            storedBandwidth: station?.selectedBandwidth, usualMaximum: usualQuality.maximumBandwidth.map(Int64.init)
        )
        // musicindex ADR 0150 R-SOURCEORDER-2: the crate gives the first source and each next source.
        let trial = playerSources.usualTrial()
        guard let firstSource = TrackSources.start(trial) else {
            throw PlaybackError(message: appText("Open Rainbrook and add a station first."))
        }
        sourceTrial = trial
        noAudioSeconds = firstSource.noAudioSeconds
        // The app reads each source at Play, so a next source starts with no read. The trial gives the order.
        var sourceURLs: [URL] = []
        for url in candidates.flatMap(\.sources).compactMap(URL.init(string:)) where !sourceURLs.contains(url) {
            sourceURLs.append(url)
        }
        sessionActive = false
        state = .connecting
        updateNowPlaying()
        startConnectionTimeout()
        let expectedID = sessionID
        let queue = sessionQueue
        Task { @MainActor [weak self] in
            do {
                try await Self.activateSession(on: queue)
            } catch {
                guard let self, self.sessionID == expectedID else { return }
                self.fail(error.localizedDescription)
                return
            }
            // ADR 0020 §Stream quality: read the master playlists off the main actor, before the first item.
            let readings = await Self.readSources(sourceURLs)
            guard let self, self.sessionID == expectedID, self.request.wantsPlayback else { return }
            self.sourceReadings = Dictionary(zip(sourceURLs, readings), uniquingKeysWith: { first, _ in first })
            let first = self.playbackStream(for: firstSource)
            self.currentStream = first
            self.lastSource = first.isHLS ? .hlsStation : .icecastStation
            self.transport = self.lastSource
            self.sessionActive = true
            self.updateChime()
            self.playerSources.started(firstSource)
            self.updateSourceMenu()
            self.startPlayer(stream: first, expectedID: expectedID)
        }
    }

    /// ADR 0020 §Stream quality: the crate gives the variant and the URL. Call it one time for each start of a source.
    private func playbackStream(for source: TrialSource) -> PlaybackStream {
        let reading = sourceReadings[source.url] ?? SourceReading()
        let playback = playerSources.playback(masterURL: source.url.absoluteString, variants: reading.variants)
        // Do not record a URL.
        PlaybackDiagnostics.record("Variant: \(playback.map { String($0.variant.bandwidth) } ?? "as it is")")
        guard let playback, let url = URL(string: playback.url) else {
            if reading.icecastURL != nil { PlaybackDiagnostics.record("Icecast: range off") }
            return PlaybackStream(url: reading.icecastURL ?? source.url, variant: nil, peakBitRate: usualQuality.peakBitRate,
                                  isHLS: reading.isHLS, targetDuration: reading.targetDuration)
        }
        return PlaybackStream(url: url, variant: playback.variant, peakBitRate: Double(playback.maximumBitrate ?? 0),
                              isHLS: true, targetDuration: targetDurations[playback.variant.url])
    }

    /// ADR 0035 §The HLS window item 2: the target duration is in the media playlist of the variant. The playback does
    /// not wait for this read. The window shows after it.
    private func readTargetDuration(of variant: HlsVariant) {
        targetDurationTask?.cancel()
        guard let url = URL(string: variant.url) else { return }
        targetDurationTask = Task { @MainActor [weak self] in
            let target = await Self.readTargetDuration(url)
            guard let self, !Task.isCancelled, self.currentStream?.variant == variant else { return }
            self.targetDurations[variant.url] = target
            self.currentStream?.targetDuration = target
            self.updateWindow()
        }
    }

    @concurrent
    private nonisolated static func readTargetDuration(_ url: URL) async -> Double? {
        let session = playlistSession()
        defer { session.invalidateAndCancel() }
        return await readPlaylistText(url, session: session).flatMap { hlsTargetDuration(text: $0) }.map(Double.init)
    }

    private nonisolated static func playlistSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = masterReadSeconds
        configuration.timeoutIntervalForResource = masterReadSeconds
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    /// ADR 0020 §Stream quality: reads the master playlist of each source. A read that fails gives no variant.
    @concurrent
    private nonisolated static func readSources(_ urls: [URL]) async -> [SourceReading] {
        let session = playlistSession()
        defer { session.invalidateAndCancel() }
        // The reads run at the same time, so they use a maximum of `masterReadSeconds` together.
        // The connection limit of ADR 0021 runs during the reads.
        return await withTaskGroup(of: (Int, SourceReading).self) { group in
            for (index, url) in urls.enumerated() {
                group.addTask {
                    let isPlaylistAddress = url.pathExtension.lowercased() == "m3u8"
                    async let icecastURL = isPlaylistAddress ? nil : readIcecastURL(url, session: session)
                    let text = await readPlaylistText(url, session: session)
                    // The crate gives no variant for a base URL that it cannot read.
                    // The player plays a Foundation URL. A variant that gives no Foundation URL is not a candidate,
                    // so the selection goes to the next variant that the player can play.
                    let variants = (text.flatMap { try? hlsMasterVariants(text: $0, baseUrl: url.absoluteString) } ?? [])
                        .filter { URL(string: $0.url) != nil }
                    return (index, SourceReading(
                        variants: variants,
                        // A failed read of an .m3u8 address is still HLS. The window then waits for no target duration.
                        isHLS: text != nil || isPlaylistAddress,
                        // A playlist with no variants can be the media playlist.
                        targetDuration: text.flatMap { hlsTargetDuration(text: $0) }.map(Double.init),
                        icecastURL: text == nil ? await icecastURL : nil
                    ))
                }
            }
            var readings: [(Int, SourceReading)] = []
            for await reading in group {
                readings.append(reading)
            }
            return readings.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    /// The time limit of one read of a playlist, in seconds.
    private nonisolated static let masterReadSeconds: TimeInterval = 5
    /// The maximum size of a master playlist. A larger response is not a master playlist.
    private nonisolated static let masterMaximumBytes = 65_536

    /// ADR 0020 §Stream quality: sends the first request of AVPlayer, and gives the URL for a server with a false length.
    /// It gives nil when the player can use the URL as it is, or when the read fails.
    @concurrent
    private nonisolated static func readIcecastURL(_ url: URL, session: URLSession) async -> URL? {
        var request = URLRequest(url: url)
        request.setValue(IcecastRange.probeRange, forHTTPHeaderField: "Range")
        guard let (bytes, response) = try? await session.bytes(for: request) else { return nil }
        // A server that ignores the range sends audio with no stop.
        bytes.task.cancel()
        guard let answer = response as? HTTPURLResponse else { return nil }
        let result = IcecastRange.playbackURL(url, status: answer.statusCode,
                                              contentRange: answer.value(forHTTPHeaderField: "Content-Range"))
        return result == url ? nil : result
    }

    /// Gives the text of the URL when the status is 200 and the text starts with `#EXTM3U`. Else nil.
    /// An Icecast URL sends audio with no stop, so the read stops at the first bytes that are not
    /// a playlist, or at `masterMaximumBytes`.
    @concurrent
    private nonisolated static func readPlaylistText(_ url: URL, session: URLSession) async -> String? {
        do {
            let (bytes, response) = try await session.bytes(from: url)
            defer { bytes.task.cancel() }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let header = Array("#EXTM3U".utf8)
            var data = Data()
            for try await byte in bytes {
                if data.count < header.count, byte != header[data.count] { return nil }
                data.append(byte)
                if data.count > masterMaximumBytes { return nil }
            }
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    private nonisolated static func activateSession(on queue: DispatchQueue) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playback, mode: .default)
                    try session.setActive(true)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func startPlayer(stream: PlaybackStream, expectedID: UUID) {
        if let variant = stream.variant, stream.targetDuration == nil { readTargetDuration(of: variant) }
        var url = stream.url
        if lastSource == .track {
            if !usesDirectTrackSource {
                audioCache.cache.use(current: url)
                url = audioCache.itemURL(for: url)
            }
            if url == stream.url { audioCache.cache.use(current: nil) }
        }
        let item = AVPlayerItem(url: url)
        if lastSource == .track, trackResumePosition > 0, trackDuration == nil {
            // The player reads the audio length before it seeks to the stored position.
            resumeDurationTask = Task { @MainActor [weak self] in
                let duration = try? await item.asset.load(.duration).seconds
                guard let self, self.sessionID == expectedID, !Task.isCancelled else { return }
                self.resumeDurationTask = nil
                let storedPosition = self.trackResumePosition
                let resumePosition = TrackTimes.resumePosition(storedPosition, duration: duration)
                if resumePosition != storedPosition {
                    self.storeTrackPosition(resumePosition)
                    self.position = resumePosition
                }
                self.installPlayerItem(item, stream: stream, expectedID: expectedID)
            }
            return
        }
        installPlayerItem(item, stream: stream, expectedID: expectedID)
    }

    private func installPlayerItem(_ item: AVPlayerItem, stream: PlaybackStream, expectedID: UUID) {
        // ADR 0020 §Stream quality and §The HLS live offset: these properties apply
        // to the primary stream and to the alternate stream.
        // The media playlist of a variant has no other variant, so its value is 0. A master playlist and a URL as it is
        // have a maximum.
        item.preferredPeakBitRate = stream.peakBitRate
        item.configuredTimeOffsetFromLive = CMTime(seconds: Double(HLSBufferSetting().buffer.seconds), preferredTimescale: 1)
        // ADR 0020 §The HLS live offset: the offset applies at the start only. With the preserve property on,
        // AVPlayer jumped back during and after a network gap, because the live edge it knew stopped moving.
        item.automaticallyPreservesTimeOffsetFromLive = false
        // ADR 0020 §The HLS live offset: AVPlayer loads this much audio ahead. Without it, iOS selects
        // a smaller amount, and the cushion does not fill.
        item.preferredForwardBufferDuration = Double(HLSBufferSetting().buffer.seconds)
        // ADR 0035 §The HLS window item 10: the item reads the live playlist during a pause, so the window
        // and the distance stay current, and Play can find a position that left the window.
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = stream.isHLS
        if player == nil {
            player = AVQueuePlayer()
            // The end of an item goes through `startNextItem()`, which reads the position of the item that ended.
            player?.actionAtItemEnd = .pause
            // ADR 0058 item 100: the sound of a video continues in the background.
            player?.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
        }
        guard let newPlayer = player else { return }
        let localItem = isLocalCacheItem(item, source: stream.url)
        newPlayer.allowsExternalPlayback = localItem ? AudioCachePlayback.allowsExternalPlaybackForLocalItem : true
        if newPlayer.currentItem !== item {
            if newPlayer.items().contains(item) {
                newPlayer.advanceToNextItem()
            } else {
                newPlayer.removeAllItems()
                newPlayer.insert(item, after: nil)
            }
        }
        currentItem = item
        if localItem {
            trackMoodbarSource = .cached(stream.url)
        } else if lastSource == .track {
            audioCache.cache.use(current: nil)
            if stream.url.isFileURL, let source = queueView.current.flatMap({ URL(string: $0.audioUrl) }) {
                trackMoodbarSource = .file(stream.url, source: source)
            }
        }
        newPlayer.automaticallyWaitsToMinimizeStalling = true
        if lastSource == .track, trackResumePosition > 0 {
            seekItem(to: trackResumePosition)
        }

        let reader = IcyMetadataReader { [weak self] text in
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == expectedID else { return }
                guard self.lastSource != .track else { return }
                self.icyText = text
            }
        }
        reader.attach(to: item)
        icyReader = reader

        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshPlayback(expectedID: expectedID)
            }
        }
        playbackObservation = newPlayer.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshPlayback(expectedID: expectedID)
            }
        }
        observeItem(item, expectedID: expectedID)
        observeItemLogs(item, expectedID: expectedID)
        updateOutput()
        updateNowPlaying()
        PlaybackDiagnostics.record("New item: played \(hasPlayed), drop \(dropSeconds ?? -1) s")
        windowTask?.cancel()
        windowTask = nil
        loggedSeekBar = nil
        updateWindowTask()
        if lastSource == .track {
            trackTimePlayer = newPlayer
            trackTimeObserver = newPlayer.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main
            ) { [weak self] time in
                let seconds = time.seconds
                Task { @MainActor [weak self] in
                    guard let self, self.sessionID == expectedID, self.seekTarget == nil,
                          self.state == .playing else { return }
                    self.updatePlays(.played(position: seconds))
                    if let item = self.currentItem,
                       let event = self.trackPlayTime.sample(position: item.currentTime().seconds,
                                                             duration: self.trackDuration) {
                        self.library?.send(event)
                    }
                    self.updateWindow()
                    self.updateNowPlaying()
                    self.preloadNextItemIfDue()
                }
            }
        }
        startTrackPlayTime()
        newPlayer.play()
    }

    /// Logs one event with the play position: the seconds behind the live edge and the buffered seconds.
    /// Task diagnosis-task-002: only an item with an indefinite duration (HLS live) has a live edge.
    /// For a progressive stream the seekable range is a byte count estimate, so the log writes "none".
    /// hls-seek-window-brief part 1: one log line when the seek bar shows or goes, with the values.
    private func logSeekBar(window: HlsWindow?, range: CMTimeRange?, targetDuration: Double?) {
        let shows = SeekRangeText.showsBar(window)
        guard loggedSeekBar != shows else { return }
        loggedSeekBar = shows
        PlaybackDiagnostics.record(SeekRangeText.barLine(
            window: window, start: range?.start.seconds, end: range.map { CMTimeRangeGetEnd($0).seconds },
            targetDuration: targetDuration
        ))
    }

    private func logPosition(_ event: String) {
        guard let item = currentItem else {
            PlaybackDiagnostics.record("\(event): no item")
            return
        }
        let now = item.currentTime().seconds
        let buffered = item.loadedTimeRanges.last.map { CMTimeRangeGetEnd($0.timeRangeValue).seconds - now } ?? -1
        let status = player?.timeControlStatus.rawValue ?? -1
        let reason = player?.reasonForWaitingToPlay?.rawValue ?? "none"
        let behindText: String
        if item.duration.isIndefinite {
            let liveEdge = item.seekableTimeRanges.last.map { CMTimeRangeGetEnd($0.timeRangeValue).seconds }
            behindText = String(format: "%.1f s", liveEdge.map { $0 - now } ?? -1)
        } else {
            behindText = "none"
        }
        let bufferedText = String(format: "%.1f", buffered)
        let seekRange = item.seekableTimeRanges.last?.timeRangeValue
        let rangeText = item.duration.isIndefinite
            ? SeekRangeText.range(start: seekRange?.start.seconds, end: seekRange.map { CMTimeRangeGetEnd($0).seconds })
            : "seek range none"
        PlaybackDiagnostics.record("\(event): status \(status), waiting \(reason), behind live \(behindText), buffered \(bufferedText) s, \(rangeText), path \(pathSatisfied)")
    }

    private func refreshPlayback(expectedID: UUID) {
        guard sessionID == expectedID, request.wantsPlayback, !paused, let player else { return }
        logPosition("Status change")
        if currentItem?.status == .failed {
            let error = currentItem?.error as NSError?
            PlaybackDiagnostics.record("Item failed: \(error?.domain ?? "none") \(error?.code ?? 0)")
            if handleLocalItemFailure() { return }
            // ADR 0021 §The stall budget: in the played phase, an item failure is a drop.
            if hasPlayed {
                startDrop(newItem: true)
            } else {
                streamFailed(.couldNotPlay, failure: Self.sourceFailure(error))
            }
            return
        }
        if player.timeControlStatus == .playing {
            startTrackPlayTime()
            if lastSource == .track, let current = queueView.current {
                if plays.current == nil || state != .playing || trackPlayPaused {
                    let priorPlayID = currentTrackPlayID
                    updatePlays(.start(
                        itemId: current.id, playId: UUID().uuidString, durationSeconds: trackDuration, position: currentTrackPosition
                    ))
                    playItem = current
                    trackPlayPaused = false
                    if currentTrackPlayID != priorPlayID { updateSourceMenu() }
                }
            }
            // ADR 0035 §Pause and Stop: the clock stays stopped from the pause until the audio plays again.
            audioClock.resume(at: Self.uptime)
            if !hasPlayed { _ = sourceTrial?.step(input: .audioStarted) }
            hasPlayed = true
            seekWait.audioPlayed()
            seekRecheck?.cancel()
            seekRecheck = nil
            endDrop()
            state = .playing
            connectionTimeout?.cancel()
            connectionTimeout = nil
            connectionDeadline = nil
        } else if hasPlayed {
            pauseTrackPlay()
            if excusedBySeek(expectedID: expectedID) { return }
            startDrop(newItem: false)
            return
        } else if state == .playing, currentItem?.isPlaybackLikelyToKeepUp == true {
            // A preloaded item starts. The time limit of `startTrack()` runs until its first audio.
            return
        } else {
            state = .connecting
            startConnectionTimeout()
        }
        updateNowPlaying()
    }

    /// The 20-second limit of the start phase. ADR 0021 §Two phases: it does not run in the played phase.
    private func startConnectionTimeout(until previousDeadline: ContinuousClock.Instant? = nil) {
        guard connectionTimeout == nil, !hasPlayed else { return }
        let expectedID = sessionID
        let seconds = noAudioSeconds ?? Self.connectionTimeoutSeconds
        let deadline = previousDeadline ?? ContinuousClock.now.advanced(by: .seconds(seconds))
        connectionDeadline = deadline
        connectionTimeout = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(until: deadline)
            } catch {
                return
            }
            guard let self, self.sessionID == expectedID,
                  self.request.wantsPlayback, !self.hasPlayed else { return }
            self.streamFailed(.noResponse(seconds: UInt32(seconds)), failure: .noAudio)
        }
    }

    private func isLocalCacheItem(_ item: AVPlayerItem?, source: URL) -> Bool {
        guard lastSource == .track, let url = (item?.asset as? AVURLAsset)?.url else { return false }
        return url != source
    }

    /// A local item starts one time with the source URL. The time limit of the source continues.
    private func handleLocalItemFailure() -> Bool {
        guard let stream = currentStream, isLocalCacheItem(currentItem, source: stream.url) else { return false }
        audioCache.restart()
        guard !hasPlayed, !usesDirectTrackSource else { return false }
        let deadline = connectionDeadline
        usesDirectTrackSource = true
        audioCache.cache.use(current: nil)
        releaseItem()
        position = trackResumePosition
        state = .connecting
        updateNowPlaying()
        startConnectionTimeout(until: deadline)
        startChangedSource(stream, expectedID: sessionID)
        return true
    }

    /// The player tells if the item has a picture. The media type does not decide it, because an HLS stream can have
    /// only sound (musicindex ADR 0165 R-VIDEO-1 item 3).
    private func updatePicture(_ item: AVPlayerItem) {
        let size = item.presentationSize
        guard size.width > 0, size.height > 0 else {
            if hasPicture, item.status == .readyToPlay { pictureAspect = nil }
            return
        }
        let aspect = Double(size.width / size.height)
        // The variants of an HLS source differ by one pixel.
        if let pictureAspect, abs(pictureAspect - aspect) < 0.01 { return }
        pictureAspect = aspect
    }

    private func observeItem(_ item: AVPlayerItem, expectedID: UUID) {
        item.publisher(for: \.presentationSize).map { _ in () }
            .merge(with: item.publisher(for: \.status).map { _ in () })
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak item] in
                guard let self, let item, self.sessionID == expectedID else { return }
                self.updatePicture(item)
            }
            .store(in: &itemSubscriptions)
        for name in [AVPlayerItem.failedToPlayToEndTimeNotification, AVPlayerItem.didPlayToEndTimeNotification] {
            NotificationCenter.default.publisher(for: name, object: item)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] notification in
                    // ADR 0035 §The HLS window item 10: a failure during a pause waits for the next Play.
                    guard let self, self.sessionID == expectedID, self.request.wantsPlayback, !self.paused else { return }
                    if self.lastSource == .track, notification.name == AVPlayerItem.didPlayToEndTimeNotification {
                        self.leaveTrackPlay(ended: true)
                        self.startNextItem()
                        return
                    }
                    let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError
                    PlaybackDiagnostics.record("Item end: \(notification.name.rawValue), \(error?.domain ?? "none") \(error?.code ?? 0)")
                    if notification.name == AVPlayerItem.failedToPlayToEndTimeNotification,
                       self.handleLocalItemFailure() { return }
                    // ADR 0021 §The stall budget: in the played phase, an item failure or an end of the stream is a drop.
                    if self.hasPlayed {
                        self.startDrop(newItem: true)
                        return
                    }
                    self.streamFailed(.ended, failure: Self.sourceFailure(error))
                }
                .store(in: &itemSubscriptions)
        }
        NotificationCenter.default.publisher(for: AVPlayerItem.playbackStalledNotification, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.sessionID == expectedID, self.request.wantsPlayback, !self.paused else { return }
                self.logPosition("Stall")
                // ADR 0021 §The stall budget: in the played phase, a stall is a drop.
                // ADR 0035 §A seek is not a stall: for 20 s after a seek, it is not a drop.
                if self.hasPlayed {
                    if self.excusedBySeek(expectedID: expectedID) {
                        self.player?.play()
                        return
                    }
                    self.startDrop(newItem: false)
                    self.player?.play()
                    return
                }
                self.state = .connecting
                self.updateNowPlaying()
                self.startConnectionTimeout()
                self.player?.play()
            }
            .store(in: &itemSubscriptions)
    }

    /// Logs the access log, the error log and the time jumps of one item, for a diagnosis on the device.
    private func observeItemLogs(_ item: AVPlayerItem, expectedID: UUID) {
        NotificationCenter.default.publisher(for: AVPlayerItem.newAccessLogEntryNotification, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.sessionID == expectedID, let event = item.accessLog()?.events.last else { return }
                PlaybackDiagnostics.record("Access log: indicated \(Int(event.indicatedBitrate)), observed \(Int(event.observedBitrate)), switch \(Int(event.switchBitrate)), stalls \(event.numberOfStalls)")
            }
            .store(in: &itemSubscriptions)
        NotificationCenter.default.publisher(for: AVPlayerItem.newErrorLogEntryNotification, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.sessionID == expectedID, let event = item.errorLog()?.events.last else { return }
                PlaybackDiagnostics.record("Error log: \(event.errorDomain) \(event.errorStatusCode)")
            }
            .store(in: &itemSubscriptions)
        NotificationCenter.default.publisher(for: AVPlayerItem.timeJumpedNotification, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.sessionID == expectedID else { return }
                self.logPosition("Time jump")
            }
            .store(in: &itemSubscriptions)
    }

    private func observeAudioSession() {
        NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self else { return }
                let reason = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
                if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                    // ADR 0035 §Pause and Stop: an HLS stream pauses and keeps its position. Icecast stops.
                    if self.state == .playing || self.state == .connecting {
                        self.pause()
                    } else if !self.paused {
                        self.stop()
                    }
                }
                self.updateOutput()
            }
            .store(in: &sessionSubscriptions)

        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.handleInterruption(notification)
            }
            .store(in: &sessionSubscriptions)

        NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.state.canStop {
                    self.fail(appText("The audio service restarted. Tap Play to connect again."))
                }
                self.updateOutput()
            }
            .store(in: &sessionSubscriptions)
    }

    private func handleInterruption(_ notification: Notification) {
        guard let rawType = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        switch type {
        case .began:
            guard request.wantsPlayback else { return }
            // ADR 0035 §Pause and Stop item 2: a pause keeps the item. Play activates the session again.
            if paused {
                sessionActive = false
                updateChime()
                return
            }
            pauseTrackPlay()
            interruptedOutputIDs = currentOutputIDs
            keepTrackPosition()
            request.interruptionBegan()
            releasePlayer()
            state = .interrupted
            updateNowPlaying()
        case .ended:
            guard state == .interrupted else { return }
            let rawOptions = (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: rawOptions)
            updateOutput()
            let sameOutput = !currentOutputIDs.isEmpty && currentOutputIDs == interruptedOutputIDs
            let resume = request.interruptionEnded(
                shouldResume: options.contains(.shouldResume),
                sameOutput: sameOutput
            )
            if resume {
                playFromControls()
            } else {
                stop()
            }
        @unknown default:
            stop()
        }
    }

    /// ADR 0054 §The source sequence: the one path for a failure of the source that plays.
    ///
    /// The player item failed, the connection time limit ended, or the stream ended.
    /// If the trial gives a next source, this function starts it. Else it calls `fail`.
    /// The next source keeps the active audio session and the playback request.
    private func streamFailed(_ error: StreamStartError, failure: SourceFailure) {
        // musicindex ADR 0150 R-SOURCEORDER-2: a source that fails before the first audio gives the next source. After
        // the first audio the trial keeps the source until the recovery ends (item 4). Before the audio session is
        // active, the source is not the cause of the failure.
        PlaybackDiagnostics.record("Source failed: \(failure)")
        guard let trial = sourceTrial, sessionActive, request.wantsPlayback,
              let next = playerSources.failed(failure, in: trial) else {
            fail(streamStartErrorMessage(error: error, language: appLanguage))
            return
        }
        startNextSource(next)
    }

    /// ADR 0054 §The source sequence item 14: the stall budget or the drop limit ended with no playback.
    ///
    /// musicindex ADR 0150 R-SOURCEORDER-2 item 4: the trial gives the next source. After the last source, the player
    /// shows the error of `failure`.
    private func recoveryEnded(_ failure: PlaybackState) {
        PlaybackDiagnostics.record("Recovery ended")
        guard let trial = sourceTrial, sessionActive, request.wantsPlayback,
              let next = playerSources.recoveryEnded(in: trial) else {
            fail(failure)
            return
        }
        // The track played, so the next source starts at the same position (startPlayer seeks to it).
        keepTrackPosition()
        startNextSource(next)
    }

    private var currentTrackPlayID: String? {
        guard lastSource == .track, let play = plays.current, play.itemId == queueView.current?.id else { return nil }
        return play.playId
    }

    func receiveTrackMedia(_ media: TrackMedia, playID: String) {
        if playerSources.receive(media, playID: playID, currentPlayID: currentTrackPlayID) {
            updateSourceMenu()
        }
    }

    private func updateSourceMenu() {
        let selection = playerSources.selection(playID: currentTrackPlayID, language: appLanguage)
        let menu = state != .released && selection?.showsControl == true &&
            (selection?.currentLabel != nil || currentStream?.url.isFileURL == true) ? selection : nil
        if sourceMenu != menu { sourceMenu = menu }
    }

    func selectSource(_ entry: SourceEntry) {
        guard request.wantsPlayback, let current = sourceMenu?.entries.first(where: {
            $0.group == entry.group && $0.candidate == entry.candidate
        }), !current.isCurrent else { return }
        // The stored position stays the position of the main recording while a version plays.
        let position = currentTrackPosition
        keepTrackPosition()
        guard let selection = playerSources.select(
            current, playID: currentTrackPlayID, position: position, stationID: activeStationID
        ) else { return }
        if let event = selection.stationEvent {
            activeURL = selection.first.url
            Task { await StationsModel.shared.send(event) }
        }
        sourceTrial = selection.trial
        startSelection(selection.first)
    }

    /// musicindex ADR 0165 R-SELECT-7: the same source starts again at the live position with the selected quality.
    func selectQuality(_ entry: QualityEntry) {
        guard request.wantsPlayback, let trial = sourceTrial,
              let current = sourceMenu?.qualityEntries.first(where: { $0.variant == entry.variant }),
              let selection = playerSources.selectQuality(current, in: trial, stationID: activeStationID) else { return }
        if let event = selection.stationEvent {
            Task { await StationsModel.shared.send(event) }
        }
        if let source = selection.source { startSelection(source) }
    }

    private func startSelection(_ source: TrialSource) {
        if paused {
            paused = false
            resumeID = UUID()
            limits.send(LimitsEvent.play)
            // ADR 0047 §The trigger item 6: a station continues at the live position, not at the position of the pause.
            if lastSource != .track { audioClock.positionLost() }
        }
        startNextSource(source)
    }

    /// Starts the next source of the trial. It keeps the active audio session and the playback request.
    private func startNextSource(_ next: TrialSource) {
        PlaybackDiagnostics.record("Next source")
        noAudioSeconds = next.noAudioSeconds
        // ADR 0021 §Two phases: a next source starts a new start phase. An action of the old drop does not end it.
        endDrop(discardsActions: true)
        hasPlayed = false
        usesDirectTrackSource = false
        dropPreload()
        releaseItem()
        if hasPicture { pictureAspect = nil }
        playerSources.started(next)
        if lastSource == .track {
            trackDuration = nil
            position = trackResumePosition
        }
        state = .connecting
        updateNowPlaying()
        startConnectionTimeout()
        let expectedID = sessionID
        if lastSource == .track {
            audioCache.cache.use(current: next.url)
            startChangedSource(PlaybackStream.plain(next.url), expectedID: expectedID)
        } else if sourceReadings[next.url] != nil {
            startChangedSource(playbackStream(for: next), expectedID: expectedID)
        } else {
            // The menu has no variants of the previous source during the read.
            updateSourceMenu()
            Task { @MainActor [weak self] in
                let reading = await Self.readSources([next.url]).first
                guard let self, self.sessionID == expectedID, self.request.wantsPlayback else { return }
                self.sourceReadings[next.url] = reading ?? SourceReading()
                self.startChangedSource(self.playbackStream(for: next), expectedID: expectedID)
            }
        }
    }

    private func startChangedSource(_ stream: PlaybackStream, expectedID: UUID) {
        currentStream = stream
        if lastSource != .track {
            lastSource = stream.isHLS ? .hlsStation : .icecastStation
            transport = lastSource
            limits.send(LimitsEvent.sourceChange)
            liveSourceChanges.send(())
        }
        updateSourceMenu()
        if sessionActive {
            startPlayer(stream: stream, expectedID: expectedID)
        } else {
            activateSessionThen { [weak self] in
                guard let self, self.sessionID == expectedID else { return }
                self.startPlayer(stream: stream, expectedID: expectedID)
            }
        }
    }

    /// Ends the playback request and removes the item and the active station.
    private func releasePlayer(keeping preloaded: AVPlayerItem? = nil, startingTrack: Bool = false) {
        if !startingTrack {
            audioCache.cache.use(current: nil)
            audioCache.cache.loadEarly(nil)
            earlyLoad = nil
            earlyLoadRevision = nil
        }
        usesDirectTrackSource = false
        // ADR 0021 §Two phases: Stop, a new Play and an interruption end the played phase.
        // endDrop() runs before the new playbackID, so that a delayed action of the drop does nothing after it.
        endDrop()
        limits.send(LimitsEvent.stop)
        playbackID = UUID()
        paused = false
        resumeID = UUID()
        audioClock.resume(at: Self.uptime)
        hasPlayed = false
        releaseItem(keeping: preloaded)
        activeStationID = nil
        activeURL = nil
        currentStream = nil
        sourceReadings = [:]
        targetDurations = [:]
        sourceTrial = nil
        noAudioSeconds = nil
        playerSources.end()
        if sourceMenu != nil { sourceMenu = nil }
    }

    /// musicindex ADR 0150 R-SOURCEORDER-2 item 2: the failure kind of a player error. The kind goes to the trial. A
    /// media error of AVFoundation is a type that the player cannot decode. Each other error is a transport error.
    private static func sourceFailure(_ error: NSError?) -> SourceFailure {
        guard let error, error.domain == AVFoundationErrorDomain else { return .transport }
        switch AVError.Code(rawValue: error.code) {
        case .fileFormatNotRecognized, .fileFailedToParse, .decodeFailed, .decoderNotFound: return .undecodable
        default: return .transport
        }
    }

    /// Removes the item and its observers. It sets a new session identifier.
    private func releaseItem(keeping preloaded: AVPlayerItem? = nil) {
        finishTrackPlayTime()
        updatePlays(.pause)
        trackPlayPaused = true
        if let trackTimeObserver { trackTimePlayer?.removeTimeObserver(trackTimeObserver) }
        trackTimeObserver = nil
        trackTimePlayer = nil
        sessionID = UUID()
        resumeDurationTask?.cancel()
        resumeDurationTask = nil
        connectionTimeout?.cancel()
        connectionTimeout = nil
        connectionDeadline = nil
        targetDurationTask?.cancel()
        targetDurationTask = nil
        seekRecheck?.cancel()
        seekRecheck = nil
        seekWait = SeekWait()
        seekTarget = nil
        seekToken = nil
        windowTask?.cancel()
        windowTask = nil
        window = nil
        position = nil
        itemObservation?.invalidate()
        itemObservation = nil
        playbackObservation?.invalidate()
        playbackObservation = nil
        itemSubscriptions.removeAll()
        player?.pause()
        dropPreload(stopEarlyLoad: false)
        if preloaded == nil { player?.removeAllItems() }
        currentItem = nil
        trackMoodbarSource = nil
        icyReader = nil
        icyText = nil
    }

    private func fail(_ message: String) { fail(.failed(message: message)) }

    /// ADR 0054 §The station list: the failed source must not end the wait of a station that the person tapped later.
    private func fail(_ failure: PlaybackState) {
        stopSource(keepingTrackPosition: true)
        state = failure
    }

    private func deactivateSession() {
        sessionActive = false
        sessionQueue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func updateOutput() {
        currentOutputIDs = Set(audioSession.currentRoute.outputs.map(\.uid))
    }

    private func updateChime() {
        // AVAudioPlayer activates an inactive session on the calling thread, so wait for activation.
        // ADR 0021 §The chime: nil in the start phase. In the played phase, the lib view gives it (ADR 0053).
        guard sessionActive,
              ChimeSetting.shouldPlay(state: state, enabled: ChimeSetting().isEnabled,
                                      dropChime: hasPlayed ? dropChimeAllowed : nil) else {
            chime?.stop()
            chime = nil
            return
        }
        guard chime == nil,
              let url = Bundle.main.url(forResource: "chime", withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.play()
        chime = player
    }

    // MARK: - ADR 0053: the pause limit and the drop limits

    /// Connects the lib limits to the player, and sends Time when the app runs again after a suspension.
    private func observeLimits() {
        limits.onAction = { [weak self] action in self?.limitAction(action) }
        limits.onChimeAllowed = { [weak self] allowed in self?.dropChimeAllowed = allowed }
        limits.onDeadline = { [weak self] deadline in self?.scheduleLimitsTimer(at: deadline) }
        for name in [UIApplication.willEnterForegroundNotification, UIApplication.didBecomeActiveNotification] {
            NotificationCenter.default.publisher(for: name)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.limits.time() }
                .store(in: &sessionSubscriptions)
        }
    }

    /// Runs one timer at the deadline of the lib view. The ContinuousClock continues during a suspension.
    private func scheduleLimitsTimer(at deadline: Double?) {
        limitsTimer?.cancel()
        limitsTimer = nil
        guard let deadline else { return }
        let instant = limitsClock.instant(at: deadline)
        limitsTimer = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(until: instant, clock: .continuous)
            } catch {
                return
            }
            self?.limits.time()
        }
    }

    private func limitAction(_ action: LimitsAction) {
        if discardLimitActions { return }
        if deferLimitActions {
            let expectedID = playbackID
            Task { @MainActor [weak self] in
                guard let self, self.playbackID == expectedID else { return }
                self.limitAction(action)
            }
            return
        }
        switch action {
        case .releaseAtPauseLimit:
            releaseAtPauseLimit()
        case .stopAtDropLimit:
            // ADR 0053 §The offline drop limit and ADR 0054 §The source sequence item 14: the next source plays. After
            // the last source, Stop keeps the track position, and a station starts again from its offset at the next
            // Play.
            PlaybackDiagnostics.record("Drop limit")
            endDrop()
            recoveryEnded(.failedAtDropLimit)
        case .failAtStallBudget:
            // ADR 0021 §The stall budget and ADR 0054 §The source sequence item 14: the next source plays.
            endDrop()
            recoveryEnded(.failedAtStallBudget)
        case .startChime, .stopChime:
            break
        }
    }

    /// ADR 0053 §The pause limit items 2 and 3: does what Stop does to the item, the relay clients and the audio
    /// session. The source, the queue and the track position stay. `Released` shows Play, and the relay rule closes
    /// the relay clients.
    private func releaseAtPauseLimit() {
        guard paused, state == .paused else { return }
        PlaybackDiagnostics.record("Pause limit: release")
        // Energy audit item D1: a station read that waits ends with Close.
        StationsModel.shared.cancelPlay()
        keepTrackPosition()
        audioCache.cache.use(current: nil)
        dropPreload()
        releaseItem()
        if sourceMenu != nil { sourceMenu = nil }
        if hasPicture { pictureAspect = nil }
        if lastSource == .track { position = trackResumePosition }
        state = .released
        deactivateSession()
        updateNowPlaying()
    }

    // MARK: - ADR 0021: drops in the played phase

    /// Starts the subscription to the network path. It stays for the life of the player.
    private func observeNetworkPath() {
        let monitor = NetworkPathMonitor()
        pathTask = Task { @MainActor [weak self] in
            for await summary in monitor.summaries() {
                guard let self else { return }
                self.networkPathChanged(satisfied: summary.isSatisfied)
            }
        }
    }

    /// ADR 0021 §The stall budget: a satisfied path during a drop starts playback at once.
    private func networkPathChanged(satisfied: Bool) {
        pathSatisfied = satisfied
        if satisfied { audioCache.cache.retry() }
        logPosition("Path change")
        updateWaitingForNetwork()
        guard satisfied, dropTask != nil, request.wantsPlayback else { return }
        if newItemWaitsForPath {
            startNewItemIfDue()
        } else {
            player?.play()
        }
    }

    /// Starts a drop in the played phase, if no drop runs. The state is `.connecting`.
    ///
    /// newItem: true for an item failure or an end of the stream. Then this function releases
    /// the item and makes a new item for the same stream. The same budget continues.
    private func startDrop(newItem: Bool) {
        if dropTask == nil {
            PlaybackDiagnostics.record("Drop started: new item \(newItem)")
            // ADR 0034 §The preload of the next item item 4: the current item gets the full network capacity.
            dropPreload()
        }
        state = .connecting
        if dropTask == nil {
            dropSeconds = 0
            // ADR 0053: startDrop runs only in the played phase of ADR 0021.
            limits.send(LimitsEvent.dropStart)
            let expectedID = playbackID
            dropTask = Task { @MainActor [weak self] in
                while true {
                    do {
                        try await Task.sleep(nanoseconds: 1_000_000_000)
                    } catch {
                        return
                    }
                    guard let self, self.playbackID == expectedID, self.request.wantsPlayback else { return }
                    self.dropSeconds = (self.dropSeconds ?? 0) + 1
                    let satisfied = self.pathSatisfied
                    // The stall budget of ADR 0021 is in the lib model. Its end calls `limitAction`.
                    self.limits.send { .second(at: $0, pathSatisfied: satisfied) }
                    // At the end of the budget, endDrop() cancels this task.
                    guard !Task.isCancelled else { return }
                    // A stalled item gets a new item, and a new item that waited for its interval starts now.
                    self.replaceStalledItemIfDue()
                    self.startNewItemIfDue()
                }
            }
        }
        if newItem {
            // releaseItem() sets a new session identifier. Then the callbacks of the previous item do nothing.
            keepTrackPosition()
            releaseItem()
            newItemWaitsForPath = true
            startNewItemIfDue()
        }
        updateWaitingForNetwork()
        updateNowPlaying()
    }

    /// ADR 0021 §The stall budget: a stall with a satisfied path gets a new item for the same stream.
    /// The first one comes after `stalledItemSeconds` of drop. While the stall continues, each next one
    /// comes `newItemIntervalSeconds` after the one before it.
    private func replaceStalledItemIfDue() {
        guard dropTask != nil, !newItemWaitsForPath, pathSatisfied, request.wantsPlayback else { return }
        let now = dropSeconds ?? 0
        if let lastNewItemSecond {
            guard now - lastNewItemSecond >= Self.newItemIntervalSeconds else { return }
        } else {
            guard now >= Self.stalledItemSeconds else { return }
        }
        logPosition("Stalled item replaced")
        keepTrackPosition()
        // releaseItem() sets a new session identifier. Then the callbacks of the stalled item do nothing.
        releaseItem()
        newItemWaitsForPath = true
        startNewItemIfDue()
        updateNowPlaying()
    }

    /// Makes a new item for the stream that played, and starts it, when the path is satisfied
    /// and the interval since the last new item of the drop has ended.
    /// So a stream that fails at once does not get a new request each second.
    private func startNewItemIfDue() {
        guard newItemWaitsForPath, pathSatisfied, request.wantsPlayback, let stream = currentStream else { return }
        let now = dropSeconds ?? 0
        // The drop calls this again each second. The cache server is usually ready then.
        if lastSource == .track, audioCache.isStarting, now < 3 { return }
        if let lastNewItemSecond, now - lastNewItemSecond < Self.newItemIntervalSeconds {
            return
        }
        lastNewItemSecond = now
        newItemWaitsForPath = false
        startPlayer(stream: stream, expectedID: sessionID)
    }

    /// Ends the drop that runs: cancels its task, and clears `dropSeconds` and the budget.
    private func endDrop(discardsActions: Bool = false) {
        let dropRan = dropTask != nil
        dropTask?.cancel()
        dropTask = nil
        if dropRan {
            // A deadline in the past can give the drop limit here, inside a caller that continues to change the
            // state. So an action of this event runs after the caller ends.
            deferLimitActions = true
            discardLimitActions = discardsActions
            limits.send(LimitsEvent.dropEnd)
            discardLimitActions = false
            deferLimitActions = false
        }
        newItemWaitsForPath = false
        lastNewItemSecond = nil
        if dropSeconds != nil {
            dropSeconds = nil
        }
        updateWaitingForNetwork()
    }

    private func updateWaitingForNetwork() {
        let waiting = dropTask != nil && !pathSatisfied
        if waitingForNetwork != waiting {
            waitingForNetwork = waiting
        }
    }

    /// Energy audit item E4: starts or stops the task of each second by the rule of `PlayerTicks`.
    /// The task needs an item. Each new item, a pause and a Play call this function.
    private func updateWindowTask() {
        let runs = PlayerTicks.windowTaskRuns(isTrack: lastSource == .track, paused: paused)
            && currentItem != nil
        guard runs else {
            windowTask?.cancel()
            windowTask = nil
            return
        }
        guard windowTask == nil else { return }
        let expectedID = sessionID
        windowTask = Task { @MainActor [weak self] in
            while true {
                guard let self, self.sessionID == expectedID else { return }
                self.updateWindow()
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                } catch {
                    return
                }
            }
        }
    }

    /// Energy audit item E4: the app sends the values only when `NowPlayingGate` finds a change. Between two sends,
    /// the system moves the time from the elapsed time and the rate.
    private func updateNowPlaying() {
        var values = NowPlayingValues(
            title: nowPlayingTitle,
            artist: nowPlayingArtist,
            // ADR 0019: the album title only for a station or a live item, when there is one.
            album: lastSource != .track ? nowPlayingAlbum : nil,
            isLiveStream: lastSource != .track,
            rate: state == .playing ? 1.0 : 0.0,
            duration: nil,
            elapsed: nil,
            artworkVersion: nowPlayingImage == nil ? 0 : nowPlayingArtworkVersion
        )
        if lastSource == .track, let current = queueView.current {
            values.title = shownSong?.title ?? current.title
            values.artist = (shownSong == nil ? current.artist : shownSong?.artist) ?? ""
            values.elapsed = position ?? queueView.resumeSeconds
            values.duration = trackDuration
        }
        guard nowPlayingGate.shouldSend(values, at: Self.uptime) else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: values.title,
            MPMediaItemPropertyArtist: values.artist,
            MPNowPlayingInfoPropertyIsLiveStream: values.isLiveStream,
            MPNowPlayingInfoPropertyPlaybackRate: values.rate
        ]
        if let elapsed = values.elapsed { info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed }
        if let duration = values.duration { info[MPMediaItemPropertyPlaybackDuration] = duration }
        if let nowPlayingImage {
            info[MPMediaItemPropertyArtwork] = Self.makeArtwork(nowPlayingImage)
        }
        // ADR 0019: a new dictionary with no album key removes the album, because this call replaces the full
        // dictionary.
        if let album = values.album {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Makes the Now Playing artwork.
    ///
    /// MediaPlayer calls the request handler on a thread that is not the main thread.
    /// A closure that is made in a `@MainActor` context is main-actor isolated in Swift 6,
    /// and that call then stops the app with a runtime check. So this function is
    /// `nonisolated`, and the handler gives only the image that it captured.
    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private func installRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: skipBackwardSeconds())]
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: skipForwardSeconds())]

        let playTarget = center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.playFromControls() }
            return .success
        }
        remoteTargets.append((center.playCommand, playTarget))
        // ADR 0035 §The lock screen: pause keeps an HLS item. For Icecast, pause stops the stream, as before.
        let pauseTarget = center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.pause() }
            return .success
        }
        remoteTargets.append((center.pauseCommand, pauseTarget))
        let stopTarget = center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.stop() }
            return .success
        }
        remoteTargets.append((center.stopCommand, stopTarget))
        let toggleTarget = center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch transportMainControl(source: self.transport, state: self.state) {
                case .play: self.playFromControls()
                case .pause: self.pause()
                case .stop: self.stop()
                }
            }
            return .success
        }
        remoteTargets.append((center.togglePlayPauseCommand, toggleTarget))
        let backTarget = center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.goBack() }
            return .success
        }
        remoteTargets.append((center.skipBackwardCommand, backTarget))
        let forwardTarget = center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.goForward() }
            return .success
        }
        remoteTargets.append((center.skipForwardCommand, forwardTarget))
        let nextTarget = center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.nextTrack() }
            return .success
        }
        remoteTargets.append((center.nextTrackCommand, nextTarget))
        let previousTarget = center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.previousTrack() }
            return .success
        }
        remoteTargets.append((center.previousTrackCommand, previousTarget))
        let positionTarget = center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = event.positionTime
            Task { @MainActor [weak self] in self?.seekTrack(to: seconds) }
            return .success
        }
        remoteTargets.append((center.changePlaybackPositionCommand, positionTarget))
        updateRemoteCommands()
    }

    /// ADR 0035 §The lock screen: enables only the commands of the source that plays.
    private func updateRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        let commands = transportLockCommands(source: transport)
        center.playCommand.isEnabled = commands.contains(.play)
        center.pauseCommand.isEnabled = commands.contains(.pause)
        center.stopCommand.isEnabled = commands.contains(.stop)
        center.togglePlayPauseCommand.isEnabled = commands.contains(.togglePlayPause)
        center.skipBackwardCommand.isEnabled = commands.contains(.skipBackward)
        center.skipForwardCommand.isEnabled = commands.contains(.skipForward)
        center.nextTrackCommand.isEnabled = commands.contains(.nextTrack)
        center.previousTrackCommand.isEnabled = commands.contains(.previousTrack)
        center.changePlaybackPositionCommand.isEnabled = commands.contains(.changePlaybackPosition)
    }
}
#endif
