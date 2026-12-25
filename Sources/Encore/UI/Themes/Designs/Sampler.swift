// Sampler: a drum machine. Every pad plays something, and the first pads of a page have a key on your keyboard.
// The mock-up it follows is branding/themes/Sampler/theme.js.

import SwiftUI

// MARK: - Pads

private extension Tones {
    /// A rubber pad: lighter at the top, with a bright upper edge and a dark lower one `deep` points high.
    func rubber(_ c: NSColor, deep: CGFloat = 3) -> some ShapeStyle {
        LinearGradient(stops: [.init(color: c.mixed(with: .white, dark ? 0.08 : 0.26).color, location: 0), .init(color: c.color, location: 0.6)],
                       startPoint: UnitPoint(x: 0.42, y: 0), endPoint: UnitPoint(x: 0.58, y: 1))
            .shadow(.inner(color: .white.opacity(dark ? 0.18 : 0.55), radius: 0, y: 1.5))
            .shadow(.inner(color: .black.opacity(dark ? 0.24 : 0.12), radius: 0, y: -deep))
    }
}

/// The edge of a pad: a soft shadow, or a bright ring and a glow while it is lit.
private struct PadEdge: ViewModifier {
    let radius: CGFloat, lit: Bool
    var ring: CGFloat? = nil
    let t: Tones
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), ring = ring ?? (t.dark ? 3 : 4)
        content.clipShape(shape)
            .overlay { if lit { RoundedRectangle(cornerRadius: radius + ring, style: .continuous).strokeBorder(t.pill.color, lineWidth: ring).padding(-ring) } }
            .background {
                if lit { shape.fill(t.bright.color).padding(t.dark ? -2 : -8).blur(radius: t.dark ? 12 : 20) } else { shape.fill(.black).shadow(color: .black.opacity(0.2), radius: 7, y: 6) }
            }
    }
}

/// The dancing bars in the colour of the text around them.
private struct PadBars: View {
    let colour: Color
    var body: some View { colour.frame(width: 16, height: 16).mask { Bars() } }
}

/// What a pad looks like: a cover or the colour of a mood, its key, and its name.
private struct PadFace: View {
    let item: MediaItem
    var sub = ""
    let key: String
    let w: CGFloat, h: CGFloat
    /// The colour of a mood pad, and how large its name is.
    var fill: NSColor? = nil
    var big: CGFloat? = nil, lines = 1, low: CGFloat = 5
    let lit: Bool
    let t: Tones
    private var night: Color { Color(hex: "#0A060C")! }

    var body: some View {
        let mood = fill ?? (item.kind == .mood ? Moods.colour(item.title, tile: item.tileColor, t) : nil), text = mood.map(t.on) ?? t.white
        Board(w: w, h: h) {
            if let mood {
                MoodPicture(title: item.title, colour: mood)
                if let icon = Moods.icon(item.title) ?? (item.id == "surprise" ? "Surprise me" : nil) { Icon(icon, 28).at(w - 40, 10) }
            } else {
                Cover(item.thumbnail, w, h, focus: 0.35, symbol: item.kind == .artist ? "person.fill" : "music.note")
                LinearGradient(stops: [.init(color: .clear, location: 0.25), .init(color: night.opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom)
            }
            Text(key).letters(13, .bold).padding(.horizontal, 7).frame(minWidth: 25).frame(height: 25)
                .background(mood == nil ? night.opacity(0.7) : text == .ink ? .white.opacity(0.6) : .black.opacity(0.24), in: RoundedRectangle(cornerRadius: 8, style: .continuous)).at(9, 9)
            if lit, mood == nil { PadBars(colour: t.white).frame(width: 28, height: 25).background(night.opacity(0.7), in: RoundedRectangle(cornerRadius: 8, style: .continuous)).at(w - 38, 9) }
            VStack(alignment: .leading, spacing: 0) {
                if mood != nil { FitText(text: item.title, size: big ?? min(44, h * 0.3), lines: lines, colour: text) } else { FitText(text: item.title, size: 15, letters: .plain(.bold), colour: text) }
                if !sub.isEmpty { Text(sub).letters(12.5).lineLimit(1).opacity(0.88) }
            }
            .at(12, 0, w: w - 21, h: h - (mood != nil ? low : sub.isEmpty ? 9 : 8), .bottomLeading)
        }
        .paint(text).modifier(PadEdge(radius: min(22, h * 0.15), lit: lit, t: t))
    }
}

/// Something to click that lights up while it is pressed, and while its music plays.
private struct Press<Face: View>: View {
    let item: MediaItem
    var list: [MediaItem] = []
    @ViewBuilder let face: (Bool) -> Face
    @GestureState private var down = false
    var body: some View {
        ItemButton(item: item, list: list) { on in face(on || down || fromAlbum) }
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($down) { _, pressed, _ in pressed = true })
    }
    /// The song that plays is from this album.
    private var fromAlbum: Bool { item.browseId != nil && PlayerController.shared.current?.album?.browseId == item.browseId }
}

/// Gives a pad its key on the keyboard. It waits while the player covers the page.
private struct PadKey: View {
    let key: String
    let action: () -> Void
    @ObservedObject private var prefs = Prefs.shared
    var body: some View {
        if prefs.singleKeyShortcuts, let k = key.lowercased().first {
            Button("") { if !AppModel.shared.showNowPlaying { action() } }.keyboardShortcut(KeyEquivalent(k), modifiers: []).opacity(0).accessibilityHidden(true)
        }
    }

