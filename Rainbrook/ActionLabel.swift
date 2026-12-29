#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

/// The label of an action with its glyph (musicindex ADR 0154). With no symbol, the text keeps the
/// column of the other rows. A slide button of such an action needs the label style `titleOnly`.
struct ActionLabel: View {
    let title: String
    let glyph: ActionGlyph

    init(_ title: String, glyph: ActionGlyph) {
        self.title = title
        self.glyph = glyph
    }

    var body: some View {
        Label { Text(title) } icon: { ActionGlyphImage(glyph: glyph) }
    }
}

struct ActionGlyphImage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.imageScale) private var imageScale
    let glyph: ActionGlyph

    var body: some View {
        switch glyph {
        case .symbol(let name): Image(systemName: name)
        case .slashed(let name, let shift):
            Image(uiImage: SlashedSymbol.image(name, shift: shift, size: SlashedSymbol.bodySize(typeSize, scale: imageScale)))
        case .text: Color.clear.frame(width: 1, height: 1)
        }
    }
}

/// Draws a slash on an SF Symbol. A drawing needs no asset catalog, which the Linux build does not compile.
@MainActor
enum SlashedSymbol {
    /// The parts of the drawing. Each value is a part of the symbol size.
    private enum Part {
        static let length = 1.08
        static let line = 0.075
        /// The empty band around the slash. A wider band removes the head of the arrow and of the note.
        static let gap = 0.19
    }

    private struct Key: Hashable { let name: String, shift: Double, size: CGFloat }
    private static var images: [Key: UIImage] = [:]

    static func bodySize(_ typeSize: DynamicTypeSize, scale: Image.Scale) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
        let size = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits).pointSize
        // A List shows its icons with the large image scale. These factors are the scales of SF Symbols.
        return switch scale {
        case .large: size * 1.27
        case .small: size * 0.79
        default: size
        }
    }

    /// A template image, so it uses the tint. The slash goes from the top left to the bottom right.
    static func image(_ name: String, shift: Double, size: CGFloat) -> UIImage {
        let key = Key(name: name, shift: shift, size: size)
        if let image = images[key] { return image }
        let symbol = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size)) ?? UIImage()
        let slashSide = size * (Part.length + Part.line + 2 * shift)
        let canvas = CGSize(width: max(symbol.size.width, slashSide), height: max(symbol.size.height, slashSide))
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            symbol.withTintColor(.black).draw(at: CGPoint(x: (canvas.width - symbol.size.width) / 2,
                                                         y: (canvas.height - symbol.size.height) / 2))
            let half = size * Part.length / 2
            let center = CGPoint(x: canvas.width / 2 + size * shift, y: canvas.height / 2 - size * shift)
            let slash = UIBezierPath()
            slash.move(to: CGPoint(x: center.x - half, y: center.y - half))
            slash.addLine(to: CGPoint(x: center.x + half, y: center.y + half))
            slash.lineWidth = size * Part.gap
            slash.stroke(with: .clear, alpha: 1)
            slash.lineWidth = size * Part.line
            slash.lineCapStyle = .round
            UIColor.black.setStroke()
            slash.stroke()
        }
        .withRenderingMode(.alwaysTemplate)
        images[key] = image
        return image
    }
}
#endif
