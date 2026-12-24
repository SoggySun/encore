// Draws the picture behind the icons in the disk image window: a concert, with the app and the folder in the spotlights.
// Usage: swift scripts/make_dmg_background.swift <output.tiff>
// The icon positions here must match scripts/dmg_settings.py.
import AppKit

// Taller than the window, so no edge shows when Finder adds or removes its path bar.
let size = NSSize(width: 660, height: 480)
let app = NSPoint(x: 175, y: 195), folder = NSPoint(x: 485, y: 195)   // from the top, like Finder counts

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func text(_ string: String, size points: CGFloat, weight: NSFont.Weight, color: NSColor, middle y: CGFloat) {
    let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: points, weight: weight), .foregroundColor: color])
    line.draw(at: NSPoint(x: (size.width - line.size().width) / 2, y: y - line.size().height / 2))
}

/// A beam of light from a lamp above the window: wider and fainter towards the floor.
func drawBeam(from lamp: NSPoint, to target: NSPoint, width: CGFloat, strength: CGFloat) {
    let beam = NSBezierPath()
    beam.move(to: NSPoint(x: lamp.x - 7, y: lamp.y)); beam.line(to: NSPoint(x: lamp.x + 7, y: lamp.y))
    beam.line(to: NSPoint(x: target.x + width / 2, y: target.y)); beam.line(to: NSPoint(x: target.x - width / 2, y: target.y))
    beam.close()
    NSGraphicsContext.saveGraphicsState()
    beam.addClip()
    NSGradient(colors: [color(0xFFB3C6, strength), color(0xFFB3C6, strength * 0.12)])!
        .draw(from: lamp, to: target, options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
    NSGraphicsContext.restoreGraphicsState()
}

/// The pool of light where a beam lands, under an icon.
func drawPool(under icon: NSPoint) {
    for (width, alpha) in [(210, 0.10), (164, 0.12), (118, 0.14)] as [(CGFloat, CGFloat)] {
        color(0xFFC4D2, alpha).setFill()
        NSBezierPath(ovalIn: NSRect(x: icon.x - width / 2, y: icon.y + 62 - width * 0.075, width: width, height: width * 0.15)).fill()
    }
}

/// How the app gets into the folder: a dashed trail with a loop in it, and a pointer at its end.
func drawTrail() {
    func at(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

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

    let pointer = NSBezierPath()
    pointer.move(to: at(395, 187))   // its tip
    for corner in [at(400.2, 203), at(403.2, 195.8), at(410.4, 192.8)] { pointer.line(to: corner) }
    pointer.close()
    pointer.lineJoinStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x3A0818, 0.45); shadow.shadowBlurRadius = 4; shadow.shadowOffset = NSSize(width: 0, height: -1.5)
    shadow.set()
    NSColor.white.setStroke(); pointer.lineWidth = 5; pointer.stroke()
    NSGraphicsContext.restoreGraphicsState()
    color(0xFFD21F).set(); pointer.lineWidth = 2; pointer.stroke(); pointer.fill()
}

/// One raised arm, from the shoulder to the hand.
func drawArm(from shoulder: NSPoint, elbow: NSPoint, hand: NSPoint, thickness: CGFloat) {
    let arm = NSBezierPath()
    arm.move(to: shoulder); arm.line(to: elbow); arm.line(to: hand)
    arm.lineWidth = thickness; arm.lineCapStyle = .round; arm.lineJoinStyle = .round
    arm.stroke()
    let r = thickness * 0.66
    NSBezierPath(ovalIn: NSRect(x: hand.x - r, y: hand.y - r * 1.5, width: 2 * r, height: 2.4 * r)).fill()
}

/// A row of people seen from behind. `top` is where their heads are.
/// `arms` has one letter per person: l, r or b for a left, right or both hands up, - for none.
func drawCrowd(top: CGFloat, start: CGFloat, spacing: CGFloat, scale: CGFloat, color tone: NSColor, arms: String) {
    tone.set()
    for (i, arm) in arms.enumerated() {
        let wobble = sin(CGFloat(i) * 2.4 + start)   // so nobody stands in an exact row
        let x = start + CGFloat(i) * spacing + wobble * 4, y = top + wobble * 6
        NSBezierPath(ovalIn: NSRect(x: x - 10 * scale, y: y, width: 20 * scale, height: 24 * scale)).fill()
        NSBezierPath(rect: NSRect(x: x - 5 * scale, y: y + 18 * scale, width: 10 * scale, height: 14 * scale)).fill()
        NSBezierPath(roundedRect: NSRect(x: x - 27 * scale, y: y + 28 * scale, width: 54 * scale, height: 200), xRadius: 21 * scale, yRadius: 19 * scale).fill()
        for side in [-1, 1] as [CGFloat] where arm == "b" || arm == (side < 0 ? "l" : "r") {
            drawArm(from: NSPoint(x: x + side * 18 * scale, y: y + 36 * scale), elbow: NSPoint(x: x + side * 25 * scale, y: y + 10 * scale),
                    hand: NSPoint(x: x + side * (23 + wobble * 4) * scale, y: y - 18 * scale), thickness: 8.5 * scale)
        }
    }
}

/// The ticket from the app icon, held up by somebody in the crowd.
func drawTicket(at center: NSPoint, width: CGFloat) {
    func hole(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: 96), cornerWidth: 48, cornerHeight: 48, transform: nil)
    }
    let ticket = CGPath(roundedRect: CGRect(x: 0, y: 0, width: 612, height: 532), cornerWidth: 54, cornerHeight: 54, transform: nil)
        .subtracting(hole(156, -48, 96)).subtracting(hole(156, 484, 96))        // where it tears
        .subtracting(hole(340, 138, 400)).subtracting(hole(340, 298, 400))      // what makes it an E
    let page = NSGraphicsContext.current!.cgContext
    page.saveGState()
    page.translateBy(x: center.x, y: center.y); page.rotate(by: -0.16)
    page.scaleBy(x: width / 612, y: width / 612); page.translateBy(x: -306, y: -266)
    page.setShadow(offset: .zero, blur: 14, color: color(0xFFFFFF, 0.55).cgColor)
    page.setFillColor(NSColor.white.cgColor)
    page.addPath(ticket); page.fillPath()
    page.restoreGState()
}

