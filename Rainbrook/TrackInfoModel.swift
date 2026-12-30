#if os(iOS)
import Combine
import Foundation
import MusicIndexFFI
import Observation
import UIKit
import RainbrookCore

/// Connects the relay display, the ICY title and the artwork to the player screen and Now Playing.
///
/// ADR 0008 owns the data rules. ADR 0011 owns the rules for a session with ICY.
/// This model runs on the main actor and does no blocking work. `RelayClientRunner`,
/// `ArtworkLoader` and the URLSession types do the network, stream and image work.
/// ADR 0012 owns the rules for the live value client and the inputs of `boost`.
@MainActor
final class TrackInfoModel: ObservableObject {
    @Published private(set) var lines = StationLines(liveItem: nil, stationName: nil)
        .select(track: nil, identity: nil, valueEnded: false)
    /// ADR 0028: the shown image. It is the track image, or else the station image.
    @Published private(set) var image: UIImage?
    @Published private(set) var relayStatus: RelayStatus?
    /// The feed of the queue item or of the live item.
    private var infoFeed: FeedOfPlay!
    /// The feed of the current song of a live stream (musicindex ADR 0173 R-PLAYERLINK-4 item 1).
    private var liveSongFeed: FeedOfPlay!
    /// The index reads that the player lines and the boost records share.
    private let feedReads: IndexFeedReads

    var song: TrackSong? {
        if displaySource.isOnDemand {
            // ADR 0035 §The songs of an episode item 10: the identity stays that of the queue item.
            return trackSongSelect(queue: queueItem, title: queueItem?.title ?? lines.title, payload: nil)
        }
        return boost.actions.song
    }

    /// The input of the info menu (ADR 0058 item 49). The crate gives the groups.
    func infoMenuInput(station: StationRow?) -> InfoMenuInput {
        // The links of the "Now playing" group are those of the feed of the item, so the title is that of the item.
        let item = displaySource.isOnDemand ? queueItem : nil
        return .player(song: song, trackTitle: item?.title ?? lines.title, feedGuid: infoFeed.source?.feedGuid, feed: infoFeed.feed,
                group: (displaySource.isOnDemand ? item?.group : liveItem?.group) ?? .music,
                supportLinks: boost.actions.supportLinks, station: station)
    }

    /// The pages and the colors of the text lines. The crate gives them (musicindex ADR 0173).
    var playerLines: PlayerLines {
        guard displaySource.isOnDemand else {
            return MusicIndexFFI.playerLines(input: PlayerLinesInput(
                song: liveSongFeed.source, title: lines.title, artistText: lines.artist ?? "", isLiveStream: true,
                feed: liveSongFeed.feed, trackGuid: boost.actions.songTrack
            ))
        }
        return MusicIndexFFI.playerLines(input: .queue(
            item: queueItem, title: lines.title, artist: lines.artist, hasShownSong: shownSong != nil, feed: infoFeed.feed
        ))
    }

    /// The album of the current track, also for the queue screen. For a live stream, only the relay track gives it (ADR 0019).
    var albumText: String? {
        guard displaySource.isOnDemand, let item = queueItem else { return lines.album }
        return PlayerLayout.queueAlbum(item: item, hasShownSong: shownSong != nil, feed: infoFeed.feed)
    }

    /// Decides and pays the boosts of the session.
    let boost: BoostModel

    /// One session wait on the audio clock.
    private struct SessionWait {
        let id: UInt64
        /// The audio time when the state applies.
        var dueAt: Double
        /// The monotonic time of arrival plus the delay. A new item after a pause uses it (ADR 0035 item 10).
        let liveDueAt: Double
    }

    private let player: RadioPlayer
    private let loader: ArtworkLoader
    private let monitor: NetworkPathMonitor
    private let opener: any LineStreamOpening
    private let fetcher: any SnapshotFetching
    private let documents: any DocumentFetching
    private let polling: any PollingHTTP

    private var displaySource: TransportSource = .icecastStation
    private var liveItem: LiveTabRow?
    /// The name of the selected station.
    private var stationName: String?
    private var liveItemImage: UIImage?
    private var liveItemImageTask: Task<Void, Never>?
    /// ADR 0032 §The live value of a live item: the event of the live item. Nil while the app reads the document.
    private var liveItemEvent: LiveItemEvent?
    private var liveValueTask: Task<Void, Never>?
    /// musicindex ADR 0150 R-LIVEORDER-1: the usable live values in order, and the current value.
    private var liveValuePlans: [LiveValuePlan] = []
    private var liveValueRotation: LiveValueRotation?
    /// The failed reads of a live value document in a row. It selects the backoff before the next read.
    private var documentFailures = 0
    /// The changes at once with no live connection between them (musicindex ADR 0150 R-LIVEORDER-1 item 5).
    private var queueItem: QueueItem?
    private var queueArtworkID: String?
    /// ADR 0035 §The songs of an episode item 8: the song that plays in the queue item, or nil.
    private var shownSong: EpisodeSongDisplay?
    /// The image of the newest song image address. It stays between two songs with the same address.
    private var songImage: UIImage?
    private var songImageURL: String?
    private var songArtworkTask: Task<Void, Never>?
    private var event: RelayEvent?
    private var playbackActive = false
    private var socketTrack: RelayTrackDisplay?
    /// The binding owns the relay display rules of this playback.
    private var session = DisplaySession(event: nil)
    private var lastIcyText: String?
    private var icyLogLine = IcyLogLine()
    /// The display client of the relay, or the Socket.IO client that gives the display and the value (ADR 0032).
    private var client: RelayClientRunner?
    /// ADR 0032 rule 3: the source of a query form address. Nil before the probe ends, and for the relay form.
    private var source: LiveSource?
    private var probeTask: Task<Void, Never>?
    /// ADR 0032 rule 12: the newest ICY text that arrived before the probe ended.
    /// It goes to the boost trigger only when the probe selects the relay.
    private var icyTextBeforeSource: String?
    /// ADR 0032 rule 10: the last Socket.IO state. A repeated payload with the same state gives no apply.
    private var lastSocketTrack: RelayTrackDisplay?
    /// ADR 0038 rule 7: the last song key and the reconnect gaps of the Socket.IO client.
    private var socketKeys = SocketIoSongKeys()
    /// The value is yes when the display client stopped on a 404 or a 409. The client stays until playback stops or the event changes.
    private var relayStopped = false
    private var updatesTask: Task<Void, Never>?
    /// ADR 0047 and ADR 0018: the live value client. It runs while the display client runs.
    /// Auto-boost and the manual boost use its payloads, so the Auto-boost setting does not control it.
    private var valueClient: RelayClientRunner?
    private var valueUpdatesTask: Task<Void, Never>?
    private var pathTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    /// The image of the artwork of `lines`, or nil.
    private var trackImage: UIImage?
    /// True when the retries of the artwork of `lines` ended with no image (ADR 0022 §The artwork retry).
    private var artworkRetriesEnded = false
    /// ADR 0028: the station title and image from the newest dead block payload of this event.
    private var station: StationIdentity?
    private var stationImage: UIImage?
    private var stationImageTask: Task<Void, Never>?
    /// ADR 0022 §The playback log: the last recorded relay track and value client status.
    private var recordedRelayTrack: RelayTrackDisplay?
    private var recordedValueEnded = false
    private var valueStatus: RelayStatus?
    private var waits: [SessionWait] = []
    /// The one task that waits for the earliest audio time: a display state, a value end or a relay payload
    /// (ADR 0047 §Manual boost).
    private var timerTask: Task<Void, Never>?
    /// The jump count of the last audio clock. A change drops the boost candidate (ADR 0047 §The trigger item 6).
    private var audioJumpCount = 0
    /// The lost count of the last audio clock. A change moves each waiting time to its live time.
    private var audioLostCount = 0
    private var subscriptions = Set<AnyCancellable>()