    /// The keys as the pads show them. One that already has a job in Encore (S is Shuffle) is left out for a free one.
    @MainActor static func row(_ keys: String) -> [String] {
        let store = ShortcutStore.shared, taken = Set(ShortcutAction.allCases.compactMap { store.combo($0) }.filter { !$0.hasModifiers }.map { $0.key.uppercased() })
        var spare = "7890UIOPKLJM".map(String.init).filter { !taken.contains($0) && !keys.contains($0) }
        return keys.map(String.init).map { taken.contains($0) && !spare.isEmpty ? spare.removeFirst() : $0 }
    }
    /// The number keys 1 to 9 and 0; pads after the tenth have none.
    static func number(_ k: Int) -> String? { k < 9 ? "\(k + 1)" : k == 9 ? "0" : nil }
}

// MARK: - The colours of a cover, and the made-up waves

private extension ImageLoader {
    /// A cover shrunk to 4 x 4 dots, a little stronger: the colours of sixteen pads.
    func padColours(_ url: URL) async -> [NSColor] {
        guard let img = await cgImage(for: Thumbs.sized(url, px: 256), maxPixel: 256) else { return [] }
        var dots = [UInt8](repeating: 0, count: 32 * 32 * 4)
        dots.withUnsafeMutableBytes { room in
            guard let c = CGContext(data: room.baseAddress, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            c.draw(img, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        }
        /// The mean of one of the 16 squares of 8 x 8 dots; `part` is red, green or blue.
        func mean(_ k: Int, _ part: Int) -> CGFloat {
            let sum = (0..<64).reduce(0) { $0 + Int(dots[((k / 4 * 8 + $1 / 8) * 32 + k % 4 * 8 + $1 % 8) * 4 + part]) }
            return CGFloat(sum) / 64 / 255
        }
        return (0..<16).map { k in
            let rgb = (0..<3).map { mean(k, $0) }, grey = 0.3 * rgb[0] + 0.59 * rgb[1] + 0.11 * rgb[2]
            let strong = rgb.map { clamp(0, (grey + ($0 - grey) * 1.33) * 0.985, 1) }
            return NSColor(srgbRed: strong[0], green: strong[1], blue: strong[2], alpha: 1)
        }
    }
}

/// Gives its content sixteen colours taken from a cover.
private struct WithPadColours<Content: View>: View {
    let url: URL?
    /// The colour until the cover is there.
    let spare: NSColor
    @ViewBuilder let content: ([NSColor]) -> Content
    @State private var colours: [NSColor] = []
    var body: some View {
        content(colours.isEmpty ? Array(repeating: spare, count: 16) : colours)
            .task(id: url) { if let url { colours = await ImageLoader.shared.padColours(url) } else { colours = [] } }
    }
}

/// Bars that look like a sound. They are only a decoration, NOT the real sound of a song:
/// their heights are worked out from a number (see `madeUp(from:)`), so the same song always gets the same bars.
private struct DecorationWave: Shape {
    let number: Int
    /// The fixed number that belongs to a song's id.
    static func madeUp(from id: String) -> DecorationWave { DecorationWave(number: steadyNumber(id, below: 997)) }

    func path(in r: CGRect) -> Path {
        let n = max(3, Int(r.width / 6)), k = Double(number)
        return Path { p in
            for i in 0..<n {
                let x = Double(i) / Double(n - 1), chance = abs(sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1)
                let swell = 0.45 + 0.55 * abs(sin(x * Double(5 + number % 4) + k)), ends = min(1, x * 9 + 0.25, (1 - x) * 7 + 0.2)
                let half = clamp(0.12, (0.3 + 0.7 * chance) * swell * ends, 1) * (r.height / 2 - 3), at = r.minX + (CGFloat(i) + 0.5) * 6
                p.move(to: CGPoint(x: at, y: r.midY - half)); p.addLine(to: CGPoint(x: at, y: r.midY + half))
            }
        }
    }
    var drawn: some View { stroke(style: StrokeStyle(lineWidth: 3.12, lineCap: .round)) }
}

/// The same bars for the song that plays: the part still to come is faint.
private struct PlayedWave: View {
    let wave: DecorationWave
    @ObservedObject private var clock = PlayerController.shared.clock
    var body: some View {
        let part = clock.duration > 0 ? clamp(0, clock.time / clock.duration, 1) : 0
        wave.drawn.opacity(0.28).overlay { wave.drawn.mask(alignment: .leading) { GeometryReader { g in Color.black.frame(width: g.size.width * part) } } }
    }
}

/// One song of an album: a rubber pad with made-up bars on it. A longer song has longer bars.
private struct TrackPad: View {
    let item: MediaItem
    let k: Int
    let list: [MediaItem]
    let w: CGFloat, h: CGFloat
    let colour: NSColor
    let t: Tones
    var body: some View {
        Press(item: item, list: list) { lit in
            let c = lit ? t.pill : t.calm(colour, 0.09), text = t.on(c), big = w > 105, radius = min(24, h * 0.18)
            let long = (w - 28) * clamp(0.2, sqrt((item.duration ?? 200) / 260), 1), wave = DecorationWave.madeUp(from: item.id)
            Board(w: w, h: h) {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(t.rubber(c, deep: 4))
                HStack(spacing: 7) { Text("\(k + 1)").letters(13, .bold).monospacedDigit(); Spacer(minLength: 0); if lit { PadBars(colour: text) }; Length(item: item) }
                    .padding(.horizontal, big ? 13 : 10).at(0, big ? 11 : 8, w: w, h: 17)
                Group { if lit { PlayedWave(wave: wave) } else { wave.drawn } }
                    .foregroundStyle(t.dark ? Color.white.opacity(0.75) : c.mixed(with: NSColor(Color.ink), 0.62).color)
                    .at(14, h * (big ? 0.27 : 0.3), w: max(24, long), h: h * 0.3)
                FitText(text: item.title, size: min(27, h * 0.205), lines: 2, colour: text, tracking: -0.015).at(13, 0, w: w - 23, h: h - (big ? 8 : 5), .bottomLeading)
            }
            .paint(text)
            .overlay { if lit { RoundedRectangle(cornerRadius: radius + 4, style: .continuous).strokeBorder(t.white, lineWidth: 4).padding(-4) } }
            .background {
                let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                if lit { shape.fill(t.bright.color).offset(y: 10).blur(radius: 17) } else { shape.fill(.black).shadow(color: Color(hex: "#28143C")!.opacity(0.2), radius: 8, y: 7) }
            }
        }
        .background { if let key = PadKey.number(k) { PadKey(key: key) { PlayerController.shared.play(tracks: list.compactMap(\.track), startAt: k) } } }
    }
}

// MARK: - Parts of the players

/// The time line as pads: the lit ones have played. Click one to go there.
private struct PadTime: View {
    let W: CGFloat, H: CGFloat
    let n: Int
    var gap: CGFloat = 4
    var glow: CGFloat = 7
    /// Draws a few made-up bars of this song on every pad.
    var song: String? = nil
    let t: Tones
    @ObservedObject private var clock = PlayerController.shared.clock

    var body: some View {
        let u = columnWidth(W, n, gap), part = clock.duration > 0 ? clamp(0, clock.time / clock.duration, 1) : 0, now = min(n - 1, Int(part * Double(n)))
        HStack(spacing: gap) {
            ForEach(0..<n, id: \.self) { k in
                let shape = RoundedRectangle(cornerRadius: song == nil ? min(6, u * 0.32) : min(11, u * 0.3), style: .continuous)
                shape.fill(k == now ? t.pill.color : k < now ? t.ink : t.soft)
                    .overlay {
                        if let song {
                            DecorationWave.madeUp(from: "\(song) \(k)").drawn.foregroundStyle(k == now ? .ink : k < now ? t.page.color : t.ink.opacity(0.6))
                                .frame(width: max(6, floor((u - 8) / 6) * 6), height: H * 0.62)
                        }
                    }
                    .background { if k == now { shape.fill(t.bright.color).blur(radius: glow) } }
                    .frame(width: u, height: H)
            }
        }
        .background(KeepsPress())
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onEnded { g in PlayerController.shared.seek(to: clamp(0, g.location.x / max(W, 1), 1) * clock.duration) })
        .accessibilityElement().accessibilityLabel("Position in song").accessibilityValue("\(formatTime(clock.time)) of \(formatTime(clock.duration))")
        .accessibilityAdjustableAction { PlayerController.shared.skip(by: $0 == .increment ? 10 : -10) }
    }
}

/// Previous, pause and next as three rubber pads.
private struct RubberKeys: View {
    let widths: [CGFloat]
    let H: CGFloat
    var gap: CGFloat = 8
    let radius: CGFloat
    let colours: [NSColor]
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        HStack(spacing: gap) {
            key("prev", "Previous", 0) { player.previous() }
            key(player.isPlaying ? "pause" : "play", player.isPlaying ? "Pause" : "Play", 1) { player.togglePlayPause() }
            key("next", "Next", 2) { player.next() }
        }
    }
    private func key(_ icon: String, _ name: String, _ j: Int, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Icon(icon, min(H, widths[j]) * 0.42) }
            .buttonStyle(Rubber(w: widths[j], h: H, radius: radius, colour: t.calm(colours[j * 3], 0.07), lit: j == 1, t: t)).help(name).accessibilityLabel(name)
    }
    /// Lit while pressed; the pause pad always is.
    private struct Rubber: ButtonStyle {
        let w: CGFloat, h: CGFloat, radius: CGFloat
        let colour: NSColor
        let lit: Bool
        let t: Tones
        func makeBody(configuration: Configuration) -> some View {
            let on = lit || configuration.isPressed, c = on ? t.pill : colour, shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label.foregroundStyle(t.on(c)).frame(width: w, height: h).background(shape.fill(t.rubber(c)))
                .background { if on { shape.fill(t.bright.color).blur(radius: 13) } else { shape.fill(.black).shadow(color: .black.opacity(0.2), radius: 6, y: 5) } }
                .contentShape(shape).scaleEffect(configuration.isPressed ? 0.97 : 1)
        }
    }
}

