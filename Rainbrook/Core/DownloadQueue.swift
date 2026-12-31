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
        case .inLibrary: "checkmark"
        case .queued: "circle.dashed"
        case .downloading, .partly: nil
        case .downloaded: "arrow.down"
        case .failed: "exclamationmark"
        }
    }

    /// The symbol in the Library button of a page (musicindex ADR 0179 R-LIBRARY-2). A row keeps the check mark
    /// (operator choice, 2026-12-31).
    public var pageSymbol: String? { self == .inLibrary ? "square.stack.fill" : symbol }
}
