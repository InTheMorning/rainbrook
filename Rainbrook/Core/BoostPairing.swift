import Foundation

/// Pairs a completed relay track with its live value payload.
/// ADR 0036 §The pairing and ADR 0026 name the rules this type enforces.
public struct BoostPairing: Equatable, Sendable {
    /// The highest number of payloads that the list keeps.
    public static let capacity = 8

    /// The payloads, newest first. The list holds a maximum of `capacity` payloads.
    /// No two payloads share a blockGuid.
    private var payloads: [LiveValuePayload] = []

    /// The payloads whose audio does not play yet, in the sequence of arrival.
    private var waiting: [WaitingPayload] = []

    /// The blockGuid of the newest payload whose audio plays, or nil.
    private var heardNewest: String?

    /// True when the newest payload whose audio plays is the dead block.
    /// It does not depend on the list of payloads, so the capacity of that list cannot change it.
    private var heardIsDeadBlock = false

    /// A payload that waits for its audio. ADR 0036 §Manual boost.
    private struct WaitingPayload: Equatable, Sendable {
        let blockGuid: String
        let isDeadBlock: Bool
        let audioAt: Double
    }

    public init() {}

    /// Adds a payload as the newest. A payload with an equal blockGuid replaces the older one.
    /// `audioAt` is the monotonic time in seconds when the audio of the payload plays. With nil, it plays now.
    /// ADR 0036 §Manual boost: a repeat of the last payload keeps its place. A payload after a different payload is a
    /// new occurrence, also with the same blockGuid, as at the next jingle or in a replay after a snapshot.
    public mutating func receive(_ payload: LiveValuePayload, audioAt: Double? = nil) {
        payloads.removeAll { $0.blockGuid == payload.blockGuid }
        payloads.insert(payload, at: 0)
        if payloads.count > Self.capacity {
            payloads.removeLast(payloads.count - Self.capacity)
        }

        guard let audioAt else {
            waiting.removeAll()
            heardNewest = payload.blockGuid
            heardIsDeadBlock = payload.isDeadBlock
            return
        }
        let last = waiting.last?.blockGuid ?? heardNewest
        if last == payload.blockGuid {
            return
        }
        waiting.append(WaitingPayload(blockGuid: payload.blockGuid, isDeadBlock: payload.isDeadBlock, audioAt: audioAt))
    }

    /// The audio of each waiting payload with a time at or before `now` plays.
    /// The audio plays in the sequence of arrival. So when a payload plays, each earlier payload played before it,
    /// also when its own time is later. The newest of them becomes the heard payload.
    public mutating func hear(at now: Double) {
        guard let last = waiting.lastIndex(where: { $0.audioAt <= now }) else { return }
        heardNewest = waiting[last].blockGuid
        heardIsDeadBlock = waiting[last].isDeadBlock
        waiting.removeSubrange(...last)
    }

    /// The earliest time when the audio of a waiting payload plays, or nil.
    public var nextAudioTime: Double? {
        waiting.map(\.audioAt).min()
    }

    /// ADR 0036 §Manual boost: true while the newest payload that the listener hears is the dead block.
    /// Then a jingle or the time between songs plays.
    public var deadBlockIsHeard: Bool {
        heardIsDeadBlock
    }

    /// ADR 0036 §Manual boost: the payload of a manual boost for the track, or nil.
    /// It is nil while the value block of the track ended, and while the listener hears the dead block.
    /// The auto-boost does not use this function, so the auto-boost of the song that ended stays.
    public func manualPayload(for track: TrackDisplay, valueEnded: Bool) -> LiveValuePayload? {
        guard !valueEnded, !deadBlockIsHeard else { return nil }
        return payload(for: track)
    }

    /// Removes all stored payloads.
    public mutating func clear() {
        payloads.removeAll()
        waiting.removeAll()
        heardNewest = nil
        heardIsDeadBlock = false
    }

    /// The payload to pay for this relay track, or nil.
    /// ADR 0036 §The pairing and ADR 0026 name the rules.
    public func payload(for track: TrackDisplay) -> LiveValuePayload? {
        if let value = track.value {
            guard let match = payloads.first(where: { $0.blockGuid == value.blockGuid }),
                  match.isPayable else {
                return nil
            }
            return match
        }

        // ADR 0026 §The title pairing: the key of the track first, then its title.
        // The key is the song line, or "artist - title" (IcySync.key).
        for text in [IcySync.key(of: track), IcySync.normalize(track.title)] {
            if let match = payloads.first(where: { $0.isPayable && IcySync.normalize($0.title) == text }) {
                return match
            }
        }
        return nil
    }
}
