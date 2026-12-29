#if os(iOS)
import UIKit

/// The icon of an album: a disc in a square. The symbol `circle.square` has no center hole, so it is not a disc. A drawing
/// needs no asset catalog, which the Linux build does not compile.
enum AlbumIcon {
    /// A template image, so it uses the tint. The lines agree with an SF Symbol of the text style `title3`.
    static func image(side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            // The drawing uses a square of 24 units.
            context.cgContext.scaleBy(x: side / 24, y: side / 24)
            UIColor.black.set()
            let lines = [UIBezierPath(roundedRect: CGRect(x: 2.8, y: 2.8, width: 18.4, height: 18.4), cornerRadius: 3.6),
                         UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: 12, height: 12))]
            for line in lines {
                line.lineWidth = 1.6
                line.stroke()
            }
            UIBezierPath(ovalIn: CGRect(x: 10.4, y: 10.4, width: 3.2, height: 3.2)).fill()
        }
        .withRenderingMode(.alwaysTemplate)
    }
}
#endif
