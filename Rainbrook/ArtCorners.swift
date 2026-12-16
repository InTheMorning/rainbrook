#if os(iOS)
import SwiftUI
import RainbrookCore

/// musicindex ADR 0021 R-ART-4 item 5: each cover image clips its corners to the radius of its own edge. The
/// modifier measures the view, so a cover with no fixed size also gets the correct radius.
private struct ArtCorners: ViewModifier {
    @State private var edge: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: ColorTokens.artRadius(edge: Double(edge))))
            .onGeometryChange(for: CGFloat.self) { min($0.size.width, $0.size.height) } action: { edge = $0 }
    }
}

extension View {
    /// Clips a cover image, or a layer on a cover image, with the corner radius of musicindex ADR 0021 R-ART-4.
    func artCorners() -> some View {
        modifier(ArtCorners())
    }
}
#endif
