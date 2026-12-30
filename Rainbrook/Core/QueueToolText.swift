import MusicIndexFFI

extension QueueToolReason {
    /// The text that a gray tool of the queue screen shows after a tap (musicindex ADR 0171 R-QUEUELOOK-3 item 11). The
    /// switch has no default branch, so a new reason of the crate stops the build (musicindex ADR 0148 R-UICHECK-8).
    public var text: String {
        switch self {
        case .libraryNotRead: appText("Your Library is still loading.")
        case .noAlbumInLibrary: appText("Your Library has no albums or EPs.")
        case .allAlbumsInQueue: appText("The queue already has tracks from every album and EP in your Library.")
        case .noCurrentItem: appText("Play a track first.")
        case .episode: appText("This works only with music.")
        case .artistReleasesInQueue: appText("The queue already has tracks from every release by this artist in your Library.")
        case .albumInQueue: appText("The queue already has this album, and your Library has no other release by this artist.")
        case .nothingToAdd: appText("There are no other tracks to add.")
        case .historyEmpty: appText("Your history is empty.")
        }
    }
}

/// The text after a read of an album that adds no track (musicindex ADR 0171 R-QUEUELOOK-3 item 13).
public func queueMoreEmptyText(tracks: [LibraryTrack], current: QueueItem?) -> String {
    tracks.contains { $0.trackGuid != current?.trackGuid || $0.feedGuid != current?.feedGuid }
        ? appText("The queue already has all tracks of this release.")
        : appText("This release has no other tracks.")
}
