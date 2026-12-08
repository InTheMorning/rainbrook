import MusicIndexFFI

public enum PrivateFeedText {
    public static let rowMark = "Private"
    public static let alertTitle = "Rainbrook cannot add this feed"
    public static let noMedium = "This feed does not say what kind of feed it is. Ask its publisher to add a podcast:medium tag."
    public static let noAudioEnclosure = "This feed has no audio to play."
    public static let unreadable = "This address does not give a feed that Rainbrook can read. Make sure that you copied the feed URL, not the web page."
    public static let network = "Rainbrook cannot reach this address. Check the network connection and try again."
    public static let addAction = "Add Feed by URL…"
    public static let sheetTitle = "Add Feed by URL"
    public static let urlLabel = "Feed URL"
    public static let add = "Add"
    public static let copyURL = "Copy RSS URL"

    public struct Row: Equatable, Sendable {
        public let title: String
        public let secondLine: String
        public let isPrivate: Bool
        public var mark: String? { isPrivate ? PrivateFeedText.rowMark : nil }
    }

    public static func row(_ release: LibraryRelease) -> Row {
        let credit = release.isPrivate
            ? releaseCreditLine(medium: release.medium, releaseArtist: release.artist.isEmpty ? nil : release.artist,
                                releaseArtistSource: nil)?.text
            : release.artist
        return Row(title: release.title, secondLine: [release.typeWord, credit ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · "), isPrivate: release.isPrivate)
    }

    public static func row(_ track: LibraryTrack) -> Row {
        let credit = trackCreditLine(medium: track.medium, trackArtist: track.artist.isEmpty ? nil : track.artist)?.text
        let secondLine = track.isPrivate
            ? [credit, track.releaseTitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            : "\(track.artist) · \(track.releaseTitle)"
        return Row(title: track.title, secondLine: secondLine, isPrivate: track.isPrivate)
    }
}
