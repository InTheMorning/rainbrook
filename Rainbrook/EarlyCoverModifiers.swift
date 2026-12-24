#if os(iOS)
import SwiftUI
import RainbrookCore

struct EarlyCoverID: Hashable {
    let section: String
    let item: AnyHashable

    init(_ item: some Hashable, section: String = "") {
        self.section = section
        self.item = AnyHashable(item)
    }
}

struct EarlyCoverRow {
    let id: EarlyCoverID
    let requests: (CGFloat, CGFloat) -> [CoverRequest]

    static func rows<Row>(_ rows: some Collection<Row>, id: KeyPath<Row, some Hashable>,
                          section: String = "", width: CGFloat = 44,
                          cover: @escaping (Row) -> Cover?) -> [Self] {
        rows.map { row in
            Self(id: EarlyCoverID(row[keyPath: id], section: section)) { _, scale in
                coverRequest(cover(row), width: width, scale: scale).map { [$0] } ?? []
            }
        }
    }

    static func artwork(_ artwork: EntityCoverArtwork, width: CGFloat, scale: CGFloat) -> [CoverRequest] {
        switch artwork {
        case .image(let cover): coverRequest(cover, width: width, scale: scale).map { [$0] } ?? []
        case .mosaic(let cells): cells.compactMap { coverRequest($0, width: width / 2, scale: scale) }
        case .placeholder: []
        }
    }
}

@MainActor
private final class EarlyCoverListState {
    private let loader: EarlyCovers
    private var selection = EarlyCoverRows<EarlyCoverID>()
    private var orderedIDs: [EarlyCoverID] = []
    private var rows: [EarlyCoverID: EarlyCoverRow] = [:]
    private var tileWidth: CGFloat = 0
    private var scale: CGFloat = 1
    private var isShown = false
    private var isConstrained: Bool?
    private var refresh: Task<Void, Never>?

    init() {
        loader = EarlyCovers { await ArtworkLoader.shared.earlyCover($0) }
    }

    func configure(rows: [EarlyCoverRow], scale: CGFloat, isShown: Bool, isConstrained: Bool?) {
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

    func appeared(_ id: EarlyCoverID) {
        selection.appeared(id)
        scheduleRefresh()
    }

    func disappeared(_ id: EarlyCoverID) {
        selection.disappeared(id)
        scheduleRefresh()
    }

    func measuredTile(_ width: CGFloat) {
        guard width > 0, width != tileWidth else { return }
        tileWidth = width
        scheduleRefresh()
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
            let requests = selection.next.flatMap { rows[$0]?.requests(tileWidth, scale) ?? [] }
            loader.update(requests, isConstrained: isConstrained)
        }
    }
}

private extension EnvironmentValues {
    @Entry var earlyCoverListState: EarlyCoverListState? = nil
}

private struct EarlyCoverListModifier: ViewModifier {
    let rows: [EarlyCoverRow]
    let isShown: Bool
    @Environment(\.displayScale) private var scale
    @State private var state = EarlyCoverListState()

    func body(content: Content) -> some View {
        state.configure(rows: rows, scale: scale, isShown: isShown,
                        isConstrained: CoverNetworkPath.shared.isConstrained)
        return content.environment(\.earlyCoverListState, state)
    }
}

private struct EarlyCoverRowModifier: ViewModifier {
    let id: EarlyCoverID
    @Environment(\.earlyCoverListState) private var state

    func body(content: Content) -> some View {
        content
            .onAppear { state?.appeared(id) }
            .onDisappear { state?.disappeared(id) }
    }
}

private struct EarlyCoverTileWidth: ViewModifier {
    @Environment(\.earlyCoverListState) private var state

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            state?.measuredTile(width)
        }
    }
}

extension View {
    func earlyCoverList(_ rows: [EarlyCoverRow], isShown: Bool = true) -> some View {
        modifier(EarlyCoverListModifier(rows: rows, isShown: isShown))
    }

    func earlyCoverRow(_ id: some Hashable, section: String = "") -> some View {
        modifier(EarlyCoverRowModifier(id: EarlyCoverID(id, section: section)))
    }

    func earlyCoverTileWidth() -> some View { modifier(EarlyCoverTileWidth()) }
}
#endif
