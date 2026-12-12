import Foundation
import MusicIndexFFI

/// ADR 0012 §The trigger: decides when the listener heard a track from its start to its end.
/// ADR 0047 §The switch back: tells a real switch back from a reconnect repeat by the block.
/// ADR 0047 §The minimum play time: gives the play time of the completed candidate.
/// ADR 0024 §The chapter change: a new chapter state of the present text completes the candidate.
///
/// The inputs are the ICY texts of the session, the relay track of each text, and the end of
/// the session. The trigger has no clock of its own. The caller gives the time of each text, on
/// a monotonic clock. The trigger compares texts after `icyNormalize(text:)` of the binding.
public struct BoostTrigger: Equatable, Sendable {
    /// A candidate that reached its end.
    public struct Completed: Equatable, Sendable {
        /// The ICY text of the completed candidate, as received.
        public let icyText: String
        /// The newest relay track that ICY sync selected while the track played, or nil.
        public let track: RelayTrackDisplay?
        /// The seconds from the ICY text of the candidate to the ICY text that completed it.
        public let playedSeconds: Double
        /// The value of `stationsAndLiveItems` when the candidate started.
        public let inScope: Bool

        public init(icyText: String, track: RelayTrackDisplay?, playedSeconds: Double, inScope: Bool = true) {
            self.icyText = icyText
            self.track = track
            self.playedSeconds = playedSeconds
            self.inScope = inScope
        }
    }

    /// The candidate that runs, for the heart of ADR 0047 §The signals.
    public struct Running: Equatable, Sendable {
        /// Identifies the candidate for the mark of a failed result (§The signals item 5).
        public let id: UUID
        /// The newest relay track that ICY sync selected for the candidate, or nil.
        public let track: RelayTrackDisplay?
        /// The time of the ICY text that started the candidate, on the clock of the caller.
        public let startTime: Double
        /// The value of `stationsAndLiveItems` when the candidate started.
        public let inScope: Bool

        /// The play time at `time`, on the same clock as `startTime`.
        public func playedSeconds(at time: Double) -> Double { max(0, time - startTime) }
    }

    /// Holds the ICY text of a candidate, its newest selected relay track, and its start time.
    private struct Candidate: Equatable, Sendable {
        let icyText: String
        var track: RelayTrackDisplay?
        let startTime: Double
        let inScope: Bool
        var id = UUID()
    }

    /// The ICY text that plays, as received, or nil before the first text of the session.
    private var presentIcyText: String?
    /// True after the first ICY text of the session.
    private var hasPresentText = false
    /// The normalized text that plays, or nil before the first text of the session.
    private var presentText: String?
    /// The normalized text before `presentText`, or nil.
    private var previousText: String?
    /// The block of the newest selected track for `presentText`, or nil.
    private var presentBlock: String?
    /// The block of the newest selected track for `previousText`, or nil.
    private var previousBlock: String?
    /// The normalized song line of the track that gave `presentBlock`, or nil (ADR 0024).
    private var presentSongLine: String?
    /// The normalized song line of the track that gave `previousBlock`, or nil (ADR 0024).
    private var previousSongLine: String?
    /// The candidate that runs, or nil.
    private var candidate: Candidate?
    /// ADR 0047 §Where auto-boost applies, ADR 0038 rule 11: the station scope switch.
    public var stationsAndLiveItems = true

    public init() {}

    /// The candidate that runs, or nil. The first text of a session, an empty text and an empty song key start none.
    public var running: Running? {
        candidate.map { Running(id: $0.id, track: $0.track, startTime: $0.startTime, inScope: $0.inScope) }
    }

