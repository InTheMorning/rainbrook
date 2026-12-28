import MusicIndexFFI

public enum UndoEffect: Equatable, Sendable {
    case putBack(ActionMessage.Undo)
    case discard(ActionMessage.Undo)
    case announce(String)
    case schedule(atMs: UInt64)
}

/// Keeps app data for the pending undo of musicindex ADR 0139.
public struct UndoPills {
    private let model = PillModel()
    private var nextUndo: UInt64 = 1
    private struct PendingUndo {
        let removal: Removal?
        let undo: ActionMessage.Undo
    }
    private var data: [UInt64: PendingUndo] = [:]
    private var announced: UInt64 = 0

    public init() {}
    public var view: PillView { model.view(language: appLanguage) }
    public func removal(number: UInt64) -> Removal? { data[number]?.removal }

    public mutating func removed(_ removal: Removal, undo: ActionMessage.Undo,
                                 time: UndoPillTime, nowMs: UInt64) -> [UndoEffect] {
        let number = nextUndo
        nextUndo += 1
        data[number] = PendingUndo(removal: removal, undo: undo)
        return send(.removed(undo: number, removal: removal, time: time, nowMs: nowMs))
    }

    public mutating func bellOn(feedGuid: String, title: String,
                                time: UndoPillTime, nowMs: UInt64) -> [UndoEffect] {
        let number = nextUndo
        nextUndo += 1
        data[number] = PendingUndo(removal: nil, undo: .bell(feedGuid: feedGuid))
        return send(.bellOn(undo: number, feedGuid: feedGuid, title: title, time: time, nowMs: nowMs))
    }

    /// Call it for each bell that goes off. The crate closes the pill only when it is the bell pill of the same feed.
    public mutating func bellOff(feedGuid: String, nowMs: UInt64) -> [UndoEffect] {
        send(.bellOff(feedGuid: feedGuid, nowMs: nowMs))
    }

    public mutating func addedToUpNext(place: UpNextPlace, tracks: UInt32, nowMs: UInt64) -> [UndoEffect] {
        send(.addedToUpNext(place: place, tracks: tracks, nowMs: nowMs))
    }
    public mutating func clock(nowMs: UInt64) -> [UndoEffect] { send(.clock(nowMs: nowMs)) }
    public mutating func action() -> [UndoEffect] { send(.action) }
    public mutating func undo(number: UInt64, nowMs: UInt64) -> [UndoEffect] {
        send(.undo(undo: number, nowMs: nowMs))
    }
    public mutating func background() -> [UndoEffect] { send(.background) }

    private mutating func send(_ event: PillEvent) -> [UndoEffect] {
        let previousPill = view.pill
        var effects: [UndoEffect] = []
        if let end = model.update(event: event) {
            switch end {
            case .putBack(let number):
                if let undo = data.removeValue(forKey: number) { effects.append(.putBack(undo.undo)) }
            case .discard(let number):
                if let undo = data.removeValue(forKey: number) { effects.append(.discard(undo.undo)) }
            }
        }
        let pill = view.pill
        if let number = previousPill?.undo, number != pill?.undo, data[number]?.removal == nil {
            data.removeValue(forKey: number)
        }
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
