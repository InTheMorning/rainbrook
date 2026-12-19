import Foundation
import MusicIndexFFI

/// musicindex ADR 0150 R-SOURCEORDER-1 to R-SOURCEORDER-3: the crate gives the media sources of a track in order, and
/// `SourceTrial` gives the next source after a failure. The app has no choice rule of its own.
public enum TrackSources {
    /// Gives the candidates of a track for its trial.
    ///
    /// The queue item has one audio URL at this time. The crate will give the candidates on the record
    /// (R-SOURCEORDER-3 item 4), and this function then gives them. Until then the URL is the enclosure, with no media
    /// type. The function gives no list of playable types, because the crate at `495cf01` removes a candidate with no
    /// type when it gets a list.
    public static func candidates(audioURL: String) -> [MediaCandidate] {
        mediaCandidates(
            item: ItemMedia(enclosure: MediaEnclosureInput(url: audioURL, mimeType: nil), alternates: []),
            playableTypes: nil
        )
    }

    /// Starts a trial and gives the first source and its time limit for the first audio in seconds, or nil when the
    /// item has no source.
    public static func start(_ trial: SourceTrial) -> (url: URL, noAudioSeconds: Int)? {
        next(trial.step(input: .start), in: trial)
    }

    /// Gives the next source after a failure, or nil when the last source failed (R-SOURCEORDER-2).
    public static func failed(_ failure: SourceFailure, in trial: SourceTrial) -> (url: URL, noAudioSeconds: Int)? {
        next(trial.step(input: .failed(failure: failure)), in: trial)
    }

    /// Gives the source of a `Try` action. A URL that Foundation cannot read is a failed source.
    private static func next(_ action: SourceAction, in trial: SourceTrial) -> (url: URL, noAudioSeconds: Int)? {
        var action = action
        while case .`try`(_, _, let text, _, let seconds) = action {
            if let url = URL(string: text) { return (url, Int(seconds)) }
            action = trial.step(input: .failed(failure: .transport))
        }
        return nil
    }
}