/// "2:27 left"
private struct TimeLeft: View {
    @ObservedObject private var clock = PlayerController.shared.clock
    var body: some View { Text(formatTime(max(0, clock.duration - clock.time)) + " left") }
}

/// The line before or after the one being sung. Click it to jump there.
private struct NearLine: View {
    let d: Int
    let size: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        if let line = feed.line(d) {
            FitText(text: line.text, size: size, letters: .plain(.heavy), colour: t.ink, lineHeight: 1.14, tracking: -0.034, lyric: true).opacity(0.6).padding(.bottom, size * 0.14)
                .id(line.id).transition(.opacity).contentShape(Rectangle()).onTapGesture { feed.jump(d) }.accessibilityAddTraits(.isButton)
        }
    }
}

/// The line being sung. The word being sung sits on a lit pad.
private struct PadLine: View {
    let size: CGFloat, W: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared

    /// The words of the line in rows, each with its place in the text.
    private func rows(_ fit: TextFit) -> [[(at: Int, word: String)]] {
        var at = 0
        return fit.lines.map { line in line.split(separator: " ").map { w in defer { at += w.count + 1 }; return (at, String(w)) } }
    }

    var body: some View {
        if let line = feed.line(0) {
            let fit = TextFit.make(line.text, size: size, width: W - size * 0.3, lines: 3, lyric: true) { s in
                NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: self.size, weight: .heavy), .kern: -0.036 * self.size]).size().width / self.size
            }
            let z = fit.size, rows = rows(fit), now = line.words.isEmpty ? nil : rows.joined().last { $0.at < feed.sung }?.at
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows.indices, id: \.self) { r in
                    HStack(spacing: z * 0.2) {
                        ForEach(rows[r], id: \.at) { at, word in
                            Text(word).font(.system(size: z, weight: .heavy)).tracking(-0.036 * z).lineLimit(1).fixedSize()
                                .foregroundStyle(at == now ? Color.ink : t.ink.opacity(line.words.isEmpty || at < feed.sung ? 1 : 0.5))
                                .padding(.horizontal, at == now ? z * 0.12 : 0)
                                .background {
                                    if at == now {
                                        RoundedRectangle(cornerRadius: z * 0.24, style: .continuous).fill(t.pill.color).padding(.horizontal, -z * 0.05)
                                            .shadow(color: t.pill.mixed(with: t.dark ? .black : .white, 0.35).color, radius: z * 0.25, y: z * 0.08)
                                    }
                                }
                        }
                    }
                    .frame(height: z * 1.14)
                }
            }
            .id(line.id).transition(.opacity)
            .accessibilityElement().accessibilityLabel(line.text)
        }
    }
}

// MARK: - The theme

final class SamplerDesign: ThemeDesign {
    override var round: CGFloat { 18 }

    // MARK: Pieces

    /// The keys printed on pads and songs, in order.
    private static let keys = "1234567890QWERTYUIOPASDFGHJKLZXCVBNM".map(String.init)
    private let night = Color(hex: "#0A060C")!

