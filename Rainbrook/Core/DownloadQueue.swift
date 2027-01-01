import MusicIndexFFI

extension MusicIndexFFI.DownloadModel {
    public func downloadsToRemove(trackGuids: some Sequence<String>) -> Set<String> {
        Set(trackGuids.filter { hasDownload(trackGuid: $0) })
    }
}

extension LibraryItemState {
    public var symbol: String? {
        switch self {
        case .notInLibrary: "plus"
        case .inLibrary: "square.stack.fill"
        case .queued: "circle.dashed"
        case .downloading, .partly: nil
        case .downloaded: "arrow.down"
        case .failed: "exclamationmark"
        }
    }

    /// An empty slot has no icon, tap or spoken word (musicindex ADR 0179 R-LIBRARY-1).
    public func rowIconState(isLibraryList: Bool) -> Self? {
        isLibraryList && self == .inLibrary ? nil : self
    }
}
