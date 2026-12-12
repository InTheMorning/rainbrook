import MusicIndexFFI

extension LibraryItemState {
    public var symbol: String? {
        switch self {
        case .notInLibrary: "plus.circle"
        case .inLibrary: "checkmark.circle"
        case .queued: "circle.dashed"
        case .downloading, .partly: nil
        case .downloaded: "arrow.down.circle.fill"
        case .failed: "exclamationmark.circle"
        }
    }
}
