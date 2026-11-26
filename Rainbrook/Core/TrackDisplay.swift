import Foundation

/// A track to display with metadata and artwork.
public struct TrackDisplay: Equatable, Sendable {
    public enum Artwork: Equatable, Sendable {
        case relay(sha256: String, mime: String)
        case url(URL)
    }

    public enum DecodeError: Error, Equatable {
        case invalid
    }

    /// Names the live value payload for this track. ADR 0012 §The pairing names its use.
    public struct ValueIdentity: Equatable, Sendable {
        public let eventGuid: String
        public let blockGuid: String

        public init(eventGuid: String, blockGuid: String) {
            self.eventGuid = eventGuid
            self.blockGuid = blockGuid
        }
    }

    /// ADR 0031 rule 2: one funding link of the track (relay key `funding`).
    public struct SupportLink: Equatable, Sendable {
        public let url: URL
        /// Nil when the entry has no label text.
        public let label: String?

        public init(url: URL, label: String? = nil) {
            self.url = url
            self.label = label
        }

        /// ADR 0031 rule 15: the label, or the host name when there is no label.
        public var shownText: String {
            label ?? url.host ?? url.absoluteString
        }

        /// ADR 0031 rule 2: an `http` or `https` URL with a host gives a link. Each other entry gives nil.
        static func decode(_ entry: Any) -> SupportLink? {
            guard let dict = entry as? [String: Any],
                  let urlString = dict["url"] as? String,
                  let url = URL(string: urlString),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = url.host, !host.isEmpty else {
                return nil
            }
            var label: String?
            if let text = dict["label"] as? String, !text.isEmpty {
                label = text
            }
            return SupportLink(url: url, label: label)
        }
    }

    /// ADR 0031 rule 1: the publication day of an episode (relay key `pubDate`). A calendar day with no time.
    public struct PublicationDay: Equatable, Sendable {
        public let year: Int
        public let month: Int
        public let day: Int

        /// Gives nil when the day does not exist in the Gregorian calendar.
        public init?(year: Int, month: Int, day: Int) {
            guard (1...9999).contains(year), (1...12).contains(month), day >= 1,
                  day <= Self.dayCount(year: year, month: month) else {
                return nil
            }
            self.year = year
            self.month = month
            self.day = day
        }

        /// ADR 0031 rule 1: only the form `YYYY-MM-DD` gives a day.
        public init?(text: String) {
            let parts = text.split(separator: "-", omittingEmptySubsequences: false)
            guard text.count == 10, parts.count == 3,
                  parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
                  parts.allSatisfy({ $0.allSatisfy { ("0"..."9").contains($0) } }),
                  let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else {
                return nil
            }
            self.init(year: year, month: month, day: day)
        }

        /// ADR 0031 rule 7: the medium date style of `locale`, in the Gregorian calendar in UTC.
        /// The shown day is thus the same in each time zone, for example "Nov 12, 2026".
        public func shownText(locale: Locale = .current) -> String {
            var calendar = Calendar(identifier: .gregorian)
            let utc = TimeZone(identifier: "UTC")!
            calendar.timeZone = utc
            let date = calendar.date(from: DateComponents(year: year, month: month, day: day))!
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = utc
            formatter.locale = locale
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            return formatter.string(from: date)
        }

        private static func dayCount(year: Int, month: Int) -> Int {
            switch month {
            case 2:
                let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
                return leap ? 29 : 28
            case 4, 6, 9, 11:
                return 30
            default:
                return 31
            }
        }
    }

    public let artist: String
    public let title: String
    public let artwork: Artwork?
    public let value: ValueIdentity?
    /// ADR 0019: the optional album. Nil when the publisher sends no album.
    public let album: String?
    /// ADR 0024: the ICY `StreamTitle` line of this state (relay key `songLine`). Nil when the relay sends none.
    public let songLine: String?
    /// ADR 0030: the identity of the played segment (relay key `playId`). Nil when the relay sends none.
    public let playId: String?
    /// ADR 0031: the funding links of the track, at most 3. Empty when the relay sends none.
    public let funding: [SupportLink]
    /// ADR 0031: the publication day of an episode. Nil when the relay sends none.
    public let pubDate: PublicationDay?

    public init(
        artist: String, title: String, artwork: Artwork?, value: ValueIdentity? = nil, album: String? = nil,
        songLine: String? = nil, playId: String? = nil, funding: [SupportLink] = [],
        pubDate: PublicationDay? = nil
    ) {
        self.artist = artist
        self.title = title
        self.artwork = artwork
        self.value = value
        self.album = album
        self.songLine = songLine
        self.playId = playId
        self.funding = funding
        self.pubDate = pubDate
    }

