// The colours a themed page is drawn with, worked out for light or dark mode.

import SwiftUI

/// A theme's colours for the moment. Pages get this as `t`.
@MainActor
struct Tones {
    let dark: Bool
    /// The page, from top to bottom.
    let page: NSColor, pageLow: NSColor
    /// A deep block that carries white text, and a bright one.
    let deep: NSColor, bright: NSColor
    /// The bright pill behind whatever is chosen. Its text is always `Color.ink`.
    let pill: NSColor
    /// Colours for big words, used in turn. The first one also marks what is on.
    let words: [NSColor]

    init(_ palette: ThemePalette, dark: Bool) {
        self.dark = dark
        func resolved(_ c: Color, dark: Bool) -> NSColor {
            var out = NSColor.gray
            NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance { out = NSColor(c).usingColorSpace(.sRGB) ?? .gray }
            return out
        }
        page = resolved(palette.page, dark: dark); pageLow = resolved(palette.pageLow, dark: dark)
        deep = resolved(palette.block, dark: dark); bright = resolved(palette.bright, dark: dark)
        let vivid = resolved(palette.bright, dark: false)
        pill = dark ? vivid.mixed(with: .black, 0.12) : vivid
        words = palette.words.map { resolved($0, dark: dark) }
    }

    /// Text on the page, quieter text, and thin fills and lines.
    var ink: Color { dark ? Color(hex: "#E6E1E3")! : .ink }
    var dim: Color { base.opacity(0.76) }
    var soft: Color { base.opacity(0.12) }
    var line: Color { base.opacity(0.16) }
    private var base: Color { dark ? Color(hex: "#ECE6E9")! : .ink }
    /// Marks what is on or playing.
    var accent: Color {
        guard dark else { return word(0) }
        // As big words the colour is a little dimmer; small marks take it at full strength.
        let c = words[0].usingColorSpace(.sRGB) ?? words[0]
        return Color(nsColor: NSColor(srgbRed: min(1, c.redComponent / 0.84), green: min(1, c.greenComponent / 0.84), blue: min(1, c.blueComponent / 0.84), alpha: 1))
    }
    func word(_ i: Int) -> Color { Color(nsColor: words[((i % words.count) + words.count) % words.count]) }

    /// White, a little calmer in a dark room: as text and as a button.
    var white: Color { dark ? Color(hex: "#EDE8EA")! : .white }
    var whiteFill: Color { dark ? Color(hex: "#D9D3D6")! : .white }
    /// A see-through button on a coloured block.
    var veil: Color { dark ? .white.opacity(0.17) : .black.opacity(0.24) }

    /// The text colour that reads on `c`: white, or ink on a bright colour.
    func on(_ c: NSColor) -> Color { carriesWhite(c) ? white : .ink }
    func carriesWhite(_ c: NSColor) -> Bool { 1.05 / (c.luminance + 0.05) >= 3.6 }

    /// Dark mode: no big area may be lighter than `most`, so the page doesn't glare.
    func calm(_ c: NSColor, _ most: CGFloat = 0.075) -> NSColor { dark ? c.calmed(to: most) : c }

    /// The body of a player or a small window, in the colour of the cover that plays.
    func body(_ cover: NSColor) -> NSColor { cover.calmed(to: 0.06).mixed(with: .black, 0.3) }
    func paleBody(_ cover: NSColor) -> NSColor { dark ? body(cover) : cover.mixed(with: .white, 0.8) }
    func panel(_ cover: NSColor) -> NSColor { dark ? cover.calmed(to: 0.06).mixed(with: .black, 0.24) : cover.mixed(with: .white, 0.9) }
}

extension NSColor {
    func mixed(with other: NSColor, _ part: CGFloat) -> NSColor {
        (usingColorSpace(.sRGB) ?? self).blended(withFraction: part, of: other) ?? self
    }
    convenience init(hex: String) { self.init(Color(hex: hex) ?? .gray) }
    var color: Color { Color(nsColor: self) }
}

extension ThemeLook {
    /// The colours for a mode: `let t = look.tones(scheme)`.
    @MainActor func tones(_ scheme: ColorScheme) -> Tones {
        let dark = scheme == .dark, key = "\(palette.id)|\(dark)"
        if let hit = Self.made[key] { return hit }
        let t = Tones(palette, dark: dark)
        Self.made[key] = t
        return t
    }
    @MainActor private static var made: [String: Tones] = [:]
}
