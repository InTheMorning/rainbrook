import Foundation
import MusicIndexFFI

/// One source of a trial for the player.
public struct TrialSource: Equatable, Sendable {
    public let url: URL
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

    /// Gives the source of a `Try` action. A URL that Foundation cannot read is a failed source.
    private static func next(_ action: SourceAction, in trial: SourceTrial) -> TrialSource? {
        var action = action
        while case .`try`(let candidate, let source, let text, _, let seconds) = action {
            if let url = URL(string: text) {
                return TrialSource(url: url, noAudioSeconds: Int(seconds), isFirst: candidate == 0 && source == 0)
            }
            action = trial.step(input: .failed(failure: .transport))
        }
        return nil
    }
}

extension Array where Element == MediaCandidate {
    /// The first source of the first candidate. The crate gives the same URL in the audio URL field of a record.
    public var firstSource: String? { first?.sources.first }
}
