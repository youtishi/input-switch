import AppKit
import CoreGraphics

enum StatusIcon {
    private static let off = make(active: false)
    private static let on = make(active: true)

    static func image(active: Bool) -> NSImage { active ? on : off }

    static func make(active: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size)
        for scale in [1, 2] {
            let pixels = 18 * scale
            guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                                          bytesPerRow: pixels * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            let ink = CGColor(gray: 0, alpha: 1)
            if active {
                let lozenge = CGPath(roundedRect: CGRect(x: 1.1, y: 3.5, width: 15.8, height: 11),
                                     cornerWidth: 3.6, cornerHeight: 3.6, transform: nil)
                context.addPath(lozenge)
                context.setFillColor(ink)
                context.fillPath()
                // A template uses alpha only: punch the arrows out to reveal either menu-bar color.
                context.setBlendMode(.clear)
            }

            let arrows = CGMutablePath()
            arrows.move(to: CGPoint(x: 4.35, y: 10.55))
            arrows.addLine(to: CGPoint(x: 13.55, y: 10.55))
            arrows.move(to: CGPoint(x: 11.9, y: 12.15))
            arrows.addLine(to: CGPoint(x: 13.55, y: 10.55))
            arrows.addLine(to: CGPoint(x: 11.9, y: 8.95))
            arrows.move(to: CGPoint(x: 13.65, y: 7.45))
            arrows.addLine(to: CGPoint(x: 4.45, y: 7.45))
            arrows.move(to: CGPoint(x: 6.1, y: 9.05))
            arrows.addLine(to: CGPoint(x: 4.45, y: 7.45))
            arrows.addLine(to: CGPoint(x: 6.1, y: 5.85))
            context.addPath(arrows)
            context.setStrokeColor(ink)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.setLineWidth(1.12)
            context.strokePath()

            if let bitmap = context.makeImage() {
                let representation = NSBitmapImageRep(cgImage: bitmap)
                representation.size = size
                image.addRepresentation(representation)
            }
        }
        image.isTemplate = true
        return image
    }
}
