import MusicIndexFFI
/// ADR 0022 §The playback log: one log line for each ICY text that is not a repeat.
public struct IcyLogLine {
    private var lastText: String?
    private var lastPlayID: String?

    public init() {}

    /// Gives nil when the text and the segment play ID equal the last values.
    public mutating func line(for icy: IcyText) -> String? {
        let playID = icy.segmentFrame?.playId
        guard icy.text != lastText || playID != lastPlayID else { return nil }
        lastText = icy.text
        lastPlayID = playID
        if icy.segmentFrame != nil {
            return "ICY: \(icy.text), segment \(playID ?? "null")"
        }
        return "ICY: \(icy.text)"
    }
}
