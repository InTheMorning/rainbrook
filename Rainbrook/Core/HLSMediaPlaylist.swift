import Foundation

/// ADR 0035 §The HLS window item 2: reads a media playlist.
public enum HLSMediaPlaylist {
    /// Gives the whole-number target duration, or nil when the playlist has no valid tag.
    public static func targetDuration(in text: String) -> Int? {
        let lines = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard lines.first == "#EXTM3U" else { return nil }
        for line in lines where line.hasPrefix("#EXT-X-TARGETDURATION:") {
            let value = line.dropFirst("#EXT-X-TARGETDURATION:".count)
            guard let duration = Int(value), duration > 0 else { return nil }
            return duration
        }
        return nil
    }
}