    /// Decodes a relay display state. Gives nil for {"track": null}.
    public static func decode(_ data: Data) throws -> TrackDisplay? {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let dict = json as? [String: Any] else {
            throw DecodeError.invalid
        }

        guard let trackValue = dict["track"] else {
            throw DecodeError.invalid
        }

        // "track": null gives nil
        if trackValue is NSNull {
            return nil
        }

        guard let track = trackValue as? [String: Any] else {
            throw DecodeError.invalid
        }

        let artist = (track["artist"] as? String) ?? ""
        let title = (track["title"] as? String) ?? ""

        var artwork: Artwork?
        if let artworkValue = track["artwork"] {
            if artworkValue is NSNull {
                artwork = nil
            } else if let artworkDict = artworkValue as? [String: Any] {
                if let sha256Str = artworkDict["sha256"] as? String,
                   let mimeStr = artworkDict["mime"] as? String {
                    // Validate sha256: 64 lowercase hex characters
                    guard sha256Str.count == 64,
                          sha256Str.unicodeScalars.allSatisfy({ c in
                              c.value >= 48 && c.value <= 57 || // 0-9
                                  c.value >= 97 && c.value <= 102 // a-f
                          }) else {
                        throw DecodeError.invalid
                    }

                    // Validate mime
                    guard mimeStr == "image/jpeg" || mimeStr == "image/png" else {
                        throw DecodeError.invalid
                    }

                    artwork = .relay(sha256: sha256Str, mime: mimeStr)
                } else if let urlStr = artworkDict["url"] as? String {
                    // Validate URL
                    guard let url = URL(string: urlStr) else {
                        throw DecodeError.invalid
                    }

                    let scheme = url.scheme?.lowercased() ?? ""
                    guard scheme == "http" || scheme == "https" else {
                        throw DecodeError.invalid
                    }

                    guard url.host != nil else {
                        throw DecodeError.invalid
                    }

                    guard urlStr.count <= 2048 else {
                        throw DecodeError.invalid
                    }

                    // Reject data: URLs
                    if scheme == "data" {
                        throw DecodeError.invalid
                    }

                    artwork = .url(url)
                } else {
                    throw DecodeError.invalid
                }
            } else {
                throw DecodeError.invalid
            }
        }

        // Read value {eventGuid, blockGuid}. Any other shape gives value = nil, with no throw.
        var value: ValueIdentity?
        if let valueDict = track["value"] as? [String: Any],
           let eventGuid = valueDict["eventGuid"] as? String, !eventGuid.isEmpty,
           let blockGuid = valueDict["blockGuid"] as? String, !blockGuid.isEmpty {
            value = ValueIdentity(eventGuid: eventGuid, blockGuid: blockGuid)
        }

        // ADR 0019: a non-empty string gives the album. A missing key, null, an empty
        // string or a non-string value gives nil. The album decode does not throw.
        let album: String?
        if let albumStr = track["album"] as? String, !albumStr.isEmpty {
            album = albumStr
        } else {
            album = nil
        }

        // ADR 0024: a non-empty string gives the song line. A missing key, null, an empty
        // string or a non-string value gives nil. The song line decode does not throw.
        let songLine: String?
        if let songLineStr = track["songLine"] as? String, !songLineStr.isEmpty {
            songLine = songLineStr
        } else {
            songLine = nil
        }

        // ADR 0030: a non-empty string gives the play ID. A missing key, null, an empty
        // string or a non-string value gives nil. The play ID decode does not throw.
        let playId: String?
        if let playIdStr = track["playId"] as? String, !playIdStr.isEmpty {
            playId = playIdStr
        } else {
            playId = nil
        }

        // ADR 0031 rule 2: the first 3 entries of an array give the links. The decode keeps each valid entry
        // and ignores each other entry. Any other value gives no links. The funding decode does not throw.
        var funding: [SupportLink] = []
        if let entries = track["funding"] as? [Any] {
            funding = entries.prefix(3).compactMap(SupportLink.decode)
        }

        // ADR 0031 rule 1: a string with the form `YYYY-MM-DD` of a day that exists gives the date.
        // Each other value gives nil. The date decode does not throw.
        let pubDate = (track["pubDate"] as? String).flatMap { PublicationDay(text: $0) }

        return TrackDisplay(
            artist: artist, title: title, artwork: artwork, value: value, album: album, songLine: songLine,
            playId: playId, funding: funding, pubDate: pubDate
        )
    }
}
