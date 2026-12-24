#if os(iOS)
import SwiftUI
import RainbrookCore

private extension EnvironmentValues {
    @Entry var earlyCoverListState: EarlyCoverListState? = nil
}

private extension EarlyCoverListState {
    convenience init() {
        self.init { await ArtworkLoader.shared.earlyCover($0) }
    }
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
