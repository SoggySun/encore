// The ten designs of the app: their names, colours and lettering.
// How each one draws a song, a cover or a mood is in ThemedParts.swift.

import SwiftUI

/// A design for the whole app. Classic is Encore's look from before the themes.
enum AppTheme: String, CaseIterable, Identifiable {
    case classic = "Classic"
    case headliner = "Headliner", setlist = "Setlist", accordion = "Accordion", flyer = "Flyer", vinyl = "Vinyl"
    case mixtape = "Mixtape", sticker = "Sticker", bubble = "Bubble", backstage = "Backstage", sampler = "Sampler"

    var id: String { rawValue }

    /// One line about it, shown in Settings.
    var blurb: String {
        switch self {
        case .classic: return "Encore as it was"
        case .headliner: return "One album in huge letters"
        case .setlist: return "Every title a line of colour"
        case .accordion: return "One card open, the rest folded"
        case .flyer: return "Gig posters taped to a wall"
        case .vinyl: return "Sleeves, records, a turntable"
        case .mixtape: return "Cassettes with written labels"
        case .sticker: return "Covers and words as stickers"
        case .bubble: return "Everything round"
        case .backstage: return "Passes on straps"
        case .sampler: return "A drum machine full of pads"
        }
    }

    /// The colours the theme comes with. To try another set, name it here.
    var colours: ThemePalette {
        switch self {
        case .classic, .headliner, .accordion: return .cherry
        case .setlist, .sampler: return .cobalt
        case .flyer, .bubble: return .ember
        case .vinyl, .backstage: return .pine
        case .mixtape, .sticker: return .lagoon
        }
    }

    /// Big lettering. Mixtape is written by hand; the others use poster letters.
    func poster(_ size: CGFloat) -> Font { Font(posterNS(size)) }

    func posterNS(_ size: CGFloat) -> NSFont {
        let name = self == .mixtape ? "MarkerFelt-Thin" : "AvenirNextCondensed-Heavy"
        return NSFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .heavy)
    }
}

/// The colours of a theme. Every colour knows its light and its dark version.
struct ThemePalette: Equatable {
    let id: String
    /// The page, from top to bottom.
    let page: Color, pageLow: Color
    /// A deep block that carries white text.
    let block: Color
    /// A bright block behind the biggest title (deep in dark mode, so it doesn't glare).
    let bright: Color
    /// Buttons, the playing song, switches.
    let accent: Color
    /// Colours for big words, used in turn.
    let words: [Color]

    static func == (a: ThemePalette, b: ThemePalette) -> Bool { a.id == b.id }

    static let cherry = ThemePalette("cherry", page: ("#FBDDE5", "#1A0A10"), low: ("#F6C5D2", "#0D0508"),
                                     block: ("#C01F54", "#471024"), bright: ("#FF5C86", "#6E1B36"), accent: ("#B50F3F", "#E15177"),
                                     words: [("#B50F3F", "#D68498"), ("#7A4A00", "#D6A849"), ("#A3361A", "#D6896B")])
    static let cobalt = ThemePalette("cobalt", page: ("#DAE4FC", "#0B1020"), low: ("#BFD0F8", "#05080F"),
                                     block: ("#3558DB", "#182657"), bright: ("#FFC52E", "#5E4508"), accent: ("#1D3FB0", "#E1AE28"),
                                     words: [("#1D3FB0", "#D6AB3A"), ("#A81448", "#D6849B"), ("#0B5C8C", "#78B4D6")])
    static let ember = ThemePalette("ember", page: ("#FCE3D0", "#1A0E08"), low: ("#F7CCAC", "#0C0603"),
                                    block: ("#B8430C", "#481C08"), bright: ("#FFA62B", "#663A06"), accent: ("#A8380A", "#E19226"),
                                    words: [("#A8380A", "#D6A141"), ("#8C1D3F", "#D6958B"), ("#6E4A00", "#D6BB98")])
    static let pine = ThemePalette("pine", page: ("#DDEDD6", "#0A150E"), low: ("#C3DEB9", "#040A06"),
                                   block: ("#1F7A4B", "#123823"), bright: ("#FF9CBD", "#632E44"), accent: ("#A8174F", "#E189A6"),
                                   words: [("#A8174F", "#D68BA5"), ("#6B5300", "#CFB551"), ("#1C6B3C", "#8CC27E")])
    static let lagoon = ThemePalette("lagoon", page: ("#D3ECE8", "#091719"), low: ("#B7DFD9", "#040B0C"),
                                     block: ("#0E7C78", "#0F3B3B"), bright: ("#FF7D5C", "#6E2D1F"), accent: ("#B8371A", "#E16E51"),
                                     words: [("#B8371A", "#D67459"), ("#7A5200", "#D6B056"), ("#0A6A62", "#5ABFAC")])

