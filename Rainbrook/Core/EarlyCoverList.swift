import Foundation

public func coverRequest(_ cover: Cover?, width: CGFloat, scale: CGFloat) -> CoverRequest? {
    guard let cover, width > 0 else { return nil }
    return CoverRequest(cover: cover, side: CoverSide.side(forPixels: Double(width * scale)))
}

/// Two tiles in one List row. The List makes only the rows that show, so a tile, its cover and its onAppear start
/// only when the tile comes near the screen. A grid in one List row makes each tile at once: a browse list then loads
/// page after page with no scroll, and a large Library loads each cover (operator report of 2026-12-20).
public struct TilePair<Row: Identifiable>: Identifiable {
    public let rows: [Row]
    public var id: Row.ID { rows[0].id }

    public func earlyCoverRow(section: String, artwork: @escaping (Row, CGFloat, CGFloat) -> [CoverRequest]) -> EarlyCoverRow {
        EarlyCoverRow(id: EarlyCoverID(id, section: section)) { width, scale in
            guard width > 0 else { return [] }
            return rows.flatMap { artwork($0, width, scale) }
        }
    }

    public static func pairs(_ rows: [Row]) -> [TilePair] {
        stride(from: 0, to: rows.count, by: 2).map { TilePair(rows: Array(rows[$0..<min($0 + 2, rows.count)])) }
    }
}

public struct EarlyCoverID: Hashable {
    let section: String
    let item: AnyHashable

    public init(_ item: some Hashable, section: String = "") {
        self.section = section
        self.item = AnyHashable(item)
    }
}

public struct EarlyCoverRow {
    public let id: EarlyCoverID
    let requests: (CGFloat, CGFloat) -> [CoverRequest]

    public init(id: EarlyCoverID, requests: @escaping (CGFloat, CGFloat) -> [CoverRequest]) {
        self.id = id
        self.requests = requests
    }

    public static func rows<Row>(_ rows: some Collection<Row>, id: KeyPath<Row, some Hashable>,
                                 section: String = "", width: CGFloat = 44,
                                 cover: @escaping (Row) -> Cover?) -> [Self] {
        rows.map { row in
            Self(id: EarlyCoverID(row[keyPath: id], section: section)) { _, scale in
                coverRequest(cover(row), width: width, scale: scale).map { [$0] } ?? []
            }
        }
    }

    public static func artwork(_ artwork: EntityCoverArtwork, width: CGFloat, scale: CGFloat) -> [CoverRequest] {
        switch artwork {
        case .image(let cover): coverRequest(cover, width: width, scale: scale).map { [$0] } ?? []
        case .mosaic(let cells), .grid(let cells): cells.compactMap { coverRequest($0, width: width / 2, scale: scale) }
        case .placeholder: []
        }
    }
}

@MainActor
public final class EarlyCoverListState {
    private let loader: EarlyCovers
    private var selection = EarlyCoverRows<EarlyCoverID>()
    private var orderedIDs: [EarlyCoverID] = []
    private var rows: [EarlyCoverID: EarlyCoverRow] = [:]
    private var tileWidth: CGFloat = 0
    private var scale: CGFloat = 1
    private var isShown = false
    private var isConstrained: Bool?
    private var refresh: Task<Void, Never>?

    public init(load: @escaping @MainActor (CoverRequest) async -> Void) {
        loader = EarlyCovers(load: load)
    }

    public func configure(rows: [EarlyCoverRow], scale: CGFloat, isShown: Bool, isConstrained: Bool?) {
        let ids = rows.map(\.id)
        if ids != orderedIDs {
            selection.setRows(ids)
            orderedIDs = ids
        }
        self.rows = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.scale = scale
        self.isShown = isShown
        self.isConstrained = isConstrained
        scheduleRefresh()
    }

    public func appeared(_ id: EarlyCoverID) {
        selection.appeared(id)
        scheduleRefresh()
    }

    public func disappeared(_ id: EarlyCoverID) {
        selection.disappeared(id)
        scheduleRefresh()
    }

    public func measuredTile(_ width: CGFloat) {
        guard width > 0, width != tileWidth else { return }
        tileWidth = width
        scheduleRefresh()
    }

    private func requests(_ ids: [EarlyCoverID]) -> [CoverRequest] {
        ids.flatMap { rows[$0]?.requests(tileWidth, scale) ?? [] }
    }

    private func scheduleRefresh() {
        guard refresh == nil else { return }
        // Apply the row changes together after SwiftUI updates the list.
        refresh = Task { [weak self] in
            guard let self else { return }
            refresh = nil
            selection.updateDirection()
            guard isShown, isConstrained == false else {
                loader.setConstrained(isShown ? isConstrained : nil)
                return
            }
            loader.update(requests(selection.next), visible: requests(selection.shown), isConstrained: isConstrained)
        }
    }
}
