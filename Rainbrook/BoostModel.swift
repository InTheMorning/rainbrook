#if os(iOS)
import Combine
import Foundation
import MusicIndexFFI
import os
import RainbrookCore

/// Decides and pays the auto-boosts and the manual boosts of one playback session. ADR 0047 owns the rules.
///
/// `TrackInfoModel` gives the ICY texts, the relay tracks and the live value payloads to this model.
/// This model runs on the main actor and does no blocking work. The Keychain read occurs in
/// `WalletStore`. The NWC payments and the LNURL requests occur in `BoostPayer` and `NWCClient`.
/// The history file read and write occur in the history store actor.
@MainActor
final class BoostModel: ObservableObject {
    /// The result of the last boost, for the Wallet section.
    @Published private(set) var status: String?
    /// ADR 0031 §The button states: the states of **Boost** and **Support links** for the current track.
    /// One published value holds the two states, so the two buttons change in the same update.
    @Published private(set) var actions = TrackActions.none
    @Published private(set) var walletConnected: Bool?
    private var walletReadID = 0

    var boostButtonState: BoostButtonState {
        BoostButtonState(walletConnected: walletConnected ?? true, isBoostActive: actions.isBoostActive)
    }

    func refreshWalletConnection() async {
        walletReadID += 1
        let readID = walletReadID
        let connected = (try? await walletStore.connection()) != nil
        guard readID == walletReadID, walletConnected != connected else { return }
        walletConnected = connected
    }

    @MainActor
    struct EpisodeSheet {
        let songs: EpisodePlaySongs<SongSettings>
        let position: Double

        var target: KeptManualTarget {
            KeptManualTarget(episode: songs.manualBoost(at: position, language: appLanguage))
        }

        func opened() { songs.sheetOpened(at: position) }
    }

    struct ManualSheet: Identifiable {
        let id = UUID()
        let kept: KeptManualTarget
        let episode: EpisodeSheet?
        /// The on-demand play of the sheet, or nil for a station and a live item.
        let play: OnDemandPoint?
    }

    /// The point of an on-demand play when the boost sheet opened (ADR 0047 §The payment).
    struct OnDemandPoint {
        let isPrivate: Bool
        let position: Double?
    }

    func manualSheet(position: Double?) -> ManualSheet {
        if let id = currentPlay?.id, let songs = episodes[id] {
            let position = position ?? songs.position
            let episode = EpisodeSheet(songs: songs, position: position)
            return ManualSheet(kept: episode.target, episode: episode,
                               play: OnDemandPoint(isPrivate: false, position: position))
        }
        return ManualSheet(
            kept: KeptManualTarget(target: actions.boostTarget, pairing: pairing), episode: nil,
            play: currentPlay.map { OnDemandPoint(isPrivate: privatePlays.contains($0.id), position: position) }
        )
    }
    let episodeReads = PassthroughSubject<Void, Never>()
    /// The boost history, newest first (ADR 0047 §The history).
    @Published private(set) var history: [BoostHistoryEntry] = []
    /// The ids of the history entries with a retry that runs (ADR 0047 §The retry).
    @Published private(set) var retryingEntries: Set<String> = []

    @Published private(set) var autoBoostResultLine: String?
    @Published private(set) var autoBoostSends = 0
    @Published private(set) var heartMark = AutoBoostHeartMark()

    var heartMarkShown: Bool { heartMark.isShown() }
    var musicIndex: MusicIndexClient?
    weak var library: LibraryModel?
    /// The value of each on-demand play (ADR 0047 §The value of an on-demand item). The crate keeps the read result
    /// and applies its rules (musicindex ADR 0117 R-CORE-1). The key of a play is `UUID.uuidString`.
    private let playValues = BoostPlayValues()
    /// The value read of each play that is open. The boost moment waits for it.
    private var playReads: [UUID: Task<Void, Never>] = [:]
    /// The medium of a private item and the songs state of each play (ADR 0047 §Where auto-boost applies).
    /// The app keeps them with the value of the play, so a feed refresh does not change the permission of a play.
    private var playSongs: [UUID: (privateMedium: String?, hasSongs: Bool?)] = [:]
    struct SongSettings {
        let enabled: Bool
        let amount: AutoBoostAmount
        let defaultAmount: Int
        let minimumPlaySeconds: Int64
        let oncePerDay: Bool
        let day: String
        let sender: BoostSender
    }

    /// The open plays of private items. Their records name no feed URL (musicindex ADR 0124 R-PRIVATE-3 item 2).
    private var privatePlays: Set<UUID> = []
    /// The last position of each open play, for the record of its auto-boost.
    private var playPositions: [UUID: Double] = [:]
    private var episodes: [UUID: EpisodePlaySongs<SongSettings>] = [:]
    private var currentSong: CurrentSong?
    private var songHeart: EpisodePlaySongs<SongSettings>.HeartInputs?
    var onEpisodeRanges: ((String, String, any EpisodePlayerSongs) -> Double?)?

    private var feedReads: [String: Task<PlayFeed?, Never>] = [:]
    /// The kept show of the stream (musicindex ADR 0146) and the index feeds of the payloads.
    private lazy var showState = BoostShowState { [weak self] feedGuid, group in
        await self?.indexFeed(feedGuid: feedGuid, group: group)
    }
    /// What plays now: the `feedTitle` of the live item, and whether the selected station plays
    /// (`BoostShowState.stationPlays`). `TrackInfoModel` sets it. musicindex ADR 0146 R-BOOSTSONG-2 and the station
    /// override target use it.
    var playingSources: @MainActor () -> (liveItemTitle: String?, stationPlays: Bool) = { (nil, false) }

    private static let log = Logger(subsystem: "org.musicindex.rainbrook", category: "boost")

    /// ADR 0047 §The retry: the first automatic retry occurs 60 seconds after the boost.
    /// The second automatic retry occurs 600 seconds after the first retry.
    private static let automaticRetryDelays: [Duration] = [.seconds(60), .seconds(600)]

