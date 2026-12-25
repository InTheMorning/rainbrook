import Foundation
import MusicIndexFFI

/// One source of a trial for the player.
public struct TrialSource: Equatable, Sendable {
    public let url: URL
    public let urlText: String
    public let candidateIndex: UInt32
    /// The time limit for the first audio in seconds.
    public let noAudioSeconds: Int
    /// The source is the first source of the first candidate.
    public let isFirst: Bool
}

/// musicindex ADR 0150 R-SOURCEORDER-1 to R-SOURCEORDER-3: the crate gives the media candidates of an item in order on
/// each record, and `SourceTrial` gives the next source after a failure. The app has no choice rule of its own.
public enum TrackSources {
    /// Gives the candidates of one URL with no media type, for a source that has no record.
    public static func candidates(audioURL: String) -> [MediaCandidate] {
        mediaCandidates(
            item: ItemMedia(enclosure: MediaEnclosureInput(url: audioURL, mimeType: nil), alternates: []),
            playableTypes: nil
        )
    }

    /// musicindex ADR 0150 R-SOURCEORDER-3 item 5: the MIME types that AVPlayer plays on iOS. The list has no
    /// `audio/*` entry, because AVPlayer does not play Ogg, Opus in Ogg or WebM.
    public static let playableTypes: [String] = [
        "audio/mpeg", "audio/mp3", "audio/mpeg3", "audio/x-mpeg", "audio/x-mp3",
        "audio/mp4", "audio/m4a", "audio/x-m4a", "video/mp4", "video/quicktime",
        "audio/aac", "audio/aacp", "audio/x-aac", "audio/x-hx-aac-adts",
        "audio/wav", "audio/wave", "audio/x-wav", "audio/aiff", "audio/x-aiff",
        "audio/flac", "audio/x-flac", "audio/x-caf",
        "application/vnd.apple.mpegurl", "application/x-mpegurl", "audio/mpegurl", "audio/x-mpegurl",
    ]

    /// Keeps the candidates that the app can play, in the same sequence. The crate keeps a candidate with no type in
    /// its position (R-SOURCEORDER-1 item 3).
    public static func playable(_ candidates: [MediaCandidate]) -> [MediaCandidate] {
        filterCandidates(candidates: candidates, playableTypes: playableTypes)
    }

    /// Starts a trial and gives the first source, or nil when the item has no source.
    public static func start(_ trial: SourceTrial) -> TrialSource? {
        next(trial.step(input: .start), in: trial)
    }

    /// Gives the next source after a failure. It gives nil when the last source failed (R-SOURCEORDER-2), or after the
    /// first audio, when the trial keeps the source until the recovery ends (item 4).
    public static func failed(_ failure: SourceFailure, in trial: SourceTrial) -> TrialSource? {
        next(trial.step(input: .failed(failure: failure)), in: trial)
    }

    /// Gives the next source when the recovery after the first audio ends with no playback. It gives nil after the
    /// last source, and before the first audio (R-SOURCEORDER-2 item 4).
    public static func recoveryEnded(in trial: SourceTrial) -> TrialSource? {
        next(trial.step(input: .recoveryEnded), in: trial)
    }

    /// Starts the current source again, for a different quality (musicindex ADR 0165 R-SELECT-7).
    public static func same(in trial: SourceTrial) -> TrialSource? {
        next(trial.step(input: .trySameSource), in: trial)
    }

    /// Gives the source of a `Try` action. A URL that Foundation cannot read is a failed source.
    private static func next(_ action: SourceAction, in trial: SourceTrial) -> TrialSource? {
        var action = action
        while case .`try`(let candidate, let source, let text, _, let seconds, _) = action {
            if let url = URL(string: text) {
                return TrialSource(url: url, urlText: text, candidateIndex: candidate,
                                   noAudioSeconds: Int(seconds), isFirst: candidate == 0 && source == 0)
            }
            action = trial.step(input: .failed(failure: .transport))
        }
        return nil
    }
}

public struct PlayerSources {
    private var item: SelectionItem?
    private var candidates: [MediaCandidate] = []
    private var versions: [MediaCandidate] = []
    private var trackMedia: (playID: String, media: TrackMedia)?
    public private(set) var currentURL: String?
    public private(set) var versionPosition: Double?
    /// The position of the main recording while a version plays (musicindex ADR 0165 R-SELECT-3 item 2).
    private var keptPosition: Double?
    /// The entry that the listener selected. It is nil after a failure gives a different candidate.
    private var selected: SourceEntry?
    public var hasSelection: Bool { selected != nil }
    /// The selected quality of this play. A track has none (musicindex ADR 0165 R-SELECT-7).
    private var quality: Quality?
    /// The variants of the source that plays.
    private var variants: [HlsVariant] = []

    public init() {}

    /// `storedBandwidth` comes from the record of a typed station. `usualMaximum` comes from ADR 0020 §Stream quality.
    public mutating func begin(
        item: SelectionItem, candidates: [MediaCandidate], versions: [MediaCandidate],
        storedBandwidth: Int64? = nil, usualMaximum: Int64? = nil
    ) {
        self.item = item
        quality = newQuality(item: item, storedBandwidth: storedBandwidth, usualMaximum: usualMaximum)
        variants = []
        self.candidates = TrackSources.playable(candidates)
        self.versions = versions
        currentURL = nil
        versionPosition = nil
        keptPosition = nil
        selected = nil
    }

