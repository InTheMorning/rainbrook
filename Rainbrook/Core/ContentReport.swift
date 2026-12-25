import Foundation
import MusicIndexFFI

/// Makes the `mailto:` URL of a report. Only the unreserved characters of RFC 3986 stay as they are.
public func reportMailURL(address: String, message: ReportMessage) -> URL? {
    let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    func encode(_ value: String) -> String? {
        value.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n", with: "\r\n")
            .addingPercentEncoding(withAllowedCharacters: unreserved)
    }

    guard let address = encode(address), let subject = encode(message.subject),
          let body = encode(message.text) else { return nil }
    return URL(string: "mailto:\(address)?subject=\(subject)&body=\(body)")
}

/// The subject is nil for an item that the index does not hold (musicindex ADR 0164 R-EXPLICIT-6 item 3).
extension ReportSubject {
    public static func page(route: BrowserRoute, title: String) -> Self? {
        switch route {
        case .artistName:
            indexed(kind: .artist, title: title)
        case .artistPublisher(let guid, _, _):
            indexed(kind: .artist, title: title, feedGuid: guid)
        case .release(let guid, _, _):
            feed(group: .music, title: title, feedGuid: guid)
        case .playlist(let guid, _):
            indexed(kind: .playlist, title: title, feedGuid: guid)
        case .libraryShow(let show):
            feed(group: .podcast, title: title, feedGuid: show.feedGuid)
        case .podcast(.show(let guid, _)):
            feed(group: .podcast, title: title, feedGuid: guid)
        case .podcast(.episode(let feedGuid, let trackGuid, _)):
            track(group: .podcast, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
        case .curator, .personalPlaylist, .privateRelease, .search, .podcast, .singles:
            nil
        }
    }

    public static func feed(group: MediumGroup, title: String, feedGuid: String) -> Self? {
        indexed(kind: group == .podcast ? .podcast : .release, title: title, feedGuid: feedGuid)
    }

    public static func track(group: MediumGroup, title: String, feedGuid: String, trackGuid: String,
                             isPrivate: Bool = false) -> Self? {
        guard !isPrivate else { return nil }
        return indexed(kind: group == .podcast ? .episode : .track, title: title,
                       feedGuid: feedGuid, trackGuid: trackGuid)
    }

    public static func station(_ row: StationRow) -> Self? {
        guard case .feed(_, let feedGuid) = row.kind else { return nil }
        let liveItemGuid: String? = if case .ready(let guid, _) = row.state { guid } else { nil }
        return indexed(kind: .liveItem, title: row.name, feedGuid: feedGuid, trackGuid: liveItemGuid)
    }

    private static func indexed(kind: ReportKind, title: String, feedGuid: String? = nil,
                                trackGuid: String? = nil) -> Self? {
        guard ![feedGuid, trackGuid].compactMap({ $0 }).contains(where: { isPrivateKey(key: $0) }) else { return nil }
        return Self(kind: kind, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
    }
}

extension LibraryTrack {
    public var reportSubject: ReportSubject? {
        .track(group: group, title: title, feedGuid: feedGuid, trackGuid: trackGuid, isPrivate: isPrivate)
    }
}

extension QueueItem {
    public var reportSubject: ReportSubject? {
        .track(group: group, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
    }
}

extension FeedPageItem {
    public var reportSubject: ReportSubject? {
        .track(group: group, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
    }
}

extension NewRow {
    public var reportSubject: ReportSubject? {
        guard let route = BrowserRoute(pageOpen: pageOpen, title: title) else { return nil }
        if kind == .track, case .open(_, let feedGuid, let trackGuid?, let group) = pageOpen {
            return .track(group: group, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
        }
        return .page(route: route, title: title)
    }
}
