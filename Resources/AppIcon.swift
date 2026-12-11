import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 3,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, nil),
      let artwork = CGImageSourceCreateImageAtIndex(source, 0, nil),
      artwork.width == artwork.height else {
    fatalError("Usage: swift AppIcon.swift square-artwork.png output.png")
}

let side = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let canvas = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                       bytesPerRow: side * 4, space: space,
                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
canvas.setAllowsAntialiasing(true)
canvas.setShouldAntialias(true)
canvas.interpolationQuality = .high

func tile(offset: CGFloat = 0) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 320, y: 91 + offset))
    p.addLine(to: CGPoint(x: 704, y: 91 + offset))
    p.addCurve(to: CGPoint(x: 933, y: 320 + offset), control1: CGPoint(x: 864, y: 91 + offset), control2: CGPoint(x: 933, y: 160 + offset))
    p.addLine(to: CGPoint(x: 933, y: 704 + offset))
    p.addCurve(to: CGPoint(x: 704, y: 933 + offset), control1: CGPoint(x: 933, y: 864 + offset), control2: CGPoint(x: 864, y: 933 + offset))
    p.addLine(to: CGPoint(x: 320, y: 933 + offset))
    p.addCurve(to: CGPoint(x: 91, y: 704 + offset), control1: CGPoint(x: 160, y: 933 + offset), control2: CGPoint(x: 91, y: 864 + offset))
    p.addLine(to: CGPoint(x: 91, y: 320 + offset))
    p.addCurve(to: CGPoint(x: 320, y: 91 + offset), control1: CGPoint(x: 91, y: 160 + offset), control2: CGPoint(x: 160, y: 91 + offset))
    p.closeSubpath()
    return p
}

canvas.setFillColor(CGColor(gray: 0, alpha: 0.11))
canvas.addPath(tile(offset: -12))
canvas.fillPath()
canvas.saveGState()
canvas.addPath(tile())
canvas.clip()
// Place the approved full-bleed artwork on the macOS icon canvas without changing the art.
canvas.draw(artwork, in: CGRect(x: 91, y: 91, width: 842, height: 842))
canvas.restoreGState()
canvas.addPath(tile())
canvas.setStrokeColor(CGColor(gray: 0.39, alpha: 0.19))
canvas.setLineWidth(2)
canvas.strokePath()

guard let image = canvas.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: CommandLine.arguments[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("Could not create icon PNG") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Could not write icon PNG") }
