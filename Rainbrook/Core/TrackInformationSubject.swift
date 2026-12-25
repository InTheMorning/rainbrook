import Foundation
import MusicIndexFFI

public struct TrackInformationSubject: Hashable, Sendable {
    public let feedGuid: String
    public let trackGuid: String
    public let group: MediumGroup

    public init?(feedGuid: String?, trackGuid: String?, group: MediumGroup, isPrivate: Bool = false) {
        guard !isPrivate, let feedGuid, let trackGuid,
              !feedGuid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !trackGuid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !isPrivateKey(key: feedGuid), !isPrivateKey(key: trackGuid) else { return nil }
        self.feedGuid = feedGuid
        self.trackGuid = trackGuid
        self.group = group
    }

    public init?(target: LibraryAddTarget?) {
        guard case .track(let feedGuid, let trackGuid, let group) = target else { return nil }
        self.init(feedGuid: feedGuid, trackGuid: trackGuid, group: group)
    }

    public var open: TrackInformationEvent {
        .open(feedGuid: feedGuid, trackGuid: trackGuid, group: group)
    }

    public func reportSubject(title: String) -> ReportSubject? {
        .track(group: group, title: title, feedGuid: feedGuid, trackGuid: trackGuid)
    }
}

extension LibraryTrack {
    public var informationSubject: TrackInformationSubject? {
        TrackInformationSubject(feedGuid: feedGuid, trackGuid: trackGuid, group: group, isPrivate: isPrivate)
    }
}

extension QueueItem {
    public var informationSubject: TrackInformationSubject? {
        TrackInformationSubject(feedGuid: feedGuid, trackGuid: trackGuid, group: group)
    }
}

extension NewRow {
    public var informationSubject: TrackInformationSubject? {
        guard kind == .track, case .open(_, let feedGuid, let trackGuid, let group) = pageOpen else { return nil }
        return TrackInformationSubject(feedGuid: feedGuid, trackGuid: trackGuid, group: group)
    }
}

extension TrackRowActions {
    public static func newRow(menu: [TrackRowItem]) -> Self {
        let trailing = menu.filter { $0.action != .information && $0.action != .report }
        return Self(menu: menu, leading: [], leadingFull: nil, trailing: trailing, trailingFull: trailing.first?.action)
    }
}