    /// Gives a completed candidate, or nil.
    /// `track` is the relay track that ICY sync selects for `text`, or nil.
    /// `time` is seconds on a monotonic clock. The caller gives it.
    public mutating func receiveIcyText(_ text: String, track: RelayTrackDisplay?, at time: Double) -> Completed? {
        let normalized = icyNormalize(text: text)
        let block = track?.value?.blockGuid

        // The first ICY text of a session starts no candidate. It becomes the current text.
        guard hasPresentText else {
            hasPresentText = true
            presentIcyText = text
            presentText = normalized
            previousText = nil
            presentBlock = block
            previousBlock = nil
            presentSongLine = Self.songLine(of: track)
            previousSongLine = nil
            candidate = nil
            return nil
        }

        // A text equal to the current text changes nothing.
        guard normalized != presentText else {
            return nil
        }

        if let runningCandidate = candidate, normalized == previousText {
            // A change back to the text before the running candidate (ADR 0047 §The switch back).
            if let earlierBlock = previousBlock, let newBlock = block, earlierBlock != newBlock {
                // Both blocks are known and different: a real switch back, not a reconnect
                // repeat. Complete the candidate with its play time. The texts and the blocks
                // shift as for a new text. A new candidate starts for the text that plays now.
                let completed = Completed(
                    icyText: runningCandidate.icyText,
                    track: runningCandidate.track,
                    playedSeconds: time - runningCandidate.startTime,
                    inScope: runningCandidate.inScope
                )
                previousText = presentText
                previousBlock = presentBlock
                previousSongLine = presentSongLine
                presentIcyText = text
                presentText = normalized
                presentBlock = newBlock
                presentSongLine = Self.songLine(of: track)
                // ADR 0047 §The trigger item 2: an empty text starts no candidate, also after a switch back.
                candidate = normalized.isEmpty ? nil : Candidate(
                    icyText: text, track: track, startTime: time, inScope: stationsAndLiveItems
                )
                return completed
            }
            // One or both blocks are not known, or they are equal: the reconnect repeat
            // (ADR 0010). Drop the candidate. The two texts and the two blocks change places.
            previousText = presentText
            presentIcyText = text
            presentText = normalized
            swap(&previousBlock, &presentBlock)
            swap(&previousSongLine, &presentSongLine)
            candidate = nil
            return nil
        }

        // A text that is not T and not P completes the candidate, if one runs. An empty
        // text also completes it. The next candidate then starts for the new text, if
        // it is non-empty.
        let completed = candidate.map {
            Completed(
                icyText: $0.icyText, track: $0.track, playedSeconds: time - $0.startTime, inScope: $0.inScope
            )
        }
        previousText = presentText
        previousBlock = presentBlock
        previousSongLine = presentSongLine
        presentIcyText = text
        presentText = normalized
        presentBlock = block
        presentSongLine = Self.songLine(of: track)
        candidate = normalized.isEmpty ? nil : Candidate(
            icyText: text, track: track, startTime: time, inScope: stationsAndLiveItems
        )
        return completed
    }

    /// The relay track that ICY sync selects now. Nil is a valid input and keeps the last non-nil track.
    /// A track with a block sets the block of the present text (ADR 0047 §The switch back).
    /// Gives a completed candidate at a chapter change, or nil (ADR 0024 §The chapter change).
    /// `time` is seconds on a monotonic clock. The caller gives it.
    @discardableResult
    public mutating func selectedTrack(_ track: RelayTrackDisplay?, at time: Double) -> Completed? {
        guard let track else {
            return nil
        }
        var completed: Completed?
        if let block = track.value?.blockGuid {
            let songLine = Self.songLine(of: track)
            if isChapterChange(block: block, songLine: songLine), let icyText = presentIcyText {
                // The listener heard the earlier chapter to its end, and hears this chapter from its start.
                completed = candidate.map {
                    Completed(
                        icyText: $0.icyText, track: $0.track, playedSeconds: time - $0.startTime, inScope: $0.inScope
                    )
                }
                candidate = Candidate(
                    icyText: icyText, track: track, startTime: time, inScope: stationsAndLiveItems
                )
            }
            presentBlock = block
            presentSongLine = songLine
        }
        candidate?.track = track
        return completed
    }

    /// True when a track with a known block is a new chapter state of the present text: the track and
    /// the earlier selected track have the same song line, and their blocks are different (ADR 0024).
    private func isChapterChange(block: String, songLine: String?) -> Bool {
        guard let songLine, let presentText, !presentText.isEmpty,
              let presentBlock, presentBlock != block else {
            return false
        }
        return songLine == presentSongLine
    }

    /// The normalized song line of a track with a known block, or nil.
    private static func songLine(of track: RelayTrackDisplay?) -> String? {
        guard track?.value?.blockGuid != nil, let line = track?.songLine else {
            return nil
        }
        return icyNormalize(text: line)
    }

    /// Stop, a playback error or a change of the live value address. Drops the candidate,
    /// clears the blocks, and starts a new session.
    public mutating func endSession() {
        hasPresentText = false
        presentIcyText = nil
        presentText = nil
        previousText = nil
        presentBlock = nil
        previousBlock = nil
        presentSongLine = nil
        previousSongLine = nil
        candidate = nil
    }
}