    private init(_ id: String, page: (String, String), low: (String, String), block: (String, String),
                 bright: (String, String), accent: (String, String), words: [(String, String)]) {
        self.id = id
        self.page = Color(light: page.0, dark: page.1)
        self.pageLow = Color(light: low.0, dark: low.1)
        self.block = Color(light: block.0, dark: block.1)
        self.bright = Color(light: bright.0, dark: bright.1)
        self.accent = Color(light: accent.0, dark: accent.1)
        self.words = words.map { Color(light: $0.0, dark: $0.1) } + [Color(light: "#17131A", dark: "#B8B3B5")]
    }

    /// A whole set made from one colour: the accent chosen in Settings.
    init(from accent: Color) {
        let c = NSColor(accent).usingColorSpace(.sRGB) ?? NSColor(srgbRed: 1, green: 0.2, blue: 0.4, alpha: 1)
        let h = c.hueComponent
        let grey: CGFloat = c.saturationComponent < 0.15 ? 0.12 : 1
        // The second colour sits a little further round the colour wheel; for blues, on the other side.
        let h2 = (h + (h > 0.42 && h < 0.72 ? 0.5 : 0.07)).truncatingRemainder(dividingBy: 1)
        func pair(_ hue: CGFloat, light: (s: CGFloat, l: CGFloat), dark: (s: CGFloat, l: CGFloat)) -> Color {
            Color(light: NSColor(hue: hue, saturation: light.s * grey, lightness: light.l),
                  dark: NSColor(hue: hue, saturation: dark.s * grey, lightness: dark.l))
        }
        id = "accent-\(c.redComponent)-\(c.greenComponent)-\(c.blueComponent)"
        page = pair(h, light: (0.7, 0.91), dark: (0.45, 0.065))
        pageLow = pair(h, light: (0.65, 0.84), dark: (0.45, 0.032))
        block = pair(h, light: (0.7, 0.33), dark: (0.62, 0.17))
        bright = pair(h2, light: (0.95, 0.68), dark: (0.7, 0.24))
        self.accent = pair(h, light: (0.8, 0.3), dark: (0.75, 0.62))
        words = [pair(h, light: (0.8, 0.3), dark: (0.7, 0.68)), pair(h2, light: (0.9, 0.24), dark: (0.7, 0.68)),
                 pair((h + 0.5).truncatingRemainder(dividingBy: 1), light: (0.8, 0.24), dark: (0.45, 0.64)),
                 Color(light: "#17131A", dark: "#B8B3B5")]
    }
}

/// The theme and its colours, handed down to every view: `@Environment(\.look) private var look`.
struct ThemeLook: Equatable {
    var theme: AppTheme = .classic
    var palette: ThemePalette = .cherry
    var isClassic: Bool { theme == .classic }
}

private struct ThemeLookKey: EnvironmentKey { static let defaultValue = ThemeLook() }
extension EnvironmentValues {
    var look: ThemeLook {
        get { self[ThemeLookKey.self] }
        set { self[ThemeLookKey.self] = newValue }
    }
}

// MARK: - Colour helpers

extension Color {
    /// A colour with one version for light mode and one for dark mode.
    init(light: NSColor, dark: NSColor) {
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
    }

    init(light: String, dark: String) {
        self.init(light: NSColor(Color(hex: light) ?? .gray), dark: NSColor(Color(hex: dark) ?? .gray))
    }

    /// Text on a bright colour in light mode.
    static let ink = Color(hex: "#17131A")!
}

extension NSColor {
    /// Hue, saturation and lightness, each 0…1 (as in CSS; AppKit only has brightness).
    convenience init(hue: CGFloat, saturation s: CGFloat, lightness l: CGFloat) {
        let v = l + s * min(l, 1 - l)
        self.init(colorSpace: .sRGB, hue: hue, saturation: v == 0 ? 0 : 2 * (1 - l / v), brightness: v, alpha: 1)
    }

    /// How light it looks, 0…1 (WCAG relative luminance).
    var luminance: CGFloat {
        let c = usingColorSpace(.sRGB) ?? self
        func linear(_ x: CGFloat) -> CGFloat { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
    }

    /// The same colour, made darker until it's no lighter than `most`, so white text stays readable on it.
    func calmed(to most: CGFloat) -> NSColor {
        var c = usingColorSpace(.sRGB) ?? self
        while c.luminance > most, let darker = c.blended(withFraction: 0.08, of: .black) { c = darker }
        return c
    }
}