    init(
        player: RadioPlayer,
        loader: ArtworkLoader = .shared,
        monitor: NetworkPathMonitor = NetworkPathMonitor(),
        opener: any LineStreamOpening = URLSessionLineStreamOpener(),
        fetcher: any SnapshotFetching = URLSessionSnapshotFetcher(),
        polling: any PollingHTTP = URLSessionSnapshotFetcher(),
        documents: any DocumentFetching = URLSessionSnapshotFetcher(),
        musicIndex: MusicIndexClient
    ) {
        let feedReads = IndexFeedReads { source in
            // `playFeed` throws for a status that is not 200.
            try? await musicIndex.playFeed(guid: source.feedGuid, group: source.group,
                                           now: ProcessInfo.processInfo.systemUptime)
        }
        self.feedReads = feedReads
        self.boost = BoostModel(feedReads: feedReads)
        self.player = player
        self.loader = loader
        self.monitor = monitor
        self.opener = opener
        self.fetcher = fetcher
        self.polling = polling
        self.documents = documents
        let readFeed: FeedOfPlay.Read = { source in await feedReads.feed(source) }
        self.infoFeed = FeedOfPlay(read: readFeed) { [weak self] in self?.objectWillChange.send() }
        self.liveSongFeed = FeedOfPlay(read: readFeed) { [weak self] in self?.objectWillChange.send() }
        // ADR 0054 §The station: the live value address of the selected station gives the event.
        self.event = StationsModel.shared.selected?.trackInfo.flatMap { try? parseRelayEvent(uri: $0) }
        self.session = DisplaySession(event: event)
        boost.onTrackMedia = { [weak player] media, playID in
            player?.receiveTrackMedia(media, playID: playID)
        }
        boost.onEpisodeRanges = { [weak player] playID, itemID, songs in
            player?.setEpisodeSongs(playID: playID, itemID: itemID, songs: songs)
        }
        // A read of the songs ended, so the song at the position can be known now.
        boost.episodeReads
            .sink { [weak player] in player?.updateShownSong() }
            .store(in: &subscriptions)
        // The clock sends only changes, so the counts start from the current clock.
        self.audioJumpCount = player.audioClock.jumpCount
        self.audioLostCount = player.audioClock.lostCount

        // The settings sheet shows the boost result. Send a change of this model when the result changes.
        boost.$status
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &subscriptions)
        // The player screen reads the button states (ADR 0031). The settings sheet reads the history.
        boost.$actions
            .sink { [weak self] actions in
                self?.objectWillChange.send()
                self?.liveSongFeed.show(actions.songFeed, title: actions.songTitle ?? "")
            }
            .store(in: &subscriptions)
        boost.$history
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        boost.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)
        player.progress.$plays
            .sink { [weak self] plays in
                guard let self else { return }
                // ADR 0047 §Manual boost: a new play, or the end of a play, changes the manual target.
                if self.displaySource.isOnDemand, let item = self.queueItem {
                    self.boost.selectedPlay(Self.playID(plays, item: item), title: item.title, artist: item.artist)
                }
                self.boost.currentSongChanged(plays.currentSong)
                guard let play = plays.current,
                      let item = self.player.queueView.current, item.id == play.itemId else { return }
                self.boost.startOnDemandPlay(play, item: item)
            }
            .store(in: &subscriptions)
        player.boostMoments
            .sink { [weak self] event in self?.boost.onDemandResult(event.0, playID: event.1, item: event.2) }
            .store(in: &subscriptions)
        player.episodePositions
            .sink { [weak self] position in self?.boost.episodePosition(playID: position.0, position: position.1) }
            .store(in: &subscriptions)
        player.$liveItem
            .sink { [weak self] row in
                guard let self, self.liveItem != row else { return }
                self.liveItem = row
                self.loadLiveItemImage()
                self.resolveLiveValue()
                self.applyEvent(self.sourceEvent)
                self.updateLines()
            }
            .store(in: &subscriptions)
        player.$stationPlay
            .sink { [weak self] station in
                guard let self else { return }
                // Published sends before storage changes. Resolve after the new value is stored.
                Task { @MainActor [weak self] in
                    guard let self, self.player.stationPlay == station else { return }
                    self.resolveLiveValue()
                    self.applyEvent(self.sourceEvent)
                }
            }
            .store(in: &subscriptions)
        queueItem = player.queueView.current
        player.$transport
            .sink { [weak self] transport in
                guard let self else { return }
                self.displaySource = transport
                self.playbackChanged(self.player.state)
                self.updateLines()
            }
            .store(in: &subscriptions)
        player.$shownSong
            .sink { [weak self] song in
                // Published sends before the property changes, so keep the value.
                guard let self, self.shownSong != song else { return }
                self.shownSong = song
                if self.displaySource.isOnDemand, let item = self.queueItem { self.showQueueItem(item) }
            }
            .store(in: &subscriptions)
        player.$queueView
            .sink { [weak self] queue in
                guard let self else { return }
                let changed = self.queueItem != queue.current
                self.queueItem = queue.current
                if changed, self.displaySource.isOnDemand { self.updateLines() }
            }
            .store(in: &subscriptions)
        // RadioPlayer is on the main actor, so these values arrive on the main thread.
        // A @Published publisher sends the new value before the property changes, so use the value.
        player.$state
            .sink { [weak self] state in
                self?.playbackChanged(state)
            }
            .store(in: &subscriptions)
        player.$icyText
            .sink { [weak self] text in
                self?.icyTextChanged(text)
            }
            .store(in: &subscriptions)
        // ADR 0035 and ADR 0047: a pause stops the waiting times, and a seek moves them.
        boost.audioTime = { [weak player] in player?.audioTime ?? ProcessInfo.processInfo.systemUptime }
        // musicindex ADR 0146 R-BOOSTSONG-2 and the station override: the source that plays, not the selected station.
        boost.playingSources = { [weak player] in
            guard let player else { return (nil, false) }
            let stationPlays = BoostShowState.stationPlays(
                transportIsTrack: player.transport.isOnDemand, liveItemPlays: player.liveItem != nil, state: player.state
            )
            return (player.liveItem?.feedTitle, stationPlays)
        }
        player.audioClockChanges
            .sink { [weak self] clock in
                self?.audioClockChanged(clock)
            }
            .store(in: &subscriptions)
        player.liveSourceChanges
            .sink { [weak self] in self?.alternateStreamStarted() }
            .store(in: &subscriptions)
        observeStationName()
    }

    deinit {
        updatesTask?.cancel()
        valueUpdatesTask?.cancel()
        probeTask?.cancel()
        pathTask?.cancel()
        artworkTask?.cancel()
        songArtworkTask?.cancel()
        liveItemImageTask?.cancel()
        liveValueTask?.cancel()
        stationImageTask?.cancel()
        timerTask?.cancel()
        if let client {
            Task { await client.stop() }
        }
        if let valueClient {
            Task { await valueClient.stop() }
        }
    }

    private var sourceEvent: RelayEvent? {
        if liveItem != nil {
            return liveItemEvent?.event
        }
        if player.stationPlay?.liveValues.isEmpty == false { return liveItemEvent?.event }
        return StationsModel.shared.selected?.trackInfo.flatMap { try? parseRelayEvent(uri: $0) }
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 and ADR 0032 items 13 to 15: the crate gives the usable live values of the live
    /// item or the station in order. The app starts with the first value.
    private func resolveLiveValue() {
        let values = liveItem?.liveValues ?? player.stationPlay?.liveValues
        liveValuePlans = values.map { planLiveValues(values: $0) } ?? []
        liveValueRotation = values == nil ? nil : LiveValueRotation(valueCount: UInt32(clamping: liveValuePlans.count))
        documentFailures = 0
        readCurrentLiveValue(after: .zero)
    }

    /// Gives the event of the current live value. A `musicindex` value needs a read of its document before the app
    /// has an event.
    private func readCurrentLiveValue(after delay: Duration) {
        liveValueTask?.cancel()
        liveValueTask = nil
        liveItemEvent = nil
        guard let index = liveValueRotation?.current().map(Int.init), liveValuePlans.indices.contains(index) else { return }
        switch liveValuePlans[index] {
        case .event(let value):
            liveItemEvent = value
        case .document(let text):
            let url = URL(string: text)
            let row = liveItem
            let station = player.stationPlay
            let documents = self.documents
            liveValueTask = Task { [weak self] in
                if delay > .zero {
                    try? await Task.sleep(for: delay)
                }
                guard !Task.isCancelled else { return }
                // A URL that Foundation cannot read is a failed read. The read is in this task, so the backoff applies.
                var read = LiveDocumentResult.failed
                if let url { read = await LiveItemEvent.read(document: url, fetcher: documents) }
                guard !Task.isCancelled, let self, self.liveItem == row, self.player.stationPlay == station else { return }
                self.liveValueTask = nil
                PlaybackDiagnostics.record("Live value document: \(Self.diagnosticText(read))")
                switch read {
                case .event(let value):
                    self.liveItemEvent = value
                case .noEvent:
                    self.applyEvent(self.sourceEvent)
                    self.liveValueEnded()
                    return
                case .failed:
                    self.liveValueFailed()
                    return
                }
                self.applyEvent(self.sourceEvent)
            }
        }
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 3 and relay task 006: a failed read of a document is a failed
    /// connection. The next read waits for the backoff of ADR 0032 item 6.
    private func liveValueFailed() {
        guard let rotation = liveValueRotation else { return }
        documentFailures += 1
        let change = rotation.step(input: .connectionFailed)
        if change.changed { recordLiveValueChange(change) }
        readCurrentLiveValue(after: LiveValueConnection.backoff(afterFailures: documentFailures))
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 items 3 to 5: gives one connection result of the client of the current value
    /// to the rotation. After three failed connections in a row, the app changes to the next value and starts its
    /// client. A stop on a relay error ends the value.
    private func liveValueConnection(_ input: LiveValueInput) {
        guard let rotation = liveValueRotation, liveItemEvent?.event == event else { return }
        if input == .connected { documentFailures = 0 }
        let change = rotation.step(input: input)
        if input == .ended {
            valueEnded(change)
            return
        }
        guard change.changed else { return }
        recordLiveValueChange(change)
        readCurrentLiveValue(after: .seconds(Int(change.waitSeconds)))
        applyEvent(sourceEvent)
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 5: a document with no event ends the value.
    private func liveValueEnded() {
        guard let rotation = liveValueRotation else { return }
        valueEnded(rotation.step(input: .ended))
    }

    /// The crate changes to the next value at once and gives the wait before its read. With one value, the app reads
    /// that value again after the wait.
    private func valueEnded(_ change: LiveValueChange) {
        if change.changed { recordLiveValueChange(change) }
        guard change.current != nil else { return }
        readCurrentLiveValue(after: .seconds(Int(change.waitSeconds)))
        applyEvent(sourceEvent)
    }

    private func recordLiveValueChange(_ change: LiveValueChange) {
        let number = change.current.map { "\($0 + 1)" } ?? "none"
        PlaybackDiagnostics.record("Live value: changed to value \(number) of \(liveValuePlans.count)")
    }

    private static func diagnosticText(_ read: LiveDocumentResult) -> String {
        switch read {
        case .event(let value): value.source == .socketIo ? "Socket.IO" : "relay"
        case .noEvent: "no live data"
        case .failed: "not read"
        }
    }

    private func loadLiveItemImage() {
        liveItemImageTask?.cancel()
        liveItemImage = nil
        showImage()
        guard let row = liveItem, let cover = Cover(row.imageUrl, source: .index) else { return }
        liveItemImageTask = loadPlaybackCover(cover) { model, image in
            guard model.liveItem?.id == row.id else { return }
            model.liveItemImage = image
            model.showImage()
        }
    }

    /// Reads the live value address again, when the settings sheet closes.
    /// `applyEvent` restarts the relay clients only for a different event.
    /// If the event did not change, `updateValueClient` starts the live value client if it is missing.
    func reloadSettings() {
        guard !displaySource.isOnDemand else { return }
        let newEvent = sourceEvent
        if newEvent == event {
            updateValueClient()
        }
        applyEvent(newEvent)
    }

    /// Task stations-task-003: applies the event of the selected station. `RelayEventChange` holds the rule.
    private func applyEvent(_ newEvent: RelayEvent?) {
        let change = relayEventChange(
            current: event, new: newEvent, playbackActive: playbackActive,
            clientExists: client != nil || probeTask != nil
        )
        if change.clearsRelay {
            event = newEvent
            stopRelay()
            relayStatus = nil
            socketTrack = nil
            waits.removeAll()
            updateSession(.eventChanged(event: newEvent))
            // ADR 0028: the station identity belongs to the event.
            stationChanged(nil)
            // ADR 0047 §The trigger: a change of the live value address ends the session.
            boost.sessionEnded()
            // musicindex ADR 0146 R-BOOSTSONG-2 item 4: a different stream removes the kept show payload.
            boost.streamStarted()
        }
        if change.startsClient {
            startRelay()
        }
    }

    // MARK: - Playback and relay client

    private func playbackChanged(_ state: PlaybackState) {
        if displaySource.isOnDemand {
            playbackActive = false
            stopRelay()
            session = DisplaySession(event: event)
            lastIcyText = nil
            waits.removeAll()
            socketTrack = nil
            icyLogLine = IcyLogLine()
            boost.sessionEnded()
            updateLines()
            return
        }
        // ADR 0035 §Pause and Stop: a pause keeps the item, so it also keeps the relay session and the boost session.
        // ADR 0053 §The pause limit item 2: `Released` closes them as Stop does.
        playbackActive = RelaySessionRule.keepsRelaySession(state)
        if playbackActive {
            // Task stations-task-003: use the event of the station that starts, not the event of the station before.
            applyEvent(sourceEvent)
        } else {
            stopRelay()
            // ADR 0011 §The session: Stop starts a new session with no ICY.
            session = DisplaySession(event: event)
            lastIcyText = nil
            waits.removeAll()
            socketTrack = nil
            icyLogLine = IcyLogLine()
            armTimer()
            updateLines()
            // ADR 0012 §The trigger: Stop and a playback error end the session.
            boost.sessionEnded()
        }
    }

    /// ADR 0054 §The source sequence item 18: a change of source starts a new ICY session and a new trigger session.
    /// The list of display states, the relay client, the pairing and the paid blocks stay.
    private func alternateStreamStarted() {
        lastIcyText = nil
        socketTrack = nil
        updateSession(.alternateStream)
        // ADR 0032 rule 10: the next repeated payload shows the Socket.IO state again.
        newSocketSession()
        boost.streamChanged()
    }

    /// Starts one client for the configured event. It does nothing when a client exists.
    ///
    /// A client that stopped on a relay error stays until playback stops or the event changes.
    /// So a change between `connecting` and `playing` does not send the same request again.
    private func startRelay() {
        guard client == nil, probeTask == nil, let event else { return }
        // ADR 0032 item 15: the document of a live item selects the source, so no probe occurs.
        if source == nil, liveItem != nil || player.stationPlay?.liveValues.isEmpty == false,
           let value = liveItemEvent, value.event == event {
            source = value.source
        }
        // ADR 0032 rule 3: a query form address needs the probe before the first client.
        if event.form == .eventQuery, source == nil {
            probeSource(event)
            return
        }
        let client: RelayClientRunner
        if isSocketSource {
            // ADR 0032 rule 7: the Socket.IO client replaces the two relay clients.
            guard let socket = try? RelaySocketIoEventClient(config: RelaySocketIoConfig(
                pollingUrl: event.socketIoPollingUrl, namespace: "/event", eventName: "remoteValue"
            )) else { return }
            client = RelayClientRunner(client: socket, http: polling)
        } else {
            client = RelayClientRunner(
                snapshotURL: event.displayUrl,
                streamURL: event.displayEventsUrl,
                eventName: "display",
                // ADR 0018 §The replay on connect and ADR 0030 §The list: the replay count is the capacity of the ICY sync.
                // GET /display has no seq on 2026-10-06, so this replay does not occur at this time.
                replayCount: Int(icySyncCapacity()),
                opener: opener,
                fetcher: fetcher
            )
        }
        self.client = client
        relayStopped = false

        updatesTask = Task { [weak self] in
            let updates = await client.start()
            for await update in updates {
                guard let self, self.client === client else { return }
                if self.isSocketSource {
                    self.handleSocket(update)
                } else {
                    self.handle(update)
                }
            }
        }

        let monitor = self.monitor
        pathTask = Task { [weak self] in
            var previous: NetworkPathSummary?
            for await summary in monitor.summaries() {
                if NetworkPathSummary.shouldReconnect(from: previous, to: summary) {
                    await client.networkChanged()
                    if let valueClient = self?.valueClient {
                        await valueClient.networkChanged()
                    }
                }
                // ADR 0022 §The artwork retry: a path that becomes satisfied loads a missing artwork immediately.
                if summary.isSatisfied, let previous, !previous.isSatisfied {
                    self?.pathBecameSatisfied()
                }
                previous = summary
            }
        }

        updateValueClient()
    }

    /// ADR 0032 rule 3: reads the relay display route one time, and selects the source from the answer.
    /// Then it starts the client of that source if playback continues.
    private func probeSource(_ event: RelayEvent) {
        let fetcher = self.fetcher
        probeTask = Task { [weak self] in
            let selection: LiveSource
            do {
                guard let url = URL(string: event.displayUrl) else { throw URLError(.badURL) }
                let response = try await fetcher.fetch(url)
                selection = decideLiveSource(status: UInt16(exactly: response.status), body: response.body)
            } catch {
                selection = decideLiveSource(status: nil, body: nil)
            }
            guard !Task.isCancelled, let self, self.event == event else { return }
            self.probeTask = nil
            self.source = selection
            PlaybackDiagnostics.record("Live value source: \(selection == .socketIo ? "Socket.IO" : "relay")")
            // ADR 0038 rule 5: a Socket.IO source gives song keys to the boost trigger, not ICY texts.
            if selection == .relay, let text = self.icyTextBeforeSource {
                self.boost.icyText(text, track: self.sessionView.relayTrack)
            }
            self.icyTextBeforeSource = nil
            guard self.playbackActive else { return }
            self.startRelay()
        }
    }

    /// ADR 0032: true when the Socket.IO client gives the display and the value.
    private var isSocketSource: Bool {
        // musicindex ADR 0150 R-LIVEORDER-2 item 2: a Socket.IO server has no display route.
        source == .socketIo || event?.form == .server
    }

    private func stopRelay() {
        // ADR 0032 rule 4: the selection holds until playback stops or the event changes.
        probeTask?.cancel()
        probeTask = nil
        source = nil
        icyTextBeforeSource = nil
        lastSocketTrack = nil
        socketKeys.reset()
        updatesTask?.cancel()
        updatesTask = nil
        pathTask?.cancel()
        pathTask = nil
        waits.removeAll()
        armTimer()
        if let client {
            Task { await client.stop() }
        }
        client = nil
        relayStopped = false
        stopValueClient()
        // Keep a relay error for Settings. Other statuses are not true after a stop.
        if case .stopped = relayStatus {} else {
            relayStatus = nil
        }
    }

    private func handle(_ update: RelayUpdate) {
        guard !displaySource.isOnDemand else { return }
        var endsSession = false
        switch update {
        case .snapshot(let data):
            do {
                let track = try decodeTrackDisplay(body: data)
                prefetchArtwork(track)
                // A valid snapshot before ICY cancels the session waits.
                if !sessionView.hasIcy { waits.removeAll() }
            } catch {
                // The binding ignores an invalid display body.
            }
        case .event(let streamed), .replay(let streamed):
            if let track = try? decodeTrackDisplay(body: Data(streamed.data.utf8)) {
                prefetchArtwork(track)
            }
        case .status(let status):
            if status != relayStatus {
                PlaybackDiagnostics.record("Display client: \(Self.statusText(status))")
            }
            relayStatus = status
            switch status {
            case .stopped(value: .notFound), .stopped(value: .notReserved):
                pathTask?.cancel()
                pathTask = nil
                relayStopped = true
                stopValueClient()
                waits.removeAll()
                // ADR 0012: no relay tracks are available, so the boost session ends.
                endsSession = true
            case .waiting where !sessionView.hasIcy:
                waits.removeAll()
            default:
                break
            }
        }
        updateSession(.relay(update: update, bufferedAheadSeconds: player.bufferedAheadSeconds()))
        if endsSession { boost.sessionEnded() }
        // musicindex ADR 0150 R-LIVEORDER-1: the value can change only after the update applies to its own session.
        if let input = Self.liveValueInput(update) { liveValueConnection(input) }
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 4: a connection is live at the first event or at the live status.
    private static func liveValueInput(_ update: RelayUpdate) -> LiveValueInput? {
        switch update {
        case .event: .connected
        case .status(let status): LiveValueConnection.input(for: status)
        case .snapshot, .replay: nil
        }
    }

    // MARK: - Live value client

    /// Starts or stops the live value client. It runs while the display client runs.
    private func updateValueClient() {
        // ADR 0032 rule 7: a Socket.IO source has no second value client.
        let shouldRun = client != nil && !relayStopped && !isSocketSource
        if shouldRun {
            startValueClient()
        } else {
            stopValueClient()
        }
    }

    /// Starts one live value client for the configured event. It does nothing when a client exists.
    private func startValueClient() {
        guard valueClient == nil, let event else { return }
        let valueClient = RelayClientRunner(
            // ADR 0018 §The value snapshot: GET /metadata is on the instant timeline, as GET /display is.
            snapshotURL: event.metadataUrl,
            streamURL: event.valueEventsUrl,
            eventName: "remoteValue",
            // ADR 0018 §The replay on connect: the replay count is boostPairingCapacity() (musicindex-lib).
            replayCount: Int(boostPairingCapacity()),
            continueCodes: ["metadata_not_found"],
            opener: opener,
            fetcher: fetcher
        )
        self.valueClient = valueClient

        valueUpdatesTask = Task { [weak self] in
            let updates = await valueClient.start()
            for await update in updates {
                guard let self, self.valueClient === valueClient else { return }
                self.handleValue(update, holdForAudio: true)
            }
        }
    }

    private func stopValueClient() {
        valueUpdatesTask?.cancel()
        valueUpdatesTask = nil
        if let valueClient {
            Task { await valueClient.stop() }
        }
        valueClient = nil
        valueStatus = nil
    }

    /// Gives each live value payload to the boost model. An empty or invalid payload is ignored.
    /// ADR 0018: a replayed payload goes into the pairing, as each other payload does.
    /// `holdForAudio` is true for the relay value client. Its payloads, also a snapshot and a replay, arrive before
    /// their audio (ADR 0047 §Manual boost). A Socket.IO payload already waits with its state.
    private func handleValue(_ update: RelayUpdate, holdForAudio: Bool = false) {
        guard !displaySource.isOnDemand else { return }
        let decoded: RelayValuePayload?
        switch update {
        case .snapshot(let snapshot):
            decoded = try? decodeMetadataSnapshot(body: snapshot)
        case .event(let streamed), .replay(let streamed):
            decoded = try? decodeLiveValue(body: Data(streamed.data.utf8))
        case .status(let status):
            if status != valueStatus {
                PlaybackDiagnostics.record("Value client: \(Self.statusText(status))")
            }
            valueStatus = status
            return
        }
        guard let payload = decoded else { return }
        if let identity = stationIdentity(payload: payload) {
            stationChanged(identity)
        }
        // ADR 0047 §Manual boost: a relay payload arrives before its audio. It waits for the display delay.
        // A Socket.IO payload already waited with its state, so its audio plays now.
        guard holdForAudio else {
            boost.payload(payload)
            return
        }
        let delay = Duration.milliseconds(displayDelayMilliseconds(bufferedAhead: player.bufferedAheadSeconds()))
        let seconds = Double(delay.components.seconds) + Double(delay.components.attoseconds) / 1e18
        if payload.isDeadBlock {
            PlaybackDiagnostics.record("Dead block held: \(String(format: "%.1f", seconds)) s")
        }
        boost.payload(payload, audioAt: player.audioTime + seconds, liveAt: Self.uptime + seconds)
        armTimer()
    }

    // MARK: - Socket.IO source

    /// ADR 0032: one Socket.IO update gives the value payload to the boost model and a display state to the screen.
    private func handleSocket(_ update: RelayUpdate) {
        guard !displaySource.isOnDemand else { return }
        // musicindex ADR 0150 R-LIVEORDER-1: the value can change only after the update applies.
        defer {
            if let input = Self.liveValueInput(update) { liveValueConnection(input) }
        }
        switch update {
        case .event(let streamed):
            // ADR 0032 rule 8: a payload with no state keeps the shown state.
            // ADR 0032 rule 7: its value goes to the value path of ADR 0047 without a change.
            guard let track = remoteValueTrack(payload: Data(streamed.data.utf8)) else {
                handleValue(update)
                return
            }
            // ADR 0038 rule 3: curiohoster sends the same payload again each few seconds. A repeat gives no apply.
            if let last = lastSocketTrack, Self.isSameState(last, track) {
                // ADR 0038 rule 7: the same state after a reconnect keeps the candidate and ends the gap.
                socketKeys.repeatedState()
                handleValue(update)
                return
            }
            lastSocketTrack = track
            // ADR 0038 rules 4 to 7: the key goes to the trigger before the state. Thus a key change completes the
            // candidate with its own track, and the new state does not replace that track.
            let type = relayBlockType(payload: Data(streamed.data.utf8)) ?? .other
            let key = relaySongKey(track: track, blockType: type, selection: BoostSettings().liveBlocks)
            switch socketKeys.key(key: key) {
            case .none:
                break
            case .give(let key):
                boost.icyText(key, track: track)
            case .restart(let key):
                // ADR 0038 rule 7: a different key after a reconnect drops the candidate and starts none.
                boost.streamChanged()
                boost.icyText(key, track: track)
            }
            // ADR 0038 rules 1 and 2: curiohoster sends the payload after its own delay. The state and its payload
            // apply when they arrive.
            handleValue(update)
            socketTrack = track
            updateLines()
        case .status(let status):
            socketKeys.status(status: status)
            if status != relayStatus {
                PlaybackDiagnostics.record("Socket.IO client: \(Self.statusText(status))")
            }
            relayStatus = status
        case .snapshot, .replay:
            // The Socket.IO client gives no snapshot and no replay.
            break
        }
    }

    /// The trigger session ended with the same Socket.IO connection. The next payload, also a repeat, applies again
    /// and gives the first key of the new trigger session.
    private func newSocketSession() {
        lastSocketTrack = nil
        socketKeys.newSession()
    }

    /// ADR 0032 rule 10: two states with a value identity are the same when the identities agree.
    /// Two states with no value identity are the same when all fields agree.
    private static func isSameState(_ lhs: RelayTrackDisplay, _ rhs: RelayTrackDisplay) -> Bool {
        if let left = lhs.value, let right = rhs.value {
            return left == right
        }
        return lhs == rhs
    }

    /// ADR 0028: keeps the station identity of the newest dead block payload.
    /// It loads the station image when the image changes, or when no image is loaded and no load runs.
    private func stationChanged(_ identity: StationIdentity?) {
        let imageChanged = identity?.image != station?.image
        let reload = imageChanged || (identity?.image != nil && stationImage == nil && stationImageTask == nil)
        guard identity != station || reload else { return }
        if identity != station {
            // ADR 0028 rule 12.
            let title = identity.map { $0.title ?? "default title" } ?? "none"
            let image = identity?.image == nil ? "no image" : "image"
            PlaybackDiagnostics.record("Station: \(title), \(image)")
        }
        station = identity
        if reload {
            loadStationImage()
        }
        updateLines()
    }

    /// Loads the station image. A result for an older station image is ignored.
    private func loadStationImage() {
        stationImageTask?.cancel()
        stationImageTask = nil
        stationImage = nil
        showImage()
        guard let artwork = station.flatMap({ stationIdentityArtwork(station: $0) }), let event else { return }
        // A URL text that gives no Foundation URL cannot load. No load starts, so the next dead block payload
        // does not start a load again for it.
        if case .url(let text) = artwork, URL(string: text) == nil { return }
        let loader = self.loader
        stationImageTask = Task { [weak self] in
            let loaded = await loader.playbackImage(for: artwork, source: .relay, event: event)
            guard !Task.isCancelled, let self, self.station.flatMap({ stationIdentityArtwork(station: $0) }) == artwork else {
                return
            }
            self.stationImageTask = nil
            self.stationImage = loaded
            PlaybackDiagnostics.record(loaded == nil ? "Station image load: failed" : "Station image load: ok")
            self.showImage()
        }
    }

    /// ADR 0028: shows the track image, or else the station image.
    private func showImage() {
        // ADR 0057 §A live item: the image of the live item replaces the image of the selected station.
        let fallback = liveItem != nil ? liveItemImage : stationImage
        // A song with no image, or with no loaded image, shows the cover of the item.
        let song = shownSong?.imageUrl == songImageURL ? songImage : nil
        let shown = displaySource.isOnDemand ? (song ?? trackImage) : (trackImage ?? fallback)
        guard shown !== image else { return }
        image = shown
        updateNowPlaying()
    }

    // MARK: - Session waits

    /// Passes an input to the binding and puts its waits on the audio clock.
    private func updateSession(_ event: DisplayEvent) {
        applySessionResult(session.update(event: event))
    }

    private func applySessionResult(_ result: DisplayResult) {
        for wait in result.waits {
            let seconds = Double(wait.milliseconds) / 1000
            waits.append(SessionWait(
                id: wait.id,
                dueAt: player.audioTime + seconds,
                liveDueAt: Self.uptime + seconds
            ))
        }
        armTimer()
        updateLines()
    }

    // MARK: - The audio clock

    /// ADR 0035 §Pause and Stop and §The HLS window: a pause or a seek changes the audio clock.
    private func audioClockChanged(_ clock: AudioClock) {
        if clock.lostCount != audioLostCount {
            audioLostCount = clock.lostCount
            // ADR 0035 §The HLS window item 10: the new item plays at the start offset, so the clock has no offset.
            // Each waiting time changes to its live time.
            for index in waits.indices {
                waits[index].dueAt = waits[index].liveDueAt
            }
            audioJumpCount = clock.jumpCount
            boost.positionLost()
            newSocketSession()
        } else if clock.jumpCount != audioJumpCount {
            audioJumpCount = clock.jumpCount
            boost.positionJumped()
            newSocketSession()
        }
        armTimer()
    }

    /// The monotonic time in seconds. The audio clock has this time when it has no offset.
    private static var uptime: Double { ProcessInfo.processInfo.systemUptime }

    /// Starts one task that wakes at the earliest audio time. During a pause, the audio time stops,
    /// so no task runs. Each change of the audio clock or of the waiting items starts the task again.
    private func armTimer() {
        timerTask?.cancel()
        timerTask = nil
        guard !player.audioClock.isPaused else { return }
        let deadlines = waits.map(\.dueAt) + [boost.nextAudioTime].compactMap { $0 }
        guard let earliest = deadlines.min() else { return }
        let wait = max(0, earliest - player.audioTime)
        timerTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(wait))
            } catch {
                return
            }
            // A task can end its sleep, and then get the cancel before it runs on the main actor.
            guard !Task.isCancelled, let self else { return }
            self.timerTask = nil
            self.fireDueItems()
        }
    }

    /// Applies each item with an audio time that passed, then waits for the next item.
    private func fireDueItems() {
        let now = player.audioTime
        let due = waits.filter { $0.dueAt <= now }.reversed()
        waits.removeAll { $0.dueAt <= now }
        for wait in due {
            updateSession(.fire(id: wait.id))
        }
        boost.hearPayloads(at: now)
        armTimer()
    }

    // MARK: - Lines, artwork and Now Playing

    /// Gives an ICY text to the session. Stop makes a new session.
    private func icyTextChanged(_ icyText: IcyText?) {
        guard !displaySource.isOnDemand, let icyText else { return }
        let text = icyText.text
        if let line = icyLogLine.line(for: icyText) {
            PlaybackDiagnostics.record(line)
        }
        if !sessionView.hasIcy {
            waits.removeAll()
        }
        lastIcyText = text
        let result = session.update(event: .icyText(value: icyText))
        // ADR 0032 rule 9 and ADR 0038 rule 5: the Socket.IO trigger gets song keys.
        if !isSocketSource {
            // ADR 0032 rule 12: the boost trigger waits for the source selection.
            if event?.form == .eventQuery, source == nil {
                icyTextBeforeSource = text
            } else {
                // ADR 0047 §The switch back: give the selected relay track to the trigger.
                boost.icyText(text, track: sessionView.relayTrack)
            }
        }
        applySessionResult(result)
    }

    /// The index node changed, so the pages of the player lines come from the new node.
    func readFeedsAgain() {
        feedReads.nodeChanged()
        infoFeed.readAgain()
        liveSongFeed.readAgain()
    }

    private func updateInfoFeed() {
        if displaySource.isOnDemand {
            infoFeed.show(queueItem.map { PlayerSongFeed(feedGuid: $0.feedGuid, group: $0.group) },
                          title: queueItem?.title ?? "")
        } else {
            infoFeed.show(liveItem.map { PlayerSongFeed(feedGuid: $0.feedGuid, group: $0.group) }, title: "")
        }
    }

    /// The id of the current play when it is a play of `item`, or nil.
    private static func playID(_ plays: OnDemandView, item: QueueItem) -> UUID? {
        guard let play = plays.current, play.itemId == item.id else { return nil }
        return UUID(uuidString: play.playId)
    }

    /// The names of the source that plays, for the lines with no track.
    private var stationLines: StationLines {
        StationLines(liveItem: liveItem, stationName: stationName)
    }

    private var sessionView: DisplayView {
        session.view(fallbackTitle: stationLines.fallbackTitle)
    }

    /// Updates the lines when the name of the selected station changes, also while the station plays.
    private func observeStationName() {
        let name = withObservationTracking {
            StationsModel.shared.selected?.name
        } onChange: { [weak self] in
            // The call comes before the change. The task reads the new name.
            Task { @MainActor [weak self] in self?.observeStationName() }
        }
        guard name != stationName else { return }
        stationName = name
        if !displaySource.isOnDemand { updateLines() }
    }

    private func updateLines() {
        updateInfoFeed()
        let names = stationLines
        if displaySource.isOnDemand, let item = queueItem {
            // ADR 0047 §Manual boost: the trigger gets no station track, and the play of the queue track is the target.
            boost.selectedTrack(nil, valueEnded: false)
            boost.selectedPlay(Self.playID(player.plays, item: item), title: item.title, artist: item.artist)
            showQueueItem(item)
            return
        }
        if queueArtworkID != nil {
            queueArtworkID = nil
            artworkTask?.cancel()
            removeSongImage()
            trackImage = nil
            lines = names.select(track: nil, identity: station, valueEnded: false)
            showImage()
            // The guard below sends nothing when the station has no track, so remove the queue item here.
            updateNowPlaying()
        }
        // ADR 0047 §The trigger: give each change of the selected relay track to the boost model.
        // Before the first ICY text, that is the relay track of the screen, so the Boost button has a target.
        // The trigger starts no candidate before the first ICY text, so this starts no auto-boost.
        // ADR 0032 rule 9: a Socket.IO source holds no state for ICY.
        // ADR 0032 rule 11: a Socket.IO state with no value identity gives the boost model no track,
        // so the title pairing of ADR 0026 cannot select an older block.
        let view = sessionView
        let icyTrack = view.hasIcy ? lastIcyText.flatMap { icyTitleParse(text: $0) } : nil
        let selected = isSocketSource
            ? socketTrack.flatMap { $0.value == nil ? nil : $0 }
            : view.relayTrack
        // ADR 0028: a track whose value block ended is a jingle or the time between songs.
        // The Boost button is gray, and the station lines show.
        let valueEnded = view.valueEnded
        boost.selectedTrack(selected, valueEnded: valueEnded)
        recordRelayTrack(selected, valueEnded: valueEnded)
        // ADR 0032 rule 9: before the first state of a Socket.IO source, the ICY title shows.
        let trackLines = isSocketSource
            ? trackLinesSelect(relay: socketTrack, icy: icyTrack, fallbackTitle: names.fallbackTitle)
            : view.lines
        let newLines = names.select(track: trackLines, identity: station, valueEnded: valueEnded)
        guard newLines != lines else { return }
        let artworkChanged = newLines.artwork != lines.artwork
        lines = newLines
        // A new track with the same artwork loads it again when the retries of that artwork ended with no image.
        if artworkChanged || (artworkRetriesEnded && trackImage == nil && newLines.artwork != nil) {
            PlaybackDiagnostics.record("Artwork: \(Self.artworkKind(newLines.artwork))")
            loadArtwork()
        }
        updateNowPlaying()
    }

    /// The lines and the cover of the queue item, or of the song that plays in it (ADR 0035 §The songs of an
    /// episode items 8 and 9).
    private func showQueueItem(_ item: QueueItem) {
        let song = shownSong
        lines = TrackLines(
            title: song?.title ?? item.title, artist: song == nil ? item.artist : song?.artist,
            artwork: item.cover.map { .url(url: $0.address) }, album: nil, date: nil
        )
        if queueArtworkID != item.id {
            queueArtworkID = item.id
            artworkTask?.cancel()
            removeSongImage()
            // A cover in the memory cache shows at once, with no placeholder between two items of one album.
            trackImage = item.cover.flatMap { loader.cachedPlaybackImage(for: $0) }
            showImage()
            loadQueueArtwork(item)
        }
        loadSongArtwork()
        showImage()
        updateNowPlaying()
    }

    /// Loads the image of the shown song. It does nothing for the address that it loaded last.
    /// A result for an older address or item is ignored.
    private func loadSongArtwork() {
        guard let address = shownSong?.imageUrl, address != songImageURL,
              let cover = Cover(address, source: .index) else { return }
        removeSongImage()
        songImageURL = address
        songArtworkTask = loadPlaybackCover(cover) { model, image in
            guard model.displaySource.isOnDemand, model.songImageURL == address else { return }
            model.songImage = image
            model.showImage()
        }
    }

    private func removeSongImage() {
        songArtworkTask?.cancel()
        songArtworkTask = nil
        songImage = nil
        songImageURL = nil
    }

    private func loadQueueArtwork(_ item: QueueItem) {
        guard let cover = item.cover else { return }
        artworkTask = loadPlaybackCover(cover) { model, image in
            guard model.displaySource.isOnDemand, model.queueArtworkID == item.id else { return }
            model.trackImage = image
            model.showImage()
        }
    }

    private func loadPlaybackCover(_ cover: Cover, apply: @escaping (TrackInfoModel, UIImage) -> Void) -> Task<Void, Never> {
        Task { [weak self, loader] in
            if let copy = await loader.playbackCopy(for: cover), !Task.isCancelled, let self {
                apply(self, copy)
            }
            guard !Task.isCancelled,
                  let original = await loader.playbackImage(for: .url(url: cover.address), source: cover.source, event: nil),
                  !Task.isCancelled, let self else { return }
            apply(self, original)
        }
    }

    /// Loads the artwork of `lines`. A result for an older artwork is ignored.
    ///
    /// ADR 0022 §The artwork retry: a load with no image starts a retry after each interval of `ArtworkRetry`,
    /// while the lines keep the same artwork. A change of the artwork cancels the retry.
    /// The image stays nil while a retry waits.
    private func loadArtwork() {
        if displaySource.isOnDemand {
            if let queueItem { loadQueueArtwork(queueItem) }
            return
        }
        artworkTask?.cancel()
        artworkTask = nil
        artworkRetriesEnded = false
        guard let artwork = lines.artwork else {
            trackImage = nil
            showImage()
            return
        }
        let loader = self.loader
        let event = self.event
        artworkTask = Task { [weak self] in
            var attempt = 1
            while true {
                let loaded = await loader.playbackImage(for: artwork, source: .relay, event: event)
                guard !Task.isCancelled,
                      let delay = self?.artworkLoadEnded(loaded, artwork: artwork, attempt: attempt) else { return }
                do {
                    try await Task.sleep(for: .seconds(delay))
                } catch {
                    return
                }
                attempt += 1
            }
        }
    }

    /// ADR 0033 §The early download: downloads the artwork of a relay display state into the cache when the state
    /// arrives. The relay can remove the image before the audio gets to the state (relay ADR 0011 §The Retention Rule).
    /// The result goes only into the cache. The screen load of ADR 0022 then gets it from the cache.
    private func prefetchArtwork(_ track: RelayTrackDisplay?) {
        guard let artwork = track?.artwork, let event else { return }
        PlaybackDiagnostics.record("Artwork early download: \(Self.artworkKind(artwork))")
        Task { [loader] in
            _ = await loader.playbackImage(for: artwork, source: .relay, event: event)
        }
    }

    /// Applies the result of load `attempt` (1 is the first load) of `artwork`.
    /// Gives the interval in seconds before the next load, or nil when no retry is necessary.
    private func artworkLoadEnded(_ loaded: UIImage?, artwork: RelayArtwork, attempt: Int) -> Int? {
        guard lines.artwork == artwork else { return nil }
        trackImage = loaded
        showImage()
        guard loaded == nil else {
            PlaybackDiagnostics.record("Artwork load: ok")
            return nil
        }
        PlaybackDiagnostics.record("Artwork load: failed, attempt \(attempt)")
        let delay = ArtworkRetry.delay(beforeRetry: attempt)
        artworkRetriesEnded = delay == nil
        return delay
    }

    /// ADR 0022 §The artwork retry: when the path becomes satisfied, load an artwork with no image immediately.
    private func pathBecameSatisfied() {
        guard lines.artwork != nil, trackImage == nil else { return }
        loadArtwork()
    }

    /// ADR 0022 §The playback log: records a change of the selected relay track.
    /// The text has only the artist and the title.
    /// ADR 0028 rule 12: the line tells if the track has a value block, and if its value block ended.
    private func recordRelayTrack(_ track: RelayTrackDisplay?, valueEnded: Bool) {
        guard track != recordedRelayTrack || valueEnded != recordedValueEnded else { return }
        recordedRelayTrack = track
        recordedValueEnded = valueEnded
        if let track {
            let value = valueEnded ? "value ended" : (track.value == nil ? "no value" : "value")
            PlaybackDiagnostics.record("Relay track: \(track.artist) - \(track.title), \(value)")
        } else {
            PlaybackDiagnostics.record("Relay track: none")
        }
    }

    /// The log text for the type of an artwork: relay, URL or none.
    private static func artworkKind(_ artwork: RelayArtwork?) -> String {
        switch artwork {
        case .relay?: "relay"
        case .url?: "URL"
        case nil: "none"
        }
    }

    /// The log text for a relay client status.
    private static func statusText(_ status: RelayStatus) -> String {
        switch status {
        case .connecting: "connecting"
        case .live: "live"
        case .waiting(let seconds): "waiting \(seconds) s"
        case .stopped(value: .requested): "stopped"
        case .stopped(value: .notFound): "stopped, not found"
        case .stopped(value: .notReserved): "stopped, not reserved"
        }
    }

    private func updateNowPlaying() {
        // ADR 0015 §Display: Now Playing gets the first frame of an animated image.
        // ADR 0019: Now Playing gets the album of the lines, or nil when there is no album.
        player.setNowPlayingTrack(
            title: lines.title,
            artist: displaySource.isOnDemand ? (lines.artist ?? "") : trackLinesNowPlayingArtist(lines: lines, language: appLanguage),
            album: lines.album,
            image: image?.images?.first ?? image
        )
    }
}
#endif

#if os(iOS)
private extension Duration {
    /// The duration as seconds.
    var seconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
#endif
