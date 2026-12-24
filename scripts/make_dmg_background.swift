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

/// How the app gets into the folder: a dashed trail with a loop in it, and a pointer at its end.
func drawTrail() {
    func at(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: size.height - y) }

    let trail = NSBezierPath()
    trail.move(to: at(250, 206))
    trail.curve(to: at(354, 188), controlPoint1: at(286, 238), controlPoint2: at(354, 236))   // out of the app, and up
    trail.curve(to: at(306, 188), controlPoint1: at(354, 152), controlPoint2: at(306, 152))   // over the top, back to the left
    trail.curve(to: at(394, 192), controlPoint1: at(306, 234), controlPoint2: at(362, 232))   // under, and on to the folder
    trail.lineWidth = 2
    trail.lineCapStyle = .round
    trail.setLineDash([5, 6], count: 2, phase: 0)
    color(0xFFFFFF, 0.9).setStroke()
    trail.stroke()

    // The pointer. Its tip is at 0, 0.
    let pointer = NSBezierPath()
    pointer.move(to: .zero)
    for corner in [NSPoint(x: 5.2, y: -16), NSPoint(x: 8.2, y: -8.8), NSPoint(x: 15.4, y: -5.8)] { pointer.line(to: corner) }
    pointer.close()
    pointer.lineJoinStyle = .round
    let move = NSAffineTransform()
    move.translateX(by: 395, yBy: size.height - 187)
    let placed = move.transform(pointer)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x5A0A20, 0.35); shadow.shadowBlurRadius = 4; shadow.shadowOffset = NSSize(width: 0, height: -1.5)
    shadow.set()
    NSColor.white.setStroke(); placed.lineWidth = 5; placed.stroke()
    NSGraphicsContext.restoreGraphicsState()
    color(0xFFD21F).set(); placed.lineWidth = 2; placed.stroke(); placed.fill()
}

func draw() {
    // Finder may write the icon names in black or white, so this pink keeps both readable.
    NSGradient(colors: [color(0xFF7A93), color(0xF4476B)])!.draw(in: NSRect(origin: .zero, size: size), angle: -90)

    // A soft light behind the icons.
    let light = NSPoint(x: size.width / 2, y: size.height - iconY)
    NSGradient(colors: [color(0xFFFFFF, 0.16), color(0xFFFFFF, 0)])!.draw(fromCenter: light, radius: 0, toCenter: light, radius: 340, options: [])

    // Fine dots, clearer towards the edges and gone behind the icons and the text.
    for x in stride(from: CGFloat(11), to: size.width, by: 22) {
        for y in stride(from: CGFloat(9), to: size.height, by: 22) {
            let distance = hypot((x - light.x) / 330, (y - light.y) / 240)
            color(0xFFFFFF, min(0.34, max(0, distance - 0.62) * 0.55)).setFill()
            NSBezierPath(ovalIn: NSRect(x: x - 1, y: y - 1, width: 2, height: 2)).fill()
        }
    }

    text("Drag Encore into Applications", size: 24, weight: .bold, color: color(0x16060B), top: 40)

    drawTrail()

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
