import MusicIndexFFI

public enum UndoEffect: Equatable, Sendable {
    case putBack(ActionMessage.Undo)
    case discard(ActionMessage.Undo)
    case announce(String)
    case schedule(atMs: UInt64)
}

/// Keeps app data for the pending undo of musicindex ADR 0174.
public struct UndoPills {
    private let model = PillModel()
    private var nextUndo: UInt64 = 1
    private struct PendingUndo {
        let removal: Removal?
        let undo: ActionMessage.Undo
        var artwork: EntityCoverArtwork? = nil
    }
    private var data: [UInt64: PendingUndo] = [:]
    private var announced: UInt64 = 0

    public init() {}
    public var view: PillView { model.view(language: appLanguage) }
    public func removal(number: UInt64) -> Removal? { data[number]?.removal }
    public func artwork(number: UInt64) -> EntityCoverArtwork? { data[number]?.artwork }

    public mutating func removed(_ removal: Removal, undo: ActionMessage.Undo,
                                 time: UndoPillTime, nowMs: UInt64) -> [UndoEffect] {
        let number = nextNumber()
        data[number] = PendingUndo(removal: removal, undo: undo)
        return send(.removed(undo: number, removal: removal, time: time, nowMs: nowMs))
    }

    /// Reserves the undo number of an addition. The Library and the download model need it before the pill shows.
    public mutating func nextNumber() -> UInt64 {
        defer { nextUndo += 1 }
        return nextUndo
    }

    /// The crate selects the addition pill, the short pill or no pill (R-NOTICE-4 and R-NOTICE-6).
    public mutating func added(_ addition: Addition, number: UInt64, undo: ActionMessage.Undo,
                               artwork: EntityCoverArtwork? = nil, time: UndoPillTime, nowMs: UInt64) -> [UndoEffect] {
        data[number] = PendingUndo(removal: nil, undo: undo, artwork: artwork)
        let effects = send(.added(undo: number, addition: addition, time: time, nowMs: nowMs))
        if view.pill?.undo != number { data.removeValue(forKey: number) }
        return effects
    }

    public mutating func clock(nowMs: UInt64) -> [UndoEffect] { send(.clock(nowMs: nowMs)) }
    public mutating func action() -> [UndoEffect] { send(.action) }
    public mutating func undo(number: UInt64, nowMs: UInt64) -> [UndoEffect] {
        send(.undo(undo: number, nowMs: nowMs))
    }
    /// Ends each undo whose record is only in the Library model that a new model replaces, and puts nothing back. These
    /// are the undo of Mark as Heard, and the undo of an addition that changed the Library. An addition with only
    /// downloads keeps its pill, because the download model stays.
    public mutating func libraryReplaced(nowMs: UInt64) -> [UndoEffect] {
        // The crate has no event that ends only one undo. Its undo event also lets the covered pill of a removal come
        // back. An undo of Mark as Heard is older than the addition that covers it, so it ends first and stays away.
        data.sorted { $0.key < $1.key }.flatMap { number, pending -> [UndoEffect] in
            switch pending.undo {
            case .heard: break
            case .addition(_, changedLibrary: true): break
            default: return []
            }
            return send(.undo(undo: number, nowMs: nowMs)).filter { $0 != .putBack(pending.undo) }
        }
    }

    public mutating func background() -> [UndoEffect] { send(.background) }

    private mutating func send(_ event: PillEvent) -> [UndoEffect] {
        let previousPill = view.pill
        var effects: [UndoEffect] = []
        for end in model.update(event: event) {
            switch end {
            case .putBack(let number):
                if let undo = data.removeValue(forKey: number) { effects.append(.putBack(undo.undo)) }
            case .discard(let number):
                if let undo = data.removeValue(forKey: number) { effects.append(.discard(undo.undo)) }
            case .keepAddition(let number): data.removeValue(forKey: number)
            }
        }
        let pill = view.pill
        if let pill {
            if pill.number > announced {
                announced = pill.number
                if let announcement = pill.text.isEmpty ? pill.undoWord : pill.text {
                    effects.append(.announce(announcement))
                }
            }
            if let end = pill.endsAtMs, end != previousPill?.endsAtMs { effects.append(.schedule(atMs: end)) }
        }
        return effects
    }
}

/// Restores missing Library items and keeps the current items.
public func libraryRestorationEvents(before: LibraryView, current: LibraryView) -> [LibraryEvent] {
    let releases = Set(current.releases.map(\.feedGuid))
    let tracks = Set(current.singleTracks.map(\.trackGuid))
    return before.releases.filter { !releases.contains($0.feedGuid) }.map { .addRelease(release: $0) }
        + before.singleTracks.filter { !tracks.contains($0.trackGuid) }.map { .addTrack(track: $0) }
}
