import Foundation

/// ADR 0047 §Auto-boost of an on-demand item items 1, 3 and 6 to 9.
public struct OnDemandPlays: Sendable {
    public struct Play: Equatable, Sendable {
        public let id: UUID
        public let itemID: UUID
        public var audio: PlayedAudio
    }

    public struct Moment: Equatable, Sendable {
        public let playID: UUID
        public let itemID: UUID
        public let playedSeconds: Double
        public let durationSeconds: Double?
    }

    public private(set) var current: Play?

    public init() {}

    @discardableResult
    public mutating func start(itemID: UUID, durationSeconds: Double?, at position: Double) -> Moment? {
        if current?.itemID == itemID {
            current?.audio.resume(at: position)
            return nil
        }
        let moment = leave(ended: false)
        var audio = PlayedAudio(itemID: itemID, durationSeconds: durationSeconds)
        audio.resume(at: position)
        current = Play(id: UUID(), itemID: itemID, audio: audio)
        return moment
    }

    public mutating func played(to position: Double) {
        current?.audio.played(to: position)
    }

    public mutating func pause() {
        current?.audio.pause()
    }

    public mutating func seek(to position: Double) {
        current?.audio.seek(to: position)
    }

    public mutating func leave(ended: Bool) -> Moment? {
        guard var play = current else { return nil }
        if ended { play.audio.ended() }
        current = nil
        return Moment(
            playID: play.id, itemID: play.itemID, playedSeconds: play.audio.playedSeconds,
            durationSeconds: play.audio.durationSeconds
        )
    }
}