    private let walletStore: WalletStore
    private let connector: any RelayConnecting
    private let fetcher: any SnapshotFetching
    private let historyStore: any BoostHistoryStoring
    private let dailySongRecordStore: DailySongRecordFileStore
    /// ADR 0047 §The limits: the blocks of this session and the songs of the day.
    private var records = AutoBoostRecords()

    private var trigger = BoostTrigger()
    /// ADR 0047 §The minimum play time: the time of the audio. The default is the monotonic clock of the phone.
    /// `TrackInfoModel` sets the audio clock of the player, so a pause stops the count.
    var audioTime: @MainActor () -> Double = { ProcessInfo.processInfo.systemUptime }
    private var pairing = BoostPairing()
    /// The amounts of the boosts that are still paying. The limit check counts them,
    /// so two boosts at the same time cannot go over the daily limit (ADR 0012 §The limits).
    private var reservedSats = 0
    /// The relay track that ICY sync selected last, also nil.
    private var currentTrack: RelayTrackDisplay?
    /// ADR 0028: true when the value block of `currentTrack` ended.
    private var currentValueEnded = false
    /// The play of the queue track that plays, or nil. A station track clears it (ADR 0047 §Manual boost).
    private var currentPlay: (id: UUID, title: String, artist: String?)?
    var onTrackMedia: ((TrackMedia, String) -> Void)?

    init(
        walletStore: WalletStore = WalletStore(secrets: KeychainSecretStore()),
        connector: any RelayConnecting = URLSessionRelayConnector(),
        fetcher: any SnapshotFetching = URLSessionSnapshotFetcher(),
        history: any BoostHistoryStoring = BoostHistoryFileStore(fileURL: BoostModel.historyFileURL()),
        dailySongRecordStore: DailySongRecordFileStore = DailySongRecordFileStore(
            fileURL: BoostModel.dailySongRecordFileURL()
        )
    ) {
        self.walletStore = walletStore
        self.connector = connector
        self.fetcher = fetcher
        self.historyStore = history
        self.dailySongRecordStore = dailySongRecordStore

        // The store is an actor, so the file read occurs off the main actor.
        Task { [weak self] in
            let loaded = await history.load()
            guard let self else { return }
            // A boost can end before the file loads. The lib keeps the entries of the session first.
            self.history = boostHistoryMerge(session: self.history, loaded: loaded)
        }
        Task { [weak self] in
            let loaded = await dailySongRecordStore.load()
            guard let self else { return }
            await dailySongRecordStore.save(self.records.load(loaded))
        }
    }