    /// The line at the top of a page: its name, a few words, buttons.
    private func head(_ name: String, _ sub: String = "", _ w: CGFloat, right: AnyView? = nil) -> some View {
        HStack(spacing: 14) {
            Text(name).letters(22, .bold).lineLimit(1).fixedSize()
            Text(sub).letters(14).foregroundStyle(t.dim).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            right
        }
        .paint(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }

    /// Items as pads of height `H` in `n` columns. `numbers`: they are numbered, and answer to the number keys.
    private func pads(_ items: [MediaItem], _ W: CGFloat, _ H: CGFloat, _ n: Int, list: [MediaItem] = [], numbers: Bool = false, sub: @escaping (MediaItem) -> String = { $0.kind == .mood || $0.kind == .artist ? "" : $0.maker }) -> AnyView {
        Columns(items: items, n: n, W: W) { x, k, w in
            Press(item: x, list: list) { lit in PadFace(item: x, sub: sub(x), key: numbers ? "\(k + 1)" : Self.keys[k % 35], w: w, h: H, lit: lit, t: self.t) }
                .background { if numbers, let key = PadKey.number(k) { PadKey(key: key) { self.play(x, list) } } }
        }.any()
    }

    /// What a pad does when its key is pressed.
    private func play(_ x: MediaItem, _ list: [MediaItem] = []) {
        guard x.videoId != nil else { AppModel.shared.open(x); return }
        let tracks = list.compactMap(\.track)
        PlayerController.shared.play(tracks: tracks.isEmpty ? [x].compactMap(\.track) : tracks, startAt: tracks.firstIndex { $0.videoId == x.videoId } ?? 0)
    }

    /// The height of a pad with a cover.
    private func high(_ W: CGFloat, _ part: CGFloat = 0.115) -> CGFloat { clamp(116, W * part, 170) }
    private func row(_ W: CGFloat) -> Int { columns(W, 220, 4, 6) }

    /// A section with its heading.
    private func part(_ s: PageSection?, _ w: CGFloat, _ body: @escaping (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let title = s.title.isEmpty ? [] : [PageRow(s.id + ".title", 28, gap: 16) { SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: w - 56).padding(.horizontal, 28) }]
        return title + [PageRow(s.id, 300) { body(s, w - 56).padding(.horizontal, 28) }]
    }

    /// The other sections of a page. `H` is the height of its pads.
    private func rest(_ list: [PageSection], _ w: CGFloat, _ H: CGFloat) -> [PageRow] {
        list.flatMap { s in
            part(s, w) { s, W in
                switch s.kind {
                case .cards: return self.pads(self.whole(s, self.row(W)), W, H, self.row(W), list: s.all ?? s.items)
                case .people: return self.around(s, W)
                case .songs: return self.lowPads(s, W)
                case .moods: return self.moodPads(s, W, clamp(104, W * 0.1, 146))
                }
            }
        }
    }
    private func around(_ s: PageSection, _ W: CGFloat) -> AnyView { let n = columns(W, 180, 4, 8); return pads(whole(s, n), W, high(W, 0.1), n) }
    /// Moods as pads. Genres are many, so theirs stay low cards.
    private func moodPads(_ s: PageSection, _ W: CGFloat, _ H: CGFloat) -> AnyView {
        guard s.title.localizedCaseInsensitiveContains("mood") else { return body(s, W) }
        let n = columns(W, 200, 4, 6)
        return pads(whole(s, n), W, H, n)
    }

    /// Songs as wide pads on the page's own soft colour.
    private func widePads(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 1000 ? 3 : 2
        return Columns(items: Array(s.items.prefix(n == 3 ? 9 : 8)), n: n, W: W) { g, _, _ in
            Press(item: g, list: s.all ?? s.items) { lit in
                HStack(spacing: 14) {
                    Cover(g.thumbnail, 54, radius: 12)
                    VStack(alignment: .leading, spacing: 1) {
                        FitText(text: g.title, size: 15, letters: .plain(.bold), colour: lit ? .ink : self.t.ink)
                        Text(g.artistLine).letters(13).opacity(0.76).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if lit { PadBars(colour: .ink) }
                    Length(item: g).opacity(0.76)
                }
                .padding(.leading, 10).padding(.trailing, 18).frame(height: 74).paint(lit ? .ink : self.t.ink)
                .background(lit ? self.t.pill.color : self.t.soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }.any()
    }

    /// Songs as low pads on a strip of their cover. `key`: what is printed in front.
    private func strips(_ items: [MediaItem], _ all: [MediaItem], _ W: CGFloat, _ n: Int, playlist: PlaylistContext? = nil, key: ((Int) -> String)? = nil) -> AnyView {
        Columns(items: items, n: n, W: W) { g, k, _ in
            SongCard(item: g, k: k % 3, n: 3, list: all, playlist: playlist, h: 78, radius: 20, gap: 14, pad: 12, playing: self.t.pill, sub: g.artistLine, t: self.t) { _, _ in
                HStack(spacing: 14) {
                    if let key {
                        Text(key(k)).letters(13, .bold).foregroundStyle(self.t.white).padding(.horizontal, 4).frame(minWidth: 30).frame(height: 30)
                            .background(self.night.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    Cover(g.thumbnail, 54, radius: 12)
                }
            }
        }.any()
    }
    private func lowPads(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 1000 ? 3 : W > 560 ? 2 : 1
        return strips(Array(s.items.prefix(n == 3 ? 9 : 8)), s.all ?? s.items, W, n)
    }

    /// One album or artist alone on a wide pad: the picture at the right, the name and the buttons at the left.
    private func solo(_ c: TopContent, small: String, _ w: CGFloat, _ h: CGFloat) -> some View {
        let W = w - 56, H = clamp(250, h * 0.42, 430), pw = min(W * 0.6, H * 1.7), shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return Board(w: W, h: H) {
            Cover(c.url, pw, H, focus: 0.22, symbol: c.round ? "person.fill" : "music.note")
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.13), location: 0.14), .init(color: .black, location: 0.62)], startPoint: .leading, endPoint: .trailing)).at(W - pw, 0)
            VStack(alignment: .leading, spacing: 0) {
                Text(small).letters(15, .semibold).lineLimit(1)
                FitText(text: c.title, size: min(150, H * 0.4), lines: h < 800 ? 1 : 2, colour: self.t.white).padding(.top, 6).padding(.bottom, 16).padding(.leading, -3)
                ActionRow(c: c, fill: self.t.whiteFill, text: .ink, fill2: .white.opacity(0.2), text2: self.t.white)
            }.at(34, 0, w: W - pw * 0.62 - 34, h: H, .leading)
        }
        .background { WithCover(c.url) { self.t.calm($0, 0.05).color } }
        .paint(t.white).clipShape(shape).background { shape.fill(.black).shadow(color: .black.opacity(0.24), radius: 18, y: 16) }.padding(.horizontal, 28)
    }

    // MARK: The kit

    override func title(_ text: String) -> AnyView { Text(text).letters(22, .bold).lineLimit(1).foregroundStyle(t.ink).frame(height: 27.5).any() }
    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        strips(s.items, s.all ?? s.items, W, songColumns(s, W, 390), playlist: s.playlist) { k in s.ranked ? "\(s.start + k + 1)" : Self.keys[(s.start + k) % 35] }
    }
    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { let n = columns(W, 262, 3, 6); return pads(whole(s, n), W, clamp(140, W * 0.18, 250), n, list: s.all ?? s.items) }
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView { let n = even(s.items.count, columns(W, 215, 4, 7)); return pads(whole(s, n), W, clamp(116, W * 0.155, 210), n) }
    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView { pads(s.items, W, clamp(130, W * 0.15, 190), columns(W, 290, 3, 4)) }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView { solo(c, small: [c.small, c.sub].filter { !$0.isEmpty }.joined(separator: ", "), w, h).padding(.top, 28).any() }
    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { Cover(url, s, radius: s * 0.15).any() }
    /// One pad for the sign-in screen.
    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView { PadFace(item: item, key: Self.keys[k % 35], w: s, h: s * 0.86, lit: false, t: t).any() }

