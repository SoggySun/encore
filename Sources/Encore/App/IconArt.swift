import AppKit
import CoreGraphics

/// The app icon artwork: the ticket (Encore's logo) and four other symbols, all drawn the same way: a shape
/// in front and its copy behind, like the two tickets. They come in several looks that match macOS's icon
/// styles (Default light/dark, Clear, Tinted) plus Pink, Graphite, Silver and Red.
/// Shared by the Dock icon and Settings (App/AppIcon.swift) and the Finder icon
/// (scripts/make_icon.swift). The symbols are drawn here on a 1024-unit grid (no SF
/// Symbols: their licence doesn't allow them in app icons).
enum IconSymbol: String, CaseIterable, Identifiable, Sendable {
    case ticket = "Ticket", spotlight = "Spotlight", note = "Note", cutout = "Cut-out", wave = "Wave"
    var id: String { rawValue }
}

enum IconLook: String, CaseIterable, Sendable {
    case pink, dark, pearl, graphite, silver, red, clearDark, clearLight, tintedDark, tintedLight
}

enum IconArt {
    private static let cs = CGColorSpace(name: CGColorSpace.displayP3)!

    // MARK: Looks

    private struct Palette {
        var tileShadow: CGFloat = 0.32, tileRim: CGFloat = 1, clear = false
    }

