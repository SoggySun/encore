// Draws the picture behind the icons in the disk image window.
// Usage: swift scripts/make_dmg_background.swift <output.tiff>
// The icon positions here must match scripts/dmg_settings.py.
import AppKit

// Taller than the window, so no edge shows when Finder adds or removes its path bar.
let size = NSSize(width: 660, height: 480)
let iconY: CGFloat = 195          // from the top, like Finder counts
let appX: CGFloat = 175, folderX: CGFloat = 485

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func text(_ string: String, size points: CGFloat, weight: NSFont.Weight, color: NSColor, top: CGFloat) {
    let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: points, weight: weight), .foregroundColor: color])
    line.draw(at: NSPoint(x: (size.width - line.size().width) / 2, y: size.height - top - line.size().height))
}

func draw() {
    // Finder may write the icon names in black or white, so this pink keeps both readable.
    NSGradient(colors: [color(0xFF7A93), color(0xF4476B)])!.draw(in: NSRect(origin: .zero, size: size), angle: -90)

    // Sound waves spreading out from the app.
    let center = NSPoint(x: appX, y: size.height - iconY)
    for (i, radius) in stride(from: CGFloat(96), through: 620, by: 58).enumerated() {
        let ring = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        ring.lineWidth = 1.5
        color(0xFFFFFF, max(0.03, 0.26 - CGFloat(i) * 0.028)).setStroke()
        ring.stroke()
    }

    text("Drag Encore into Applications", size: 24, weight: .bold, color: color(0x16060B), top: 40)

    // The arrow.
    let y = size.height - iconY
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 284, y: y)); arrow.line(to: NSPoint(x: 374, y: y))
    arrow.move(to: NSPoint(x: 354, y: y + 20)); arrow.line(to: NSPoint(x: 375, y: y)); arrow.line(to: NSPoint(x: 354, y: y - 20))
    arrow.lineWidth = 7; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    NSColor.white.setStroke()
    arrow.stroke()

    text("Then open it from Applications or Spotlight.", size: 13, weight: .medium, color: color(0x16060B), top: 336)
}

// One picture at normal size and one at double size, for Retina screens.
let picture = NSImage(size: size)
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    draw()
    picture.addRepresentation(bitmap)
}
try! picture.tiffRepresentation(using: .lzw, factor: 0)!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