func draw() {
    // The hall: dark above, bright on stage. Finder writes the icon names in black or white, so the stage keeps both readable.
    NSGradient(colorsAndLocations: (color(0xA3123F), 0), (color(0xE0305F), 0.34), (color(0xEE5A7F), 0.62), (color(0xE24A71), 1))!
        .draw(in: NSRect(origin: .zero, size: size), angle: 90)

    drawBeam(from: NSPoint(x: 40, y: -30), to: NSPoint(x: 300, y: 420), width: 150, strength: 0.13)
    drawBeam(from: NSPoint(x: 620, y: -30), to: NSPoint(x: 360, y: 420), width: 150, strength: 0.13)
    drawBeam(from: NSPoint(x: 205, y: -40), to: NSPoint(x: app.x, y: app.y + 66), width: 200, strength: 0.34)
    drawBeam(from: NSPoint(x: 455, y: -40), to: NSPoint(x: folder.x, y: folder.y + 66), width: 200, strength: 0.34)
    drawPool(under: app)
    drawPool(under: folder)

    text("Drag Encore into Applications", size: 24, weight: .bold, color: .white, middle: 56)
    drawTrail()

    drawCrowd(top: 326, start: 6, spacing: 41, scale: 0.72, color: color(0xB52A54), arms: "-r--l-b--r-l--r-l")
    drawTicket(at: NSPoint(x: 351, y: 311), width: 27)
    drawCrowd(top: 344, start: -8, spacing: 54, scale: 1, color: color(0x3D0D20), arms: "l--b--r--l-b--")
    color(0x3D0D20).setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 388, width: size.width, height: 92)).fill()   // the front row stands close together, behind the words
    text("Then open it from Applications or Spotlight.", size: 13, weight: .medium, color: color(0xFFE3EA), middle: 404)
}

// One picture at normal size and one at double size, for Retina screens.
let picture = NSImage(size: size)
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    let page = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
    page.translateBy(x: 0, y: size.height); page.scaleBy(x: 1, y: -1)   // y counts down from the top
    NSGraphicsContext.current = NSGraphicsContext(cgContext: page, flipped: true)
    draw()
    picture.addRepresentation(bitmap)
}
try! picture.tiffRepresentation(using: .lzw, factor: 0)!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
