import Foundation

public enum RemoteValueDisplay {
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