    private static func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: cs, components: [CGFloat((hex >> 16) & 0xff) / 255, CGFloat((hex >> 8) & 0xff) / 255, CGFloat(hex & 0xff) / 255, a])!
    }
    private static func mix(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
        let x = a.converted(to: cs, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        let y = b.converted(to: cs, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        return CGColor(colorSpace: cs, components: (0..<4).map { x[$0] + (y[$0] - x[$0]) * t })!
    }

    private static func palette(_ look: IconLook) -> Palette {
        switch look {
        case .pearl, .silver: return Palette(tileShadow: 0.26)
        case .tintedLight: return Palette(tileShadow: 0.24)
        case .clearDark: return Palette(tileShadow: 0.18, tileRim: 1.2, clear: true)
        case .clearLight: return Palette(tileShadow: 0.14, tileRim: 1.2, clear: true)
        default: return Palette()
        }
    }

    /// The colours: the tile, the shape in front and the one behind it.
    private static func colors(_ look: IconLook, tint: CGColor) -> (tile: (CGColor, CGColor), front: (CGColor, CGColor), back: (CGColor, CGColor)) {
        let pink = (c(0xff6e93), c(0xee2459)), ink = (c(0x2b2430), c(0x121015))
        let white = c(0xffffff), black = c(0x000000)
        switch look {
        case .pink: return (pink, (white, c(0xfbe6eb)), ink)
        case .dark: return ((c(0x322b38), c(0x141117)), (white, c(0xf3e9ec)), pink)
        case .pearl: return ((white, c(0xefe9ec)), pink, ink)
        case .graphite: return ((c(0x48484d), c(0x26262a)), (white, c(0xe6e6e9)), (c(0x8e8e94), c(0x6c6c72)))
        case .silver: return ((c(0xf7f7f8), c(0xd9d9dd)), (c(0x3a3a3f), c(0x1c1c1f)), (c(0xb4b4ba), c(0x98989e)))
        case .red: return ((c(0xf23d47), c(0xb5142b)), (white, c(0xfbe6e8)), (c(0x7a0c1c), c(0x540612)))
        case .clearDark: return ((c(0xffffff, 0.22), c(0xffffff, 0.08)), (white, c(0xffffff, 0.94)), (c(0xffffff, 0.42), c(0xffffff, 0.28)))
        case .clearLight: return ((c(0xffffff, 0.62), c(0xffffff, 0.36)), (white, c(0xffffff, 0.96)), (c(0x1c1c1f, 0.69), c(0x1c1c1f, 0.59)))
        case .tintedDark: return ((mix(c(0x1c1c1f), tint, 0.32), mix(c(0x0e0e10), tint, 0.12)), (mix(tint, white, 0.55), mix(tint, white, 0.25)),
                                  (mix(tint, black, 0.25), mix(tint, black, 0.45)))
        case .tintedLight: return ((mix(white, tint, 0.12), mix(c(0xf1f0ee), tint, 0.26)), (mix(tint, white, 0.25), tint),
                                   (mix(tint, black, 0.3), mix(tint, black, 0.5)))
        }
    }

    // MARK: Rendering

    /// The finished icon (square, transparent around the tile), `size` pixels.
    static func cgImage(symbol: IconSymbol, look: IconLook, size: Int, tint: CGColor? = nil) -> CGImage? {
        let tint = tint ?? c(0xff3b54)
        return art(symbol, size, look: look, tint: tint).flatMap { tile($0, S: CGFloat(size), palette: palette(look)) }
    }

    static func nsImage(symbol: IconSymbol, look: IconLook, size: Int, tint: CGColor? = nil) -> NSImage? {
        guard let cg = cgImage(symbol: symbol, look: look, size: size, tint: tint) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: size, height: size))
    }

    /// The squircle tile (Apple's grid: 9.8 % inset), its drop shadow, the art and a light rim.
    private static func tile(_ art: CGImage, S: CGFloat, palette p: Palette) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let k = S / 1024
        let t = CGRect(x: 0, y: 0, width: S, height: S).insetBy(dx: S * 0.098, dy: S * 0.098)
        let shape = CGPath(roundedRect: t, cornerWidth: t.width * 0.225, cornerHeight: t.width * 0.225, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12 * k), blur: 30 * k, color: c(0x000000, p.tileShadow))
        ctx.addPath(shape); ctx.setFillColor(c(0x000000, p.clear ? 0.02 : 1)); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape); ctx.clip()
        if p.clear { ctx.clear(t) }   // clear tiles: only the glass, no solid underlay
        ctx.draw(art, in: t)
        ctx.restoreGState()
        // Rim: bright at the top, fading round the sides.
        ctx.saveGState()
        let inset = 2 * k
        ctx.addPath(CGPath(roundedRect: t.insetBy(dx: inset, dy: inset), cornerWidth: t.width * 0.225 - inset,
                           cornerHeight: t.width * 0.225 - inset, transform: nil))
        ctx.setLineWidth(max(1, 4 * k)); ctx.replacePathWithStrokedPath(); ctx.clip()
        let a = min(1, 0.5 * p.tileRim)
        let g = CGGradient(colorsSpace: cs, colors: [c(0xffffff, a), c(0xffffff, 0.06 * p.tileRim), c(0xffffff, 0.2 * p.tileRim)] as CFArray,
                           locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: t.midX, y: t.maxY), end: CGPoint(x: t.midX, y: t.minY), options: [])
        ctx.restoreGState()
        return ctx.makeImage()
    }

    // MARK: Ticket (1024-unit grid, y down)

    /// The ticket in front: notches where it tears, a row of dots, and two slots that make it an E.
    static let ticketFront = place(notched.subtracting(slots).subtracting(tearDots))
    /// The second ticket, behind it: that one is the encore. It shows by the same amount on top and on the right.
    static let ticketBack = place(notched.union(moved(notched, CGAffineTransform(translationX: 78, y: -78))))
    /// Only the front ticket, without the dots: for the menu bar and other tiny sizes.
    static let ticketSmall = place(notched.subtracting(slots))

    private static func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect { CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r) }
    private static func moved(_ path: CGPath, _ by: CGAffineTransform) -> CGPath { var t = by; return path.copy(using: &t)! }
    private static func shape(_ build: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); build(p); return p }
    private static let notched = CGPath(roundedRect: CGRect(x: 196, y: 246, width: 612, height: 532), cornerWidth: 54, cornerHeight: 54, transform: nil)
        .subtracting(shape { p in for y in [246, 778] as [CGFloat] { p.addEllipse(in: dot(400, y, 48)) } })
    private static let slots = shape { p in
        for y in [384, 544] as [CGFloat] { p.addRoundedRect(in: CGRect(x: 536, y: y, width: 400, height: 96), cornerWidth: 48, cornerHeight: 48) }
    }
    private static let tearDots = shape { p in for y in stride(from: CGFloat(372), through: 652, by: 70) { p.addEllipse(in: dot(400, y, 18)) } }

    /// Tilts the pair and centres it on the grid.
    private static func place(_ path: CGPath) -> CGPath {
        moved(path, CGAffineTransform(translationX: 512, y: 516).rotated(by: -9 * .pi / 180).scaledBy(x: 0.95, y: 0.95).translatedBy(x: -541, y: -473))
    }

    // MARK: The other symbols (same grid, same tilt, each with its own copy behind)

    /// The front shape of a symbol and the shape behind it.
    private static func shapes(_ symbol: IconSymbol) -> (front: CGPath, back: CGPath) {
        switch symbol {
        case .ticket: return (ticketFront, ticketBack)
        case .spotlight: return pair(letterE)
        case .note: return pair(note)
        case .cutout: return pair(CGPath(ellipseIn: dot(512, 512, 300), transform: nil).subtracting(moved(note, CGAffineTransform(translationX: 512, y: 512).scaledBy(x: 0.62, y: 0.62).translatedBy(x: -530, y: -512))),
                                  behind: CGPath(ellipseIn: dot(512, 512, 300), transform: nil))
        case .wave: return pair(wave)
        }
    }

    /// Tilts a shape like the ticket, centres it with its copy, and puts that copy up and to the right.
    private static func pair(_ shape: CGPath, behind: CGPath? = nil) -> (front: CGPath, back: CGPath) {
        let by: CGFloat = 62, box = shape.boundingBoxOfPath
        let tilt = CGAffineTransform(translationX: 512, y: 516).rotated(by: -9 * .pi / 180).translatedBy(x: -box.midX - by / 2, y: -box.midY + by / 2)
        let back = behind ?? shape
        return (moved(shape, tilt), moved(back.union(moved(back, CGAffineTransform(translationX: by, y: -by))), tilt))
    }

    /// A line with round ends, as a filled shape.
    private static func stroke(_ width: CGFloat, _ build: (CGMutablePath) -> Void) -> CGPath {
        shape(build).copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }

    /// Encore's first logo: the e with its spotlight.
    private static let letterE = stroke(118) { p in
        p.move(to: CGPoint(x: 300, y: 500)); p.addLine(to: CGPoint(x: 700, y: 500))
        p.addArc(center: CGPoint(x: 500, y: 500), radius: 200, startAngle: 0, endAngle: -288 * .pi / 180, clockwise: true)
    }.union(CGPath(ellipseIn: dot(750, 694, 74), transform: nil))

    /// Two notes joined by a beam.
    private static let note = stroke(76) { p in
        p.move(to: CGPoint(x: 404, y: 690)); p.addLine(to: CGPoint(x: 404, y: 318))
        p.addLine(to: CGPoint(x: 718, y: 262)); p.addLine(to: CGPoint(x: 718, y: 634))
        p.addLine(to: CGPoint(x: 718, y: 330)); p.addLine(to: CGPoint(x: 404, y: 386))   // the beam's lower edge
    }
     .union(CGPath(ellipseIn: CGRect(x: 238, y: 604, width: 204, height: 172), transform: nil))
     .union(CGPath(ellipseIn: CGRect(x: 552, y: 548, width: 204, height: 172), transform: nil))

    /// Five sound bars.
    private static let wave = stroke(84) { p in
        for (i, half) in ([90, 190, 270, 160, 70] as [CGFloat]).enumerated() {
            let x = 512 + CGFloat(i - 2) * 136
            p.move(to: CGPoint(x: x, y: 512 - half + 42)); p.addLine(to: CGPoint(x: x, y: 512 + half - 42))
        }
    }

    /// The whole tile's artwork, `size` pixels: background, the shape behind, and the shape in front with its shadow.
    private static func art(_ symbol: IconSymbol, _ size: Int, look: IconLook, tint: CGColor) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let k = CGFloat(size) / 1024, colors = colors(look, tint: tint), shapes = shapes(symbol)
        ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: k, y: -k)   // y down, like the paths
        func fill(_ path: CGPath, _ pair: (CGColor, CGColor)) {
            let box = path.boundingBoxOfPath
            ctx.saveGState()
            ctx.addPath(path); ctx.clip()
            ctx.drawLinearGradient(CGGradient(colorsSpace: cs, colors: [pair.0, pair.1] as CFArray, locations: nil)!,
                                   start: CGPoint(x: 0, y: box.minY), end: CGPoint(x: 0, y: box.maxY), options: [])
            ctx.restoreGState()
        }
        fill(CGPath(rect: CGRect(x: 0, y: 0, width: 1024, height: 1024), transform: nil), colors.tile)
        fill(shapes.back, colors.back)
        ctx.setShadow(offset: CGSize(width: 0, height: -17 * k), blur: 42 * k, color: c(0x000000, look == .clearLight ? 0.28 : 0.45))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        fill(shapes.front, colors.front)
        ctx.endTransparencyLayer()
        return ctx.makeImage()
    }
}
