import Foundation

/// ADR 0038 rule 9: a Socket.IO block type.
public enum LiveBlockType: Equatable, Sendable {
    case music, chapter, podcast, other
}

/// ADR 0038 rule 9: the block types that get an auto-boost.
public struct LiveBlockSelection: Equatable, Sendable {
    public var music: Bool
    public var chapter: Bool
    public var podcast: Bool
    public var other: Bool

    public static let defaults = LiveBlockSelection(music: true, chapter: false, podcast: false, other: false)

    public init(music: Bool, chapter: Bool, podcast: Bool, other: Bool) {
        self.music = music
        self.chapter = chapter
        self.podcast = podcast
        self.other = other
    }

    public func includes(_ type: LiveBlockType) -> Bool {
        switch type {
        case .music: music
        case .chapter: chapter
        case .podcast: podcast
        case .other: other
        }
    }
}

public enum RemoteValueDisplay {
    /// ADR 0038 rule 9: gives the block type of a Socket.IO payload.
    /// A missing or unknown type gives `.other`. A non-object payload gives nil.
    public static func blockType(fromPayload data: Data) -> LiveBlockType? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return switch object["type"] as? String {
        case "music": .music
        case "chapter": .chapter
        case "podcast": .podcast
        default: .other
        }
    }

    /// ADR 0038 rule 4: gives the selected key for a Socket.IO state.
    public static func songKey(track: TrackDisplay, type: LiveBlockType, selection: LiveBlockSelection) -> String {
        guard selection.includes(type), let value = track.value else { return "" }
        return "\(value.eventGuid) \(value.blockGuid)"
    }

    /// ADR 0032 rule 8: maps a remote value payload to its display state.
    public static func track(fromPayload data: Data) -> TrackDisplay? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = trimmed(object["title"] as? String), !title.isEmpty else { return nil }
        let type = object["type"] as? String
        let lines = object["line"] as? [String]
        let artist = type == "music" && lines?.count ?? 0 > 1 ? (trimmed(lines?[1]) ?? "") : ""
        let album = type == "music" && lines?.first != nil ? trimmed(lines?.first) : nil
        let artwork: TrackDisplay.Artwork?
        if let image = trimmed(object["image"] as? String),
           let url = URL(string: image),
           let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
           let host = url.host, !host.isEmpty {
            artwork = .url(url)
        } else {
            artwork = nil
        }
        let eventGuid = object["eventGuid"] as? String
        let blockGuid = object["blockGuid"] as? String
        let value = eventGuid.flatMap { event in
            blockGuid.flatMap { block in
                !event.isEmpty && !block.isEmpty ? TrackDisplay.ValueIdentity(eventGuid: event, blockGuid: block) : nil
            }
        }
        return TrackDisplay(artist: artist, title: title, artwork: artwork, value: value, album: album)
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let text else { return nil }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
