// Regenerate the icon at build time from vector paths.
import AppKit

let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 191, yRadius: 191)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = .black.withAlphaComponent(0.35)
shadow.shadowOffset = .init(width: 0, height: -19)
shadow.shadowBlurRadius = 27
shadow.set()
NSColor.black.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(colors: [rgba(0.14, 0.22, 0.28), rgba(0.045, 0.07, 0.12), rgba(0.01, 0.02, 0.04)])!.draw(in: tile, angle: -72)
rgba(0.65, 0.86, 0.95, 0.29).setStroke()
tile.lineWidth = 6
tile.stroke()
let island = NSBezierPath(roundedRect: NSRect(x: 310, y: 700, width: 404, height: 92), xRadius: 46, yRadius: 46)
NSColor.black.setFill()
island.fill()
island.lineWidth = 4
island.stroke()
let light = NSBezierPath(ovalIn: NSRect(x: 631, y: 725, width: 42, height: 42))
rgba(0.49, 1, 0.86).setFill()
light.fill()
let wave = NSBezierPath()
wave.move(to: NSPoint(x: 232, y: 395))
wave.curve(to: NSPoint(x: 496, y: 468), controlPoint1: NSPoint(x: 385, y: 395), controlPoint2: NSPoint(x: 371, y: 661))
wave.curve(to: NSPoint(x: 792, y: 535), controlPoint1: NSPoint(x: 626, y: 255), controlPoint2: NSPoint(x: 636, y: 535))
wave.lineWidth = 96
wave.lineCapStyle = .round
let path = NSBezierPath(cgPath: wave.cgPath.copy(strokingWithWidth: 96, lineCap: .round, lineJoin: .round, miterLimit: 1))
NSGradient(colors: [rgba(0.18, 0.54, 1), rgba(0.32, 0.89, 0.93), rgba(0.70, 1, 0.83)])!.draw(in: path, angle: 12)
NSGraphicsContext.current = nil
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