    /// A bright ring with a glow, around small windows and the video.
    private func ringed(_ inner: some View, _ radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), ring: CGFloat = t.dark ? 3 : 4
        return inner.clipShape(shape)
            .overlay { RoundedRectangle(cornerRadius: radius + ring, style: .continuous).strokeBorder(t.pill.color, lineWidth: ring).padding(-ring) }
            .background { shape.fill(t.bright.color).padding(t.dark ? -2 : -6).blur(radius: t.dark ? 13 : 22) }
    }
    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        ringed(inner.frame(width: W).background(t.panel(cover).color), 26)
            .background { RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.black).shadow(color: .black.opacity(0.4), radius: 40, y: 30) }.paint(t.ink).any()
    }
    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView { ringed(inner.frame(width: W, height: H), 28).any() }

    /// Pads all around the logo.
    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let s = h * 0.15, colours = [t.deep, t.bright, t.pill] + t.words.prefix(3)
        // The four places in the middle belong to the logo.
        let places = (0..<24).filter { !(2...3).contains($0 % 6) || !(1...2).contains($0 / 6) }
        return ZStack {
            Board(w: s * 6 + 60, h: s * 4 + 36) {
                ForEach(places.indices, id: \.self) { k in
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(self.t.calm(colours[(k * 5 + k % 3) % colours.count]).color)
                        .at(CGFloat(places[k] % 6) * (s + 12), CGFloat(places[k] / 6) * (s + 12), w: s, h: s)
                }
                AppMark(size: s * 2 + 12).at(2 * (s + 12), s + 12, w: s * 2 + 12, h: s * 2 + 12, .center)
            }
            Poster("Encore", h * 0.1).foregroundStyle(t.ink).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, h * 0.05)
        }.frame(width: w, height: h).any()
    }

    // MARK: Home

    /// What the 24 pads of the first screen hold: moods at eight fixed places, covers at the others.
    private func homePads(_ c: HomeContent) -> [MediaItem] {
        var seen = Set<String>(), out: [MediaItem] = []
        let lead = c.lead.map { MediaItem(id: "lead", kind: .unknown, title: $0.title, thumbnail: $0.url) }
        var covers = ([lead].compactMap { $0 } + (c.first?.items ?? []) + (c.again?.items ?? []) + (c.quick?.items ?? []))[...]
        covers = covers.filter { seen.insert($0.title).inserted }[...]
        var moods = (c.moods?.items ?? [])[...]
        for k in 0..<24 {
            if k == 23, c.quick != nil { out.append(MediaItem(id: "surprise", kind: .mood, title: "Surprise me")); break }
            if [1, 4, 6, 9, 13, 17, 20].contains(k), let mood = moods.popFirst() { out.append(mood); continue }
            guard let next = covers.popFirst() ?? moods.popFirst() else { break }
            out.append(next)
        }
        return out
    }

    /// One pad of the first screen. The lead and Surprise me have an action of their own.
    private func homePad(_ x: MediaItem, _ key: String, _ w: CGFloat, _ h: CGFloat, _ c: HomeContent) -> some View {
        let songs = c.quick?.items ?? []
        var own: (() -> Void)?
        if x.id == "lead" { own = c.lead?.actions.play }
        if x.id == "surprise" { own = { PlayerController.shared.play(tracks: songs.compactMap(\.track), shuffle: true) } }
        func face(_ lit: Bool) -> PadFace {
            PadFace(item: x, key: key, w: w, h: h, fill: x.id == "surprise" ? (t.dark ? t.bright : .white) : nil, big: min(44, w * 0.23), lines: 2, low: 6, lit: lit, t: t)
        }
        return Group {
            if let own { Button(action: own) { face(false) }.buttonStyle(Lively()) } else { Press(item: x, list: songs) { face($0) } }
        }
        .background { PadKey(key: key) { if let own { own() } else { self.play(x, songs) } } }
    }

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, g: CGFloat = h > 700 ? 14 : 10, pw = (W - 5 * g) / 6, ph = max(70, (h - 74 - 102 - 3 * g) / 4), H = clamp(120, W * 0.115, 170)
        let items = homePads(c), keys = PadKey.row("123456QWERTYASDFGHZXCVBN"), rows = CGFloat((items.count + 5) / 6)
        let change = Pill(title: "Change pads", fill: t.soft, text: t.ink, small: true) { AppModel.shared.selection = .speedDial }.any()
        let first = PageRow("pads", h - 76, gap: 26) {
            VStack(spacing: 0) {
                self.head("Hit a pad", w > 800 ? (Prefs.shared.singleKeyShortcuts ? "Click one, or press its key" : "Click one") : "", w, right: change)
                Board(w: W, h: rows * (ph + g)) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { k, x in self.homePad(x, keys[k], pw, ph, c).at(CGFloat(k % 6) * (pw + g), CGFloat(k / 6) * (ph + g)) }
                }
            }
            .frame(width: w, height: max(0, 74 + rows * (ph + g), rows == 4 ? h - 76 : 0), alignment: .top)
        }
        return [first] + rest([c.again].compactMap { $0 }, w, H) + part(c.quick, w) { self.widePads($0, $1) } + rest([c.first].compactMap { $0 }, w, H)
            + part(c.moods, w) { self.moodPads($0, $1, H * 0.86) } + rest(c.sections, w, H)
    }

    // MARK: Pages

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, n = W > 1000 ? 5 : 4, H = max(110, (h - 74 - 104 - 14) / 2), low = clamp(120, W * 0.115, 170)
        var out: [PageRow] = []
        if let s = c.charts, !s.items.isEmpty {
            let more = s.more.map { Pill(title: "See all", fill: t.soft, text: t.ink, small: true, action: $0).any() }
            out = [PageRow("charts.title", 74, gap: 4) { self.head("Charts", Prefs.shared.singleKeyShortcuts ? "Press a number to play it" : "", w, right: more) },
                   PageRow("charts", H * 2 + 14) { self.pads(Array(s.items.prefix(n * 2)), W, H, n, list: s.items, numbers: true) { $0.artistLine }.padding(.horizontal, 28) }]
        } else { out = [PageRow("title", 74, gap: 4) { self.head("Explore", "", w) }] }
        return out + rest([c.new].compactMap { $0 }, w, low) + part(c.moods, w) { self.moodPads($0, $1, clamp(104, $1 * 0.1, 146)) } + rest(c.sections, w, low)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, n = W > 1000 ? 6 : 4, cw = columnWidth(W, n, 14), H = max(100, (h - 74 - 104 - 28) / 3), low = clamp(120, W * 0.115, 170)
        // The first screen is always full: artists follow when there are few playlists.
        let artists = c.artists?.items ?? [], lists = c.playlists?.items ?? [], fill = max(0, n * 3 - 4 - lists.count)
        let items = lists + Array((artists.dropFirst(9) + artists.prefix(9)).prefix(fill))
        // The places beside the big pad, then whole rows.
        let places = (0..<(items.count + 4)).filter { !($0 / n < 2 && $0 % n < 2) } + [items.count + 4, items.count + 5]
        let rows = max(2, (places.prefix(items.count).max() ?? 0) / n + 1)
        let plus = Pill(title: "New playlist", icon: "plus", fill: t.ink, text: t.page.color, small: true, action: c.newPlaylist)
        return [PageRow("tabs", 74, gap: 4) { self.head("Library", "", w, right: HStack(spacing: 14) { c.tabs; if w > 1300 || w < 1090 && w > 860 { plus } }.any()) },
                PageRow("pads", CGFloat(rows) * (H + 14)) {
                    Board(w: W, h: CGFloat(rows) * (H + 14) - 14) {
                        self.likedPad(c.liked, cw * 2 + 14, H * 2 + 14, title: min(76, cw * 0.4))
                        ForEach(Array(items.enumerated()), id: \.element.id) { k, x in
                            Press(item: x) { lit in PadFace(item: x, sub: [x.kindName, x.maker].filter { !$0.isEmpty }.joined(separator: ", "), key: Self.keys[k % 35], w: cw, h: H, lit: lit, t: self.t) }
                                .at(CGFloat(places[k] % n) * (cw + 14), CGFloat(places[k] / n) * (H + 14))
                        }
                    }.padding(.horizontal, 28)
                }]
            + part(c.artists, w) { s, W in let n = columns(W, 180, 4, 8); return self.pads(self.whole(s, n), W, clamp(110, W * 0.1, 150), n) }
            + part(c.uploads, w) { s, W in let n = self.row(W); return self.pads(Array(s.items.prefix(max(n, s.items.count / n * n))), W, low, n, list: s.all ?? s.items) { u in "You" + (u.duration.map { ", " + formatTime($0) } ?? "") } }
    }

    /// Your liked songs: the one large, lit pad.
    private func likedPad(_ c: TopContent, _ w: CGFloat, _ h: CGFloat, title: CGFloat) -> some View {
        Board(w: w, h: h) {
            self.t.deep.color
            Cover(c.url, w, h).opacity(0.5)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.title, size: title, colour: self.t.white)
                Text(c.sub).letters(14, .semibold).lineLimit(1).padding(.top, 2).padding(.bottom, 14)
                ActionRow(c: c, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.white)
            }.at(22, 0, w: w - 40, h: h - 20, .bottomLeading)
        }.paint(t.white).modifier(PadEdge(radius: 26, lit: true, t: t))
    }

    /// Every song is a rubber pad in a colour of the cover, beside the cover itself.
    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, side = W > 820, lw = side ? clamp(240, W * 0.27, 380) : W, rw = side ? W - lw - 26 : W, H = clamp(96, (h - 74 - 104 - 42) / 4, 170)
        let hint = W > 560 && Prefs.shared.singleKeyShortcuts ? "Press a number to play it" : ""
        let cw: CGFloat = side ? lw : 170, ch = side ? min(lw, H * 4 + 42 - 200) : 170
        let cover = Cover(c.top.url, cw, ch, radius: 24).background { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.black).shadow(color: .black.opacity(0.24), radius: 14, y: 12) }
        let words = VStack(alignment: .leading, spacing: 0) {
            FitText(text: c.top.title, size: min(76, lw * 0.24), colour: self.t.ink).padding(.leading, -2)
            Text(c.top.small).letters(14, .semibold).lineLimit(1)
            Text(c.top.sub).letters(14).lineLimit(1).padding(.top, 2).padding(.bottom, 14)
            ActionRow(c: c.top, fill: self.t.ink, text: self.t.page.color, fill2: self.t.soft, text2: self.t.ink)
        }.frame(width: side ? lw : W - 190, alignment: .leading)
        let songs = WithCover(c.top.url) { main in
            WithPadColours(url: c.top.url, spare: main) { colours in
                Columns(items: c.tracks, n: 4, W: rw) { g, k, cw in TrackPad(item: g, k: k, list: c.tracks, w: cw, h: H, colour: colours[k % 16], t: self.t) }
            }
        }
        return [PageRow("head", 74, gap: 4) { self.head(c.top.small.hasPrefix("Album") ? "Album" : "Playlist", hint, w) },
                PageRow("tracks", 700) {
                    Group {
                        if side { HStack(alignment: .top, spacing: 26) { VStack(alignment: .leading, spacing: 20) { cover; words }; songs } } else { VStack(alignment: .leading, spacing: 26) { HStack(spacing: 20) { cover; words }; songs } }
                    }.paint(self.t.ink).padding(.horizontal, 28)
                }] + rest(c.sections, w, high(W))
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("head", 74, gap: 4) { self.head("Artist", "", w) }, PageRow("top", 400) { self.solo(c.top, small: c.top.small, w, h) }] + part(c.songs, w) { self.lowPads($0, $1) }
            + rest([c.albums].compactMap { $0 }, w, high(w - 56, 0.14)) + rest(c.sections, w, high(w - 56))
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("field", 78, gap: 4) { c.field }] + (c.top.map { top in [PageRow("top", 400) { self.solo(top, small: top.sub.isEmpty ? top.small : top.sub, w, h) }] } ?? []) + part(c.songs, w) { self.lowPads($0, $1) }
            + c.sections.enumerated().flatMap { k, s in
                k == 0 && s.kind == .cards ? part(s, w) { s, W in self.pads(self.whole(s, 4), W, self.high(W, 0.16), 4) { [$0.kindName, $0.maker].filter { !$0.isEmpty }.joined(separator: ", ") } } : rest([s], w, high(w - 56))
            }
    }

    /// Pads pick the page of Settings. All their names share one size.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, n = W > 900 ? 9 : 5, cw = columnWidth(W, n, 12), font = look.theme.posterNS(100)
        let widest = c.parts.map { NSAttributedString(string: $0.short, attributes: [.font: font]).size().width }.max() ?? 100, z = floor(min(25, (cw * 1.04 - 20) / widest * 100))
        return VStack(alignment: .leading, spacing: 0) {
            head("Settings", Prefs.shared.singleKeyShortcuts ? "Press 1 to 9" : "", w)
            Columns(items: c.parts, n: n, gap: 12, W: W) { p, k, w in
                let on = p == c.chosen, fill = on ? self.t.bright : self.t.deep
                Button { c.choose(p) } label: {
                    Board(w: w, h: 88) {
                        fill.color
                        Icon(p.rawValue, 24).at(12, 13)
                        Poster(p.short, z).at(12, 0, h: 78, .bottomLeading)
                    }.paint(self.t.on(fill)).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay { if on { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(self.t.pill.color, lineWidth: self.t.dark ? 3 : 4).padding(self.t.dark ? -3 : -4) } }
                        .background { if !on { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black).shadow(color: .black.opacity(0.2), radius: 7, y: 6) } }
                }.buttonStyle(Lively()).accessibilityLabel(p.rawValue).accessibilityAddTraits(on ? .isSelected : [])
                    .background { if k < 9 { PadKey(key: "\(k + 1)") { c.choose(p) } } }
            }.padding(.horizontal, 28).padding(.top, 4)
            VStack(alignment: .leading, spacing: 8) { Text(c.chosen.rawValue).letters(22, .bold); c.controls.frame(width: W - 52, alignment: .leading) }
                .padding(.horizontal, 26).padding(.top, 20).padding(.bottom, 10).frame(width: W, alignment: .leading)
                .background(t.soft, in: RoundedRectangle(cornerRadius: 24, style: .continuous)).padding(.horizontal, 28).padding(.top, 24)
        }.paint(t.ink).any()
    }

    // MARK: The full-screen player

    /// The whole cover, large and clear. The time line is cut into sixteen pads: the lit ones have played.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let s = min(h - 134, w * 0.47), left = clamp(30, w * 0.045, 76), y = 64 + (h - 64 - s) / 2 - 8, x = left + s + clamp(28, w * 0.055, 92)
        let W = min(640, w - x - clamp(24, w * 0.04, 60)), n = W > 420 ? 16 : 8, u = min(1.12, W / 312), z = max(36, 44 * u)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            Cover(c.url, s, radius: s * 0.055).background { RoundedRectangle(cornerRadius: s * 0.055, style: .continuous).fill(.black).shadow(color: Color(hex: "#1E0A32")!.opacity(0.34), radius: 30, y: 26) }.at(left, y)
            VStack(alignment: .leading, spacing: 0) {
                Text(c.item.album.map { "From " + $0.name } ?? "Now playing").letters(15, .semibold).lineLimit(1)
                FitText(text: c.item.title, size: min(190, W * 0.27), lines: h > 600 ? 2 : 1, colour: self.t.ink).padding(.top, 6).padding(.bottom, 4).padding(.leading, -4)
                Text(c.item.artistLine).letters(20, .semibold).lineLimit(1).padding(.bottom, clamp(14, h * 0.034, 34))
                PadTime(W: W, H: clamp(40, h * 0.085, 78), n: n, gap: n == 16 ? 5 : 6, glow: 11, song: c.item.id, t: self.t)
                HStack { SongTime(); Spacer(); SongTime(left: true) }.font(.system(size: 13, weight: .semibold)).padding(.top, 10)
                BigKeys(W: W, fill: self.t.ink, sign: self.t.page.color).frame(width: W).padding(.top, 14)
                HStack(spacing: 16 * u) {
                    PlayerButton(job: .like, size: z, glyph: z * 0.42, fill: self.t.soft); PlayerButton(job: .add, size: z, glyph: z * 0.42, fill: self.t.soft)
                    Loudness(glyph: 22, gap: 12).padding(.leading, 2 * u)
                }.frame(width: 318 * u, height: z).frame(width: W).padding(.top, 16)
                if h > 860, !c.next.isEmpty {
                    Text("Up next").letters(14, .bold).padding(.top, 26).padding(.bottom, 12)
                    Columns(items: Array(c.next.prefix(4)), n: 4, gap: 12, W: W) { q, _, cw in self.nextPad(q, cw, min(104, W * 0.19)) }
                }
            }.at(x, 64, w: W, h: h - 80, .leading)
        }.paint(t.ink).any()
    }

    private func nextPad(_ q: MediaItem, _ w: CGFloat, _ h: CGFloat) -> some View {
        QueueButton(item: q) {
            Board(w: w, h: h) {
                Cover(q.thumbnail, w, h)
                LinearGradient(stops: [.init(color: .clear, location: 0.25), .init(color: self.night.opacity(0.88), location: 1)], startPoint: .top, endPoint: .bottom)
                FitText(text: q.title, size: 14, letters: .plain(.bold), colour: self.t.white).at(12, 0, w: w - 20, h: h - 9, .bottomLeading)
            }.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    /// The line before, the one being sung, large, and the next. Only the word being sung sits on a lit pad.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, side = w > 860, s = side ? min(w * 0.33, H * 0.74) : 0, m = side ? clamp(28, w * 0.045, 84) : 36, x = side ? m + s + clamp(40, w * 0.05, 90) : m
        let W = w - x - m, z = clamp(30, min(H * 0.15, W * 0.118), 100)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            if side { Cover(c.url, s, radius: 28).background { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.black).shadow(color: .black.opacity(0.32), radius: 27, y: 22) }.at(m, 66 + (H - s) / 2) }
            LyricsOr {
                VStack(alignment: .leading, spacing: z * 0.46) {
                    NearLine(d: -1, size: z * 0.5, t: self.t)
                    PadLine(size: z, W: W, t: self.t).padding(.bottom, z * 0.14)
                    NearLine(d: 1, size: z * 0.5, t: self.t)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }.at(x, 66, w: W, h: H, .leading)
        }.paint(t.ink).any()
    }

    /// The queue in playing order; the first pad plays now.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, H = h - 226, n = W > 560 ? 4 : 3, rows: CGFloat = H > 420 ? 4 : 3, ph = max(90, (H - (rows - 1) * 12) / rows)
        var now = c.item
        now.id = "now"
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            QueueHead(W: W, t: self.t).at(28, 68)
            QueueScroll(x: 28, y: 122, W: W, h: h) {
                Columns(items: [now] + c.next, n: n, gap: 12, lazy: true, W: W) { g, k, cw in
                    if k == 0 { Button { PlayerController.shared.togglePlayPause() } label: { self.queuePad(g, 0, cw, ph) }.buttonStyle(Lively()) } else { QueueButton(item: g) { self.queuePad(g, k, cw, ph) } }
                }
            }
        }.paint(t.ink).any()
    }

    private func queuePad(_ g: MediaItem, _ k: Int, _ w: CGFloat, _ h: CGFloat) -> some View {
        let small = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Board(w: w, h: h) {
            Cover(g.thumbnail, w, h, focus: 0.38)
            LinearGradient(stops: [.init(color: self.night.opacity(0.3), location: 0), .init(color: self.night.opacity(0), location: 0.35), .init(color: self.night.opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .top) {
                Group { if k == 0 { PadBars(colour: .ink) } else { Text("\(k)").letters(14, .bold) } }.padding(.horizontal, 6).frame(minWidth: 28).frame(height: 28).background(k == 0 ? self.t.pill.color : self.night.opacity(0.7), in: small)
                Spacer(minLength: 0)
                Group { if k == 0 { TimeLeft().font(.system(size: 13, weight: .semibold).monospacedDigit()) } else { Length(item: g) } }.padding(.horizontal, 9).frame(height: 28).background(self.night.opacity(0.62), in: small)
            }.at(12, 11, w: w - 24)
            VStack(alignment: .leading, spacing: 0) { FitText(text: g.title, size: 16, letters: .plain(.bold), colour: self.t.white); Text(g.artistLine).letters(13).lineLimit(1) }.at(14, 0, w: w - 26, h: h - 10, .bottomLeading)
        }.paint(t.white).modifier(PadEdge(radius: min(22, h * 0.17), lit: k == 0, ring: 4, t: t))
    }

    // MARK: The small players

    /// The body of the little machines, in the colour of the cover.
    private func machine(_ c: NowContent, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, @ViewBuilder _ inner: @escaping ([NSColor]) -> some View) -> AnyView {
        let body = t.paleBody(c.cover), fill = LinearGradient(stops: [.init(color: body.mixed(with: .white, t.dark ? 0.08 : 0.7).color, location: 0), .init(color: body.color, location: 0.45), .init(color: body.mixed(with: .black, t.dark ? 0.2 : 0.07).color, location: 1)], startPoint: UnitPoint(x: 0.36, y: 0), endPoint: UnitPoint(x: 0.64, y: 1))
        return WithPadColours(url: c.url, spare: c.cover) { colours in
            Board(w: w, h: h) {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill.shadow(.inner(color: .white.opacity(self.t.dark ? 0.18 : 1), radius: 0, y: 1.5)))
                inner(colours)
            }
        }.clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous)).paint(t.ink).any()
    }
    private func names(_ c: NowContent, _ size: CGFloat, _ artist: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) { FitText(text: c.item.title, size: size, colour: t.ink); Text(c.item.artistLine).letters(artist, .semibold).lineLimit(1) }
    }

    override func tall(_ c: NowContent) -> AnyView {
        machine(c, 300, 482, 32) { colours in
            Cover(c.url, 264, 206, radius: 20, focus: 0.38).at(18, 46)
            HStack(spacing: 12) { self.names(c, 40, 14).frame(maxWidth: .infinity, alignment: .leading); PlayerButton(job: .like, size: 22, glyph: 22) }.at(20, 268, w: 260)
            PadTime(W: 260, H: 14, n: 16, t: self.t).at(20, 344)
            RubberKeys(widths: [68, 108, 68], H: 74, radius: 20, colours: colours, t: self.t).at(20, 382)
        }
    }

    override func strip(_ c: NowContent) -> AnyView {
        machine(c, 384, 140, 28) { colours in
            Cover(c.url, 90, radius: 18).at(14, 14)
            self.names(c, 34, 13).at(118, 12, w: 250)
            RubberKeys(widths: [68, 100, 68], H: 36, gap: 7, radius: 13, colours: colours, t: self.t).at(118, 68)
            PadTime(W: 356, H: 8, n: 18, t: self.t).at(14, 118)
        }
    }

    override func menuTime(_ W: CGFloat) -> AnyView { PadTime(W: W, H: 24, n: 16, t: t).any() }
    override func menu(_ c: NowContent) -> AnyView {
        Board(w: 312, h: 134) {
            Cover(c.url, 312, 134, focus: 0.36)
            LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: self.night.opacity(0.9), location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) { FitText(text: c.item.title, size: 36, colour: self.t.white); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }.at(14, 0, w: 284, h: 124, .bottomLeading)
        }.paint(t.white).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).padding([.horizontal, .top], 14).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        machine(c, 620, 268, 42) { colours in
            Cover(c.url, 220, radius: 24).at(24, 24)
            VStack(alignment: .leading, spacing: 0) { self.names(c, 62, 17).padding(.bottom, 16); PadTime(W: 320, H: 14, n: 16, t: self.t) }.at(274, 26, w: 320)
            RubberKeys(widths: [88, 128, 88], H: 72, radius: 22, colours: colours, t: self.t).at(274, 168)
        }
    }
}
