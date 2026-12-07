import Foundation
import MusicIndexFFI

/// Display lines from a relay or ICY track.
public struct TrackLines: Equatable, Sendable {
    /// The default title.
    public static let defaultTitle = "Rainbrook"
    /// The default Now Playing artist.
    public static let defaultNowPlayingArtist = "Live radio"

    /// The track title.
    public let title: String
    /// The track artist.
    public let artist: String?
    /// The track artwork.
    public let artwork: RelayArtwork?
    /// The track album. ADR 0019: it comes only from the relay track.
    public let album: String?
    /// ADR 0031 rule 3: the publication day. It comes only from the relay track.
    public let date: RelayPublicationDay?

    /// The accessibility label of the date line (ADR 0031 rule 8, musicindex glossary row "Publication date").
    public static let dateAccessibilityName = "Publication date"

    /// Initialize display lines.
    public init(
        title: String, artist: String?, artwork: RelayArtwork?, album: String? = nil,
        date: RelayPublicationDay? = nil
    ) {
        self.title = title
        self.artist = artist
        self.artwork = artwork
        self.album = album
        self.date = date
    }

    /// ADR 0031 rules 6 and 7: the text of the date line, or nil when the track has no date.
    public func dateText(locale: Locale = .current) -> String? {
        date?.shownText(locale: locale)
    }

    /// ADR 0031 rule 8: the accessibility label of the date line, or nil when the track has no date.
    public func dateAccessibilityLabel(locale: Locale = .current) -> String? {
        dateText(locale: locale).map { "\(Self.dateAccessibilityName), \($0)" }
    }

    /// Select a track to display.
    /// A relay track has priority. Otherwise, the ICY track. Otherwise, the default lines.
    public static func select(relay: RelayTrackDisplay?, icy: IcyTrack?) -> TrackLines {
        if let relayTrack = relay {
            // Use relay track. Empty title gives default. Empty artist gives nil.
            // ADR 0019: give the line the album of the relay track as it stands.
            let title = relayTrack.title.isEmpty ? defaultTitle : relayTrack.title
            let artist = relayTrack.artist.isEmpty ? nil : relayTrack.artist
            return TrackLines(
                title: title, artist: artist, artwork: relayTrack.artwork, album: relayTrack.album,
                date: relayTrack.pubDate
            )
        } else if let icyTrack = icy {
            // Use ICY track with no artwork and no album. ADR 0019: the ICY title has no album.
            return TrackLines(title: icyTrack.title, artist: icyTrack.artist, artwork: nil, album: nil)
        } else {
            // Use default lines.
            return TrackLines(title: defaultTitle, artist: nil, artwork: nil, album: nil)
        }
    }

    /// The artist text for Now Playing.
    /// Returns the artist, or "Live radio" when the artist is nil.
    public var nowPlayingArtist: String {
        artist ?? Self.defaultNowPlayingArtist
    }
}

extension RelayPublicationDay {
    /// ADR 0031 rule 7: the medium date style of `locale`, in the Gregorian calendar in UTC.
    /// The shown day is thus the same in each time zone, for example "Nov 12, 2026".
    /// The text stays in the app, because it uses the locale. The binding gives the day.
    public func shownText(locale: Locale = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        let utc = TimeZone(identifier: "UTC")!
        calendar.timeZone = utc
        let components = DateComponents(year: Int(year), month: Int(month), day: Int(day))
        let date = calendar.date(from: components)!
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = utc
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