    public mutating func end() {
        item = nil
        quality = nil
        variants = []
        currentURL = nil
        versionPosition = nil
        keptPosition = nil
        selected = nil
    }

    @discardableResult
    public mutating func receive(_ media: TrackMedia, playID: String, currentPlayID: String?) -> Bool {
        guard playID == currentPlayID else { return false }
        trackMedia = (playID, media)
        return true
    }

    public func selection(playID: String?, language: String) -> SourceSelection? {
        guard let item else { return nil }
        let media = media(playID: playID)
        let hasMedia = media.map { !$0.candidates.isEmpty || !$0.versions.isEmpty } ?? false
        return sourceSelection(
            item: item, candidates: formats(playID: playID),
            versions: hasMedia ? media?.versions ?? [] : versions,
            playableTypes: TrackSources.playableTypes, currentUrl: currentURL, language: language,
            quality: quality.map { QualityMenu(state: $0, variants: variants) }
        )
    }

    /// Gives what the player plays for a source of a station or a live item, or nil to play the URL as it is. Call it
    /// one time for each start of a source, also with no variants.
    public mutating func playback(masterURL: String, variants: [HlsVariant]) -> HlsPlayback? {
        self.variants = variants
        return quality?.playback(masterUrl: masterURL, variants: variants)
    }

    /// Selects an entry of the group **Quality**. It gives the same source again, and the event that stores the
    /// bandwidth of a typed station. After a stored variant failed, **Usual quality** is current and the station still
    /// has the bandwidth. A selection of that entry gives the event and no source, so the sound continues.
    public func selectQuality(
        _ entry: QualityEntry, in trial: SourceTrial, stationID: String?
    ) -> (source: TrialSource?, stationEvent: StationEvent?)? {
        guard let quality else { return nil }
        let event: StationEvent? = item == .typedStation
            ? stationID.map { .selectQuality(id: $0, bandwidth: entry.variant?.bandwidth) }
            : nil
        if entry.isCurrent {
            return entry.variant == nil && event != nil ? (nil, event) : nil
        }
        guard let source = TrackSources.same(in: trial) else { return nil }
        quality.select(variant: entry.variant)
        return (source, event)
    }

    /// After a selected variant fails, the usual quality of the same source is next (musicindex ADR 0165 R-SELECT-7
    /// item 8). Else the trial gives the next source.
    public func failed(_ failure: SourceFailure, in trial: SourceTrial) -> TrialSource? {
        quality?.failed() == true ? TrackSources.same(in: trial) : TrackSources.failed(failure, in: trial)
    }

    /// The same rule for the end of a recovery after the first audio.
    public func recoveryEnded(in trial: SourceTrial) -> TrialSource? {
        quality?.failed() == true ? TrackSources.same(in: trial) : TrackSources.recoveryEnded(in: trial)
    }

    private func media(playID: String?) -> TrackMedia? {
        item == .track && trackMedia?.playID == playID ? trackMedia?.media : nil
    }

    /// The candidates of the track read, or else the candidates of the stored item.
    private func formats(playID: String?) -> [MediaCandidate] {
        media(playID: playID).flatMap { $0.candidates.isEmpty ? nil : TrackSources.playable($0.candidates) } ?? candidates
    }

    public func usualTrial() -> SourceTrial {
        SourceTrial(candidates: candidates)
    }

    public mutating func select(
        _ entry: SourceEntry, playID: String?, position: Double, stationID: String? = nil
    ) -> (trial: SourceTrial, first: TrialSource, start: Double?, stationEvent: StationEvent?)? {
        guard let item, !entry.isCurrent else { return nil }
        guard let (trial, first) = trial(of: entry, playID: playID) else { return nil }
        let next = selectionStart(item: item, group: entry.group, position: position, keptPosition: keptPosition)
        keptPosition = next.keptPosition
        versionPosition = entry.group == .version ? next.start : nil
        selected = entry
        quality?.sourceChanged()
        variants = []
        let stationEvent: StationEvent? = item == .typedStation
            ? stationID.map { .selectStream(id: $0, candidate: entry.candidate) }
            : nil
        return (trial, first, next.start, stationEvent)
    }

    /// A new trial of the selected entry, for a play that continues after its item is lost.
    public func selectedTrial(playID: String?) -> (trial: SourceTrial, first: TrialSource)? {
        selected.flatMap { trial(of: $0, playID: playID) }
    }

    private func trial(of entry: SourceEntry, playID: String?) -> (trial: SourceTrial, first: TrialSource)? {
        let trial = SourceTrial(candidates: selectedCandidates(candidates: formats(playID: playID), selected: entry.candidate))
        return TrackSources.start(trial).map { (trial, $0) }
    }

    public mutating func started(_ source: TrialSource?) {
        currentURL = source?.urlText
        if let source, source.candidateIndex > 0 {
            versionPosition = nil
            keptPosition = nil
            selected = nil
        }
    }

    public mutating func keepVersionPosition(_ position: Double) {
        if versionPosition != nil { versionPosition = position }
    }

    public func resumePosition(storedPosition: Double) -> Double {
        versionPosition ?? storedPosition
    }
}

extension Array where Element == MediaCandidate {
    /// The first source of the first candidate. The crate gives the same URL in the audio URL field of a record.
    public var firstSource: String? { first?.sources.first }
}