    /// The history file: `Rainbrook/boost-history.json` in the Application Support folder.
    nonisolated static func historyFileURL() -> URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return folder
            .appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("boost-history.json", isDirectory: false)
    }

    nonisolated static func dailySongRecordFileURL() -> URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return folder
            .appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("auto-boost-songs.json", isDirectory: false)
    }

    // MARK: - Inputs

    /// Gives an ICY text and its relay track to the trigger. A completed track starts a boost.
    /// ADR 0047 §The minimum play time: the time is the audio time, which stops during a pause.
    /// So the trigger can give the play time of the candidate that the text completes.
    func icyText(_ text: String, track: RelayTrackDisplay?) {
        let time = audioTime()
        trigger.setStationsAndLiveItems(value: BoostSettings().stationsAndLiveItems)
        let candidateID = trigger.running()?.id
        let completed = trigger.receiveText(text: text, track: track, time: time)
        candidateChanged()
        guard let completed else { return }
        boost(completed, candidateID: candidateID)
    }

    /// Gives the relay track that ICY sync selected to the trigger.
    /// Also keeps the track, also nil, as the current track for a manual boost.
    /// ADR 0024 §The chapter change: a new chapter state can complete a candidate. That starts a boost.
    /// `valueEnded` is true when the value block of the track ended (ADR 0028). Then no manual target exists.
    /// The trigger gets the track with no change, so an auto-boost of the song that ended stays.
    func selectedTrack(_ track: RelayTrackDisplay?, valueEnded: Bool = false) {
        let time = audioTime()
        trigger.setStationsAndLiveItems(value: BoostSettings().stationsAndLiveItems)
        let candidateID = trigger.running()?.id
        let completed = trigger.selectedTrack(track: track, time: time)
        candidateChanged()
        currentTrack = track
        currentValueEnded = valueEnded
        currentPlay = nil
        updateActions()
        if let completed {
            boost(completed, candidateID: candidateID)
        }
    }

    /// Keeps the play of the queue track that plays, or nil, for a manual boost (ADR 0047 §Manual boost).
    /// The value of the play comes from `startOnDemandPlay`. Until it arrives, no manual target exists.
    func selectedPlay(_ playID: UUID?, title: String, artist: String?) {
        guard currentPlay?.id != playID || currentPlay?.title != title || currentPlay?.artist != artist else { return }
        let previous = currentPlay?.id
        currentPlay = playID.map { (id: $0, title: title, artist: artist) }
        // In an episode with songs, the play of the mark is the song visit.
        if previous != playID, let id = heartPlayID(onDemand: true) { heartMark.playStarted(id: id) }
        updateSongHeart()
        updateActions()
    }

    /// Keeps a live value payload for the pairing.
    /// `audioAt` is the audio time when its audio plays, or nil when it plays now (ADR 0047 §Manual boost).
    /// `liveAt` is the monotonic time of arrival plus the delay.
    func payload(_ payload: RelayValuePayload, audioAt: Double? = nil, liveAt: Double? = nil) {
        // musicindex ADR 0146: keep the show title, and read the index feed before a boost.
        showState.receive(payload)
        pairing.receive(payload: payload, audioAt: audioAt, liveAt: liveAt)
        updateActions()
    }

    /// The audio of each waiting payload with a time at or before `now` plays.
    func hearPayloads(at now: Double) {
        pairing.hear(now: now)
        updateActions()
    }

    /// The earliest time when the audio of a waiting payload plays, or nil.
    var nextAudioTime: Double? { pairing.nextAudioTime() }

    /// ADR 0047 §The trigger item 6: a seek in the HLS window, or a new item after a long pause, drops the candidate.
    /// The payloads, the paid blocks and the history stay. The heard dead block stops (BoostPairing.positionJumped).
    func positionJumped() {
        trigger.endSession()
        pairing.positionJumped()
        updateActions()
    }

    /// ADR 0035 §The HLS window item 10: a new item after a pause. Each waiting payload gets its live time.
    /// ADR 0047 §The trigger item 6: the candidate drops. The heard payload, the paid blocks and the history stay.
    func positionLost() {
        trigger.endSession()
        pairing.positionLost()
        updateActions()
    }

    /// ADR 0054 §The source sequence item 18: a change of source ends the trigger session only.
    /// The trigger drops its candidate. The pairing, the paid blocks and the history stay.
    func streamChanged() {
        trigger.endSession()
    }

    /// musicindex ADR 0146 R-BOOSTSONG-2 item 4: a different stream starts, so the kept show payload is removed.
    func streamStarted() {
        showState.streamStarted()
    }

    /// Ends the session. The candidate, the payloads and the paid blocks are cleared.
    func sessionEnded() {
        trigger.endSession()
        pairing.clear()
        records.endSession()
        updateActions()
    }

    /// Sets `actions` from the current track and the pairing (ADR 0031 §The button states).
    /// The value changes only when it is different, so the views do not update without a change.
    private func updateActions() {
        let next = if let play = currentPlay {
            if let songs = episodes[play.id] {
                TrackActions(episodeBoost: songs.manualBoost(at: songs.position, language: appLanguage))
            } else {
                TrackActions(onDemandTarget: playValues.manualTarget(playId: play.id.uuidString, title: play.title,
                                                                     artist: play.artist))
            }
        } else {
            TrackActions(track: currentTrack, valueEnded: currentValueEnded, pairing: pairing)
        }
        if next != actions {
            actions = next
            // The record of a song in an episode names the feed of the song. The index read of the item gives the
            // feed of each other play.
            if let play = currentPlay, let songs = episodes[play.id],
               case .onDemand(_, _, let payload) = next.boostTarget, songs.isSong(payload) {
                showState.readFeed(of: payload)
            }
        }
    }

    // MARK: - Boost

    /// ADR 0047 §Overrides item 3: the amount of a station candidate, from its track and its scope.
    private func stationAmount(track: RelayTrackDisplay?, inScope: Bool, settings: BoostSettings) -> AutoBoostAmount {
        let release = track.flatMap { pairing.payload(track: $0)?.feedGuid }
            .map { BoostOverrideTarget.release(feedGuid: $0) }
        return BoostOverrides().amount(
            permitted: inScope, release: release,
            station: BoostOverrides.stationTarget(
                selectedStationID: StationsModel.shared.selected?.id, stationPlays: playingSources().stationPlays
            ), defaultAmount: settings.amountSats
        )
    }

    /// ADR 0047 §The signals item 5: a new station candidate is the next play for the mark of a failed result.
    private func candidateChanged() {
        objectWillChange.send()
        if let id = trigger.running()?.id { heartMark.playStarted(id: id) }
    }

    private func boost(_ completed: BoostCompleted, candidateID: String?) {
        let settings = BoostSettings()
        let amount = stationAmount(track: completed.track, inScope: completed.inScope, settings: settings)
        let amountSats: Int64
        switch amount {
        case .amount(let value): amountSats = value
        // ADR 0047 §The limits: the disabled check comes first, so an override gives no text while auto-boost is off.
        case .never(let target):
            if settings.isEnabled { status = boostSkipText(reason: .never(target: target), language: appLanguage) }
            return
        case .notPermitted:
            if settings.isEnabled { status = boostSkipText(reason: .outOfScope, language: appLanguage) }
            return
        }
        let day = SpendingLimit.dayKey(for: Date())
        let decision = boostDecide(
            enabled: settings.isEnabled,
            amountSats: amountSats,
            track: completed.track,
            pairing: pairing,
            paidBlocks: records.paidBlocks,
            limit: spendingLimitRecording(limit: SpendingLimitStore().limit, amount: Int64(reservedSats), day: day),
            day: day,
            playedSeconds: completed.playedSeconds,
            minimumPlaySeconds: Int64(settings.minimumPlaySeconds),
            inScope: completed.inScope,
            paidSongs: settings.oncePerSongEachDay ? records.paidSongs(day: day) : nil
        )

        completeAutoBoost(
            decision, amountSats: Int(amountSats), day: day,
            title: completed.track?.title, artist: completed.track?.artist, onDemand: false,
            boostedPlayID: candidateID
        )
    }

    /// ADR 0047 §The value of an on-demand item item 5: reads the value and the override targets when a play starts.
    /// `RootView` calls it again when `library` or `musicIndex` is set, so the play starts in the crate only after
    /// these guards.
    func startOnDemandPlay(_ play: CurrentPlay, item: QueueItem) {
        guard let playID = UUID(uuidString: play.playId) else { return }
        let key = playID.uuidString
        if isPrivateKey(key: item.feedGuid) {
            guard let library, playValues.start(playId: key) else { return }
            let track = library.contents.allTracks.first { $0.trackGuid == item.trackGuid && $0.feedGuid == item.feedGuid }
            objectWillChange.send()
            privatePlays.insert(playID)
            playSongs[playID] = (track?.medium, track?.hasSongs)
            _ = playValues.readLibrary(
                playId: key, feedGuid: item.feedGuid, itemTitle: item.title, releaseTitle: track?.releaseTitle,
                payload: track.flatMap { try? privateValuePayload(track: $0, playId: key) }
            )
            updateActions()
            return
        }
        guard let client = musicIndex, playValues.start(playId: key) else { return }
        let feedRead = feedRead(feedGuid: item.feedGuid, group: item.group, client: client)
        playReads[playID] = Task { [weak self] in
            async let track = client.trackValue(
                feedGuid: item.feedGuid, trackGuid: item.trackGuid, group: item.group, playID: key,
                now: ProcessInfo.processInfo.systemUptime
            )
            let (value, media) = await track
            if let media { self?.onTrackMedia?(media, play.playId) }
            if let value, !value.splits.isEmpty {
                self?.startEpisode(play: play, id: playID, value: value, client: client)
            }
            let feed = await feedRead.value
            guard let self else { return }
            if let feed { self.showState.keep(feed, feedGuid: item.feedGuid) }
            self.objectWillChange.send()
            self.playSongs[playID] = (nil, value?.hasSongs)
            _ = self.playValues.readFeed(playId: key, feedGuid: item.feedGuid, itemTitle: item.title, feed: feed,
                                         payload: value?.payload)
            self.updateActions()
        }
    }

    private func startEpisode(play: CurrentPlay, id: UUID, value: BoostTrackValue, client: MusicIndexClient) {
        guard let songs = EpisodePlaySongs<SongSettings>(client: client, value: value, playID: play.playId) else { return }
        episodes[id] = songs
        guard let position = onEpisodeRanges?(play.playId, play.itemId, songs) else { return }
        songs.move(to: position)
        updateActions()
        updateSongHeart()
        songs.start { [weak self] in
            guard let self else { return }
            self.updateActions()
            self.updateSongHeart()
            self.payEpisodeVisits(id)
            self.episodeReads.send()
        }
    }

    func episodePosition(playID: String, position: Double) {
        guard let id = UUID(uuidString: playID) else { return }
        playPositions[id] = position
        guard let songs = episodes[id] else { return }
        songs.move(to: position)
        if currentPlay?.id == id {
            updateActions()
            updateSongHeart()
        }
    }

    func currentSongChanged(_ song: CurrentSong?) {
        guard currentSong != song else { return }
        // While a station plays, a song of the episode that waits must not clear the mark of the station.
        if currentPlay != nil, let song, currentSong?.playId != song.playId { heartMark.playStarted(id: song.playId) }
        currentSong = song
        updateSongHeart()
    }

    private func updateSongHeart() {
        let next = currentPlay.flatMap { episodes[$0.id]?.heartInputs(for: currentSong) }
        guard songHeart != next else { return }
        objectWillChange.send()
        songHeart = next
    }

    func onDemandResult(_ result: OnDemandResult, playID: String, item: QueueItem) {
        switch result {
        case .songLeft(let split, let moment):
            guard let id = UUID(uuidString: playID), let songs = episodes[id] else { return }
            let settings = BoostSettings()
            let amount = onDemandAmount(playID: id, item: item, settings: settings, isKnownSong: true)
            songs.songLeft(split: split, moment: moment, context: SongSettings(
                enabled: settings.isEnabled, amount: amount, defaultAmount: settings.amountSats,
                minimumPlaySeconds: Int64(settings.minimumPlaySeconds), oncePerDay: settings.oncePerSongEachDay,
                day: SpendingLimit.dayKey(for: Date()), sender: settings.sender(appVersion: AppBuildValues.current.version)
            ))
            payEpisodeVisits(id)
        case .left(let moment):
            onDemandMoment(moment, item: item)
        case .boostMoment:
            break
        }
    }

    private func payEpisodeVisits(_ id: UUID) {
        guard let songs = episodes[id] else { return }
        for payment in songs.takePayments() {
            let settings = payment.context
            // The limit and the song record are for one local day. After midnight, a visit of the day before does not pay.
            guard settings.day == SpendingLimit.dayKey(for: Date()) else { continue }
            let decision = boostDecideOnDemand(
                enabled: settings.enabled, amount: settings.amount, payload: payment.payload, paidBlocks: records.paidBlocks,
                limit: spendingLimitRecording(limit: SpendingLimitStore().limit, amount: Int64(reservedSats), day: settings.day),
                day: settings.day, moment: payment.moment, minimumPlaySeconds: settings.minimumPlaySeconds,
                paidSongs: settings.oncePerDay ? records.paidSongs(day: settings.day) : nil
            )
            let sats: Int
            if case .amount(let value) = settings.amount { sats = Int(value) } else { sats = settings.defaultAmount }
            let context = showState.onDemandContext(
                action: .auto, uuid: UUID().uuidString, payload: payment.payload, show: payment.show, isPrivate: false,
                positionSeconds: nil
            )
            completeAutoBoost(
                decision, amountSats: sats, day: settings.day, title: payment.payload.title, artist: payment.artist,
                onDemand: true, boostedPlayID: payment.moment.playId, context: context, sender: settings.sender
            )
        }
        if songs.canRemove { episodes[id] = nil }
    }

    private func endEpisode(_ id: UUID) -> Bool {
        guard let songs = episodes[id] else { return false }
        songs.end()
        payEpisodeVisits(id)
        return !songs.ranges.isEmpty
    }

    /// ADR 0047 §Auto-boost of an on-demand item items 6 and 7: decides and pays at the boost moment of a play.
    private func onDemandMoment(_ moment: PlayMoment, item: QueueItem) {
        guard let playID = UUID(uuidString: moment.playId) else { return }
        let position = playPositions.removeValue(forKey: playID)
        let isPrivate = privatePlays.remove(playID) != nil
        guard playValues.moment(playId: playID.uuidString) else { return }
        let hadSongRanges = endEpisode(playID)
        let read = playReads[playID]
        let settings = BoostSettings()
        // The switch applies as it is at the boost moment. A change during the read does not change this play.
        let episodesWithoutSongs = settings.episodesWithoutSongs
        let day = SpendingLimit.dayKey(for: Date())
        Task {
            await read?.value
            self.objectWillChange.send()
            let value = self.playValues.end(playId: playID.uuidString)
            self.playReads[playID] = nil
            defer {
                self.playSongs[playID] = nil
                self.updateActions()
            }
            guard !hadSongRanges, !self.endEpisode(playID) else { return }
            let amount = self.onDemandAmount(playID: playID, item: item, settings: settings,
                                             episodesWithoutSongs: episodesWithoutSongs, release: value?.release)
            let decision = boostDecideOnDemand(
                enabled: settings.isEnabled, amount: amount, payload: value?.payload, paidBlocks: self.records.paidBlocks,
                limit: spendingLimitRecording(limit: SpendingLimitStore().limit, amount: Int64(self.reservedSats), day: day), day: day,
                moment: moment, minimumPlaySeconds: Int64(settings.minimumPlaySeconds),
                paidSongs: settings.oncePerSongEachDay ? self.records.paidSongs(day: day) : nil
            )
            let sats: Int
            if case .amount(let value) = amount { sats = Int(value) } else { sats = settings.amountSats }
            let context = value?.payload.map {
                self.showState.onDemandContext(
                    action: .auto, uuid: UUID().uuidString, payload: $0, show: nil, isPrivate: isPrivate,
                    positionSeconds: position
                )
            }
            self.completeAutoBoost(
                decision, amountSats: sats, day: day, title: item.title, artist: item.artist, onDemand: true,
                boostedPlayID: playID.uuidString, context: context
            )
        }
    }

    private func onDemandAmount(
        playID: UUID, item: QueueItem?, settings: BoostSettings, episodesWithoutSongs: Bool? = nil,
        release: BoostOverrideTarget? = nil, isKnownSong: Bool = false
    ) -> AutoBoostAmount {
        BoostOverrides().onDemandAmount(
            item: item, privateMedium: playSongs[playID]?.privateMedium, hasSongs: playSongs[playID]?.hasSongs,
            episodesWithoutSongs: episodesWithoutSongs ?? settings.episodesWithoutSongs,
            release: release ?? (isKnownSong ? item.map { boostOnDemandTarget(feedGuid: $0.feedGuid) } : nil),
            defaultAmount: settings.amountSats, isKnownSong: isKnownSong
        )
    }

    private func onDemandHeartInputs(
        play: CurrentPlay, playID: UUID, item: QueueItem?, settings: BoostSettings
    ) -> (amount: AutoBoostAmount, hasValue: Bool?, played: Double, duration: Double?) {
        // An episode with only local splits has no song. It uses the rules of an episode without songs.
        if let songs = episodes[playID], !songs.ranges.isEmpty {
            let inputs = songs.heartInputs(for: currentSong)
            return (
                !inputs.isKnownSong ? .notPermitted : onDemandAmount(
                    playID: playID, item: item, settings: settings, isKnownSong: inputs.isKnownSong
                ),
                inputs.hasValue, inputs.song?.playedSeconds ?? 0, inputs.song?.durationSeconds
            )
        }
        let value = playValues.value(playId: playID.uuidString)
        return (
            onDemandAmount(playID: playID, item: item, settings: settings, release: value?.release),
            playValues.hasValue(playId: playID.uuidString), play.playedSeconds, play.durationSeconds
        )
    }

    func overrideTargets(for play: CurrentPlay?) -> [BoostOverrideSheet.Target] {
        guard let play, let playID = UUID(uuidString: play.playId) else { return [] }
        return playValues.value(playId: playID.uuidString).map { [.init(target: $0.release, name: $0.releaseName)] } ?? []
    }

    func autoBoostLine(for play: CurrentPlay?, item: QueueItem?) -> String? {
        guard let play, let playID = UUID(uuidString: play.playId) else { return nil }
        let settings = BoostSettings()
        let inputs = onDemandHeartInputs(play: play, playID: playID, item: item, settings: settings)
        return autoBoostLineBefore(
            enabled: settings.isEnabled, amount: inputs.amount, hasValue: inputs.hasValue, playedSeconds: inputs.played,
            thresholdSeconds: boostThresholdSeconds(
                durationSeconds: inputs.duration, minimumPlaySeconds: Int64(settings.minimumPlaySeconds)
            ), language: appLanguage
        )
    }

    func autoBoostHeart(for play: CurrentPlay?, item: QueueItem?, reduceMotion: Bool) -> AutoBoostHeart {
        guard let play, let playID = UUID(uuidString: play.playId) else { return MusicIndexFFI.autoBoostHeart(enabled: false, amount: .notPermitted, hasValue: nil, playedSeconds: 0, thresholdSeconds: 0, reduceMotion: reduceMotion, language: appLanguage) }
        let settings = BoostSettings()
        let inputs = onDemandHeartInputs(play: play, playID: playID, item: item, settings: settings)
        return MusicIndexFFI.autoBoostHeart(
            enabled: settings.isEnabled, amount: inputs.amount, hasValue: inputs.hasValue, playedSeconds: inputs.played,
            thresholdSeconds: boostThresholdSeconds(
                durationSeconds: inputs.duration, minimumPlaySeconds: Int64(settings.minimumPlaySeconds)
            ),
            reduceMotion: reduceMotion, language: appLanguage
        )
    }

    /// ADR 0047 §The signals items 1 to 8 for a station or a live item: the candidate of the trigger fills the heart.
    /// The threshold is **Minimum play time**. No candidate gives the empty heart: the first text of a session, an
    /// empty text, and the empty song key of a block type that is off (ADR 0047 §The trigger item 9).
    func stationAutoBoostHeart(reduceMotion: Bool) -> AutoBoostHeart {
        guard let running = trigger.running() else { return MusicIndexFFI.autoBoostHeart(enabled: false, amount: .notPermitted, hasValue: nil, playedSeconds: 0, thresholdSeconds: 0, reduceMotion: reduceMotion, language: appLanguage) }
        let settings = BoostSettings()
        return MusicIndexFFI.autoBoostHeart(
            enabled: settings.isEnabled,
            amount: stationAmount(track: running.track, inScope: running.inScope, settings: settings),
            hasValue: running.track.map { pairing.payload(track: $0) != nil } ?? false,
            playedSeconds: boostRunningPlayedSeconds(running: running, time: audioTime()),
            thresholdSeconds: Double(settings.minimumPlaySeconds),
            reduceMotion: reduceMotion, language: appLanguage
        )
    }

    /// The shared steps of the station auto-boost and the on-demand auto-boost after the decision.
    private func completeAutoBoost(
        _ decision: BoostDecision, amountSats: Int, day: String, title: String?, artist: String?, onDemand: Bool,
        boostedPlayID: String? = nil, context: BoostContext? = nil, sender: BoostSender? = nil
    ) {
        switch decision {
        case .skip(let reason):
            Self.log.notice("Boost skipped: \(Self.reasonName(reason), privacy: .public)")
            // ADR 0047 §The minimum play time: a tooShort skip adds no block to the records.
            // So a later full play of the same block can still boost.
            if let text = boostSkipText(reason: reason, language: appLanguage) {
                status = text
                if onDemand, let title { autoBoostResultLine = appText("%1$@. %2$@", title, text) }
            }
        case .pay(let payload, let parts):
            // Hold the keys before the wallet read, so a second completed track cannot pay them again.
            let recordID = records.start(block: payload.blockGuid, song: dailySongIdentity(payload: payload), day: day)
            reservedSats += amountSats
            Self.log.notice("Boost started: \(amountSats, privacy: .public) sats, \(parts.count, privacy: .public) parts")
            // The task keeps the model until the payment and the history write are complete.
            Task {
                await self.payAutoBoost(
                    parts: parts, payload: payload, amountSats: amountSats,
                    title: title, artist: artist, onDemand: onDemand, boostedPlayID: boostedPlayID, recordID: recordID,
                    context: context, sender: sender
                )
            }
        }
    }

    /// ADR 0047 §The limits: the payment starts, so the keys of the boost become records.
    private func autoBoostSent(recordID: Int) {
        autoBoostSends += 1
        guard let record = records.send(recordID) else { return }
        Task { await dailySongRecordStore.save(record) }
    }

    /// The play that shows the mark now: the on-demand play, or the running station candidate.
    private func heartPlayID(onDemand: Bool) -> String? {
        guard onDemand else { return trigger.running()?.id }
        if let id = currentPlay?.id, episodes[id]?.ranges.isEmpty == false { return currentSong?.playId }
        return currentPlay?.id.uuidString
    }

    /// Pays one auto-boost, then sets the status, the result line of an on-demand play and the history entry.
    /// Two boosts can run at the same time. Each boost has its own payer.
    private func payAutoBoost(
        parts: [BoostPart], payload: RelayValuePayload, amountSats: Int,
        title: String?, artist: String?, onDemand: Bool, boostedPlayID: String?, recordID: Int,
        context: BoostContext?, sender: BoostSender?
    ) async {
        let sender = sender ?? BoostSettings().sender(appVersion: AppBuildValues.current.version)
        let context = context ?? boostContext(action: .auto, payload: payload)
        // ADR 0047 §The signals item 4: the heart pulses at the send, not when no wallet is connected.
        guard let result = await pay(
            parts: parts, payload: payload, amountSats: amountSats, sender: sender, context: context,
            onSend: { [weak self] in self?.autoBoostSent(recordID: recordID) }
        ) else {
            // ADR 0047 §The limits: a boost with no wallet did not start, so it adds no record.
            records.cancel(recordID)
            status = boostNoWalletText(language: appLanguage)
            objectWillChange.send()
            heartMark.record(failed: true, boostedPlayId: boostedPlayID, currentPlayId: heartPlayID(onDemand: onDemand))
            if onDemand, let title { autoBoostResultLine = appText("%1$@. %2$@", title, boostNoWalletText(language: appLanguage)) }
            return
        }
        status = boostStatusText(result: result.counts, language: appLanguage)
        objectWillChange.send()
        heartMark.record(
            failed: boostResultFailed(result: result.counts), boostedPlayId: boostedPlayID,
            currentPlayId: heartPlayID(onDemand: onDemand)
        )
        if onDemand, let title {
            autoBoostResultLine = autoBoostLineAfter(
                title: title, amountSats: Int64(amountSats), recipients: payload.destinations.compactMap(\.name), result: result.counts, language: appLanguage
            )
        }
        if let title {
            await addHistoryEntry(
                kind: .auto, title: title, artist: artist, amountSats: amountSats, message: sender.message, result: result
            )
        }
    }

    // MARK: - Manual boost

    /// Gives the split and routing fee estimate for a manual boost before Send (ADR 0047 §Manual boost).
    func manualPreview(target: KeptManualTarget, amountSats: Int) -> ManualBoostPreview {
        guard case .pay(let payload, _) = boostDecideManual(
            amountSats: Int64(amountSats), target: target.decisionTarget, pairing: pairing
        ) else {
            return boostManualPreview(amountSats: 0, destinations: [])
        }
        return boostManualPreview(
            amountSats: Int64(amountSats), destinations: payload.destinations, episodePart: payload.episodePart
        )
    }

    /// The result of one manual boost for the boost sheet.
    struct ManualBoostOutcome {
        let text: String
        /// The history entry of the boost, or nil when the app made no entry.
        let entryID: String?
    }

    /// Sends one manual boost for the given target, and gives the result text for the boost sheet.
    ///
    /// The boost sheet gives the target of the moment that it opened, with its payload of that moment.
    /// ADR 0047 §The limits: the daily limit does not stop a manual boost, but its sats count.
    /// A skipped boost gives no history entry.
    func sendManualBoost(
        target kept: KeptManualTarget, sheet: ManualSheet, amountSats: Int, message: String, senderName: String
    ) async -> ManualBoostOutcome {
        let target = kept.target
        let decision = boostDecideManual(amountSats: Int64(amountSats), target: kept.decisionTarget, pairing: pairing)
        switch decision {
        case .skip(let reason):
            Self.log.notice("Manual boost skipped: \(Self.reasonName(reason), privacy: .public)")
            return ManualBoostOutcome(text: boostSkipText(reason: reason, language: appLanguage) ?? appText("No boost. No V4V track plays."), entryID: nil)
        case .pay(let payload, let parts):
            let sender = BoostSettings.sender(
                message: message, senderName: senderName, appVersion: AppBuildValues.current.version
            )
            // An auto-boost at the same time counts this amount in its limit check.
            reservedSats += amountSats
            Self.log.notice("Manual boost started: \(amountSats, privacy: .public) sats, \(parts.count, privacy: .public) parts")
            let context = if let play = sheet.play {
                showState.onDemandContext(
                    action: .boost, uuid: UUID().uuidString, payload: payload, show: kept.show,
                    isPrivate: play.isPrivate,
                    positionSeconds: sheet.episode?.songs.isSong(payload) == true ? nil : play.position
                )
            } else {
                boostContext(action: .boost, payload: payload)
            }
            guard let result = await pay(
                parts: parts, payload: payload, amountSats: amountSats, sender: sender, context: context
            ) else {
                status = boostNoWalletText(language: appLanguage)
                return ManualBoostOutcome(text: boostNoWalletText(language: appLanguage), entryID: nil)
            }
            let text = boostStatusText(result: result.counts, language: appLanguage)
            status = text
            var entryID: String?
            if let target {
                entryID = await addHistoryEntry(
                    kind: .manual, title: target.title, artist: target.artist,
                    amountSats: amountSats, message: sender.message, result: result
                )
            }
            return ManualBoostOutcome(text: text, entryID: entryID)
        }
    }

    // MARK: - Payment and history

    /// The record data of one boost: the action, a new UUID, the show that plays and the song feed title.
    /// ADR 0023 §The boost record and musicindex ADR 0146 R-BOOSTSONG-2. Each split of the boost gets this value.
    private func boostContext(action: BoostAction, payload: RelayValuePayload) -> BoostContext {
        let sources = playingSources()
        return showState.context(
            action: action, uuid: UUID().uuidString, payload: payload, liveItemTitle: sources.liveItemTitle,
            playingStationName: sources.stationPlays ? StationsModel.shared.selected?.name : nil
        )
    }

    /// One index read of a feed for each feed GUID. A failed read is not kept, so the next call reads it again.
    private func feedRead(feedGuid: String, group: MediumGroup, client: MusicIndexClient) -> Task<PlayFeed?, Never> {
        if let existing = feedReads[feedGuid] { return existing }
        let read = Task { [weak self] in
            let feed = try? await client.playFeed(guid: feedGuid, group: group, now: ProcessInfo.processInfo.systemUptime)
            if feed == nil { self?.feedReads[feedGuid] = nil }
            return feed
        }
        feedReads[feedGuid] = read
        return read
    }

    /// The index feed of a payload (musicindex ADR 0146 R-BOOSTSONG-3 item 2), or nil. The read uses the group of the
    /// payload (musicindex ADR 0149 R-PODSEARCH-5 item 5).
    private func indexFeed(feedGuid: String, group: MediumGroup) async -> PlayFeed? {
        guard let client = musicIndex else { return nil }
        return await feedRead(feedGuid: feedGuid, group: group, client: client).value
    }

    /// Pays the parts of one boost. The auto-boost and the manual boost use this path.
    ///
    /// The caller adds `amountSats` to `reservedSats` before this call. This method removes it on each path.
    /// Gives nil when no wallet is connected. Then no payment starts.
    /// `onSend` runs when the wallet is connected, before the payment starts.
    private func pay(
        parts: [BoostPart], payload: RelayValuePayload, amountSats: Int, sender: BoostSender, context: BoostContext,
        onSend: (() -> Void)? = nil
    ) async -> BoostPaymentResultSummary? {
        defer { reservedSats -= amountSats }
        let connection: NWCConnection?
        do {
            connection = try await walletStore.connection()
        } catch {
            connection = nil
        }
        guard let connection else {
            Self.log.notice("Boost not paid: no wallet")
            return nil
        }
        onSend?()
        let client = NWCClient(connection: connection, connector: connector, timeout: .seconds(30))
        let payer = BoostPayerRunner(wallet: client, fetcher: fetcher)
        let result = await payer.pay(
            parts: parts, payload: payload, amountSats: amountSats, sender: sender, context: context
        )

        // ADR 0047 §The limits: the lib counts the paid and the unknown parts, rounded up to full sats.
        let spent = Int(boostSpentSats(result: result.counts))
        if spent > 0 {
            SpendingLimitStore().record(spent, on: SpendingLimit.dayKey(for: Date()))
        }
        Self.log.notice(
            "Boost done: \(result.paidParts, privacy: .public) of \(result.totalParts, privacy: .public) parts paid, \(result.unknownParts, privacy: .public) unknown, \(result.paidSats, privacy: .public) sats paid"
        )
        // ADR 0023: the log gives only the number of lightning address parts on each path.
        let addressParts = result.parts.filter { $0.kind == .lightningAddress }
        let keysendCount = addressParts.filter { $0.path == .keysend }.count
        let invoiceCount = addressParts.filter { $0.path == .invoice }.count
        Self.log.notice(
            "Boost lightning address paths: \(keysendCount, privacy: .public) keysend, \(invoiceCount, privacy: .public) invoice"
        )
        return result
    }

    /// Adds one entry to the history list, then to the history store.
    /// The store is an actor, so the file write occurs off the main actor.
    /// Gives the id of the new entry.
    @discardableResult
    private func addHistoryEntry(
        kind: BoostEntryKind, title: String, artist: String?, amountSats: Int, message: String?, result: BoostPaymentResultSummary
    ) async -> String {
        let entry = BoostHistoryEntry(
            id: UUID().uuidString, dateSeconds: Int64(Date().timeIntervalSince1970),
            kind: kind,
            title: title,
            artist: artist.flatMap { $0.isEmpty ? nil : $0 },
            amountSats: Int64(amountSats),
            message: message,
            parts: result.parts
        )
        // The list on the main actor is the source for the screen. Two boosts that end at the same
        // time are added in the sequence that they end, so a newer entry is never lost from the list.
        history = boostHistoryAdd(entries: history, entry: entry)
        // The store actor writes the file off the main actor.
        _ = await historyStore.add(entry)
        if boostEntryHasRetryableParts(entry: entry) {
            startAutomaticRetry(entryID: entry.id)
        }
        return entry.id
    }

    // MARK: - Retry

    /// Sends the retryable parts of one history entry again. This is the manual retry (ADR 0047 §The retry).
    /// It does nothing when the entry has no retryable part or when a retry of the entry runs.
    func retry(entryID: String) async {
        _ = await retryEntry(id: entryID, automaticAttempt: nil)
    }

    /// Starts the automatic retries of one entry (ADR 0047 §The retry).
    ///
    /// The task waits 60 seconds and sends the retryable parts again. If a part stays retryable,
    /// it waits 600 seconds more and sends them again. Then it stops.
    /// The end of a session does not cancel the task. The task stops when the app ends.
    /// `Task.sleep` does not block the main actor.
    private func startAutomaticRetry(entryID: String) {
        Task { [weak self] in
            for (index, delay) in Self.automaticRetryDelays.enumerated() {
                try? await Task.sleep(for: delay)
                guard let self else { return }
                let continues = await self.retryEntry(id: entryID, automaticAttempt: index + 1)
                guard continues else { return }
            }
        }
    }

    /// Sends the retryable parts of one entry again. The manual retry and the automatic retry use this path.
    ///
    /// `automaticAttempt` is the number of the automatic retry, or nil for a manual retry.
    /// Gives false when the automatic retries of the entry must stop.
    private func retryEntry(id: String, automaticAttempt: Int?) async -> Bool {
        let attemptText = automaticAttempt.map { "automatic \($0)" } ?? "manual"
        guard let entry = history.first(where: { $0.id == id }), boostEntryHasRetryableParts(entry: entry) else { return false }
        // Only one retry of an entry runs at a time. An automatic retry skips this attempt
        // when a manual retry of the entry runs, and the next automatic retry can occur.
        guard !retryingEntries.contains(id) else {
            Self.log.notice("Boost retry skipped: \(attemptText, privacy: .public), a retry runs")
            return true
        }
        retryingEntries.insert(id)
        defer { retryingEntries.remove(id) }

        let amountSats = Int(boostEntryRetryableSats(entry: entry))
        let day = SpendingLimit.dayKey(for: Date())
        // ADR 0047 §The limits of a retry: the daily limit stops only an automatic retry of an auto-boost.
        // The boosts that pay at this time count.
        if automaticAttempt != nil, entry.kind == .auto {
            let limit = spendingLimitRecording(limit: SpendingLimitStore().limit, amount: Int64(reservedSats), day: day)
            // ADR 0039 item 3: with no limit, the retry does not stop.
            if !spendingLimitPermits(limit: limit, amount: Int64(amountSats), day: day), let remainingSats = spendingLimitRemaining(limit: limit, day: day) {
                Self.log.notice("Boost retry stopped: \(attemptText, privacy: .public), over the daily limit")
                status = boostSkipText(reason: .overDailyLimit(remainingSats: remainingSats), language: appLanguage)
                return false
            }
        }

        // An auto-boost at the same time counts this amount in its limit check.
        reservedSats += amountSats
        defer { reservedSats -= amountSats }

        let connection: NWCConnection?
        do {
            connection = try await walletStore.connection()
        } catch {
            connection = nil
        }
        guard let connection else {
            Self.log.notice("Boost retry not sent: \(attemptText, privacy: .public), no wallet")
            status = boostNoWalletText(language: appLanguage)
            return false
        }
        let retryCount = boostEntryRetryableCount(entry: entry)
        Self.log.notice(
            "Boost retry started: \(attemptText, privacy: .public), \(retryCount, privacy: .public) parts, \(amountSats, privacy: .public) sats"
        )
        let client = NWCClient(connection: connection, connector: connector, timeout: .seconds(30))
        let payer = BoostPayerRunner(wallet: client, fetcher: fetcher)
        let newParts = await payer.retry(parts: entry.parts)

        // ADR 0047 §The limits of a retry: the lib counts only the parts that changed in this retry.
        let spent = Int(boostRetrySpentSats(old: entry.parts, new: newParts))
        if spent > 0 {
            SpendingLimitStore().record(spent, on: SpendingLimit.dayKey(for: Date()))
        }

        // The retry updates the same entry. It adds no new entry.
        let updatedEntry = BoostHistoryEntry(
            id: entry.id, dateSeconds: entry.dateSeconds, kind: entry.kind, title: entry.title, artist: entry.artist,
            amountSats: entry.amountSats, message: entry.message, parts: newParts
        )
        history = boostHistoryUpdate(entries: history, entry: updatedEntry)
        // The store actor writes the file off the main actor.
        _ = await historyStore.update(updatedEntry)

        let result = BoostPaymentResultSummary(parts: newParts)
        Self.log.notice(
            "Boost retry done: \(attemptText, privacy: .public), \(result.paidParts, privacy: .public) of \(result.totalParts, privacy: .public) parts paid, \(result.unknownParts, privacy: .public) unknown, \(spent, privacy: .public) sats recorded"
        )
        status = boostRetryText(result: result.counts, language: appLanguage)
        // ADR 0047 §The signals item 5: the result of a retry is the next result of the mark.
        if entry.kind == .auto {
            objectWillChange.send()
            heartMark.record(
                failed: boostResultFailed(result: result.counts), boostedPlayId: nil,
                currentPlayId: currentPlay == nil ? nil : heartPlayID(onDemand: true)
            )
        }
        return boostEntryHasRetryableParts(entry: updatedEntry)
    }

    /// The name of a skip reason for the log. It contains no title and no key.
    private static func reasonName(_ reason: BoostSkipReason) -> String {
        switch reason {
        case .disabled: "disabled"
        case .noTrack: "noTrack"
        case .noPayload: "noPayload"
        case .alreadyPaid: "alreadyPaid"
        case .outOfScope: "outOfScope"
        case .songPaidToday: "songPaidToday"
        case .tooShort: "tooShort"
        case .overDailyLimit: "overDailyLimit"
        case .nothingToPay: "nothingToPay"
        case .never: "never"
        }
    }
}
#endif
