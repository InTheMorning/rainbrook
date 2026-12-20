import MusicIndexFFI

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
}
