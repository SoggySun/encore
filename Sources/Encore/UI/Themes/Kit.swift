// The small parts every theme builds its pages from: covers, buttons, rows of songs, moods.
// The measurements are those of the mock-ups in branding/themes/_shared.

import SwiftUI

// MARK: - Placing things

extension View {
    /// Puts a view at a spot of a page, counted from its top left corner.
    /// Use it inside `Board { … }`.
    func at(_ x: CGFloat, _ y: CGFloat, w: CGFloat? = nil, h: CGFloat? = nil, _ alignment: Alignment = .topLeading) -> some View {
        frame(width: w.map { max(0, $0) }, height: h.map { max(0, $0) }, alignment: alignment).offset(x: x, y: y)
    }
    func any() -> AnyView { AnyView(self) }
    /// The colour of the text, icons and lines inside.
    func paint(_ c: Color) -> some View { foregroundStyle(c).environment(\.paint, c) }
    /// Body text at a size and weight, with the mock-ups' letter spacing.
    func letters(_ size: CGFloat, _ weight: NSFont.Weight = .medium) -> some View {
        font(Font(NSFont.systemFont(ofSize: size, weight: weight))).tracking(-0.01 * size)
    }
}

/// One line in the theme's big letters, as tight as the mock-ups set it. For titles that may be long use `FitText`.
struct Poster: View {
    let text: String, size: CGFloat
    @Environment(\.look) private var look
    init(_ text: String, _ size: CGFloat) { self.text = text; self.size = size }
    var body: some View {
        let hand = look.theme == .mixtape
        Text(text).font(look.theme.poster(size)).tracking(hand ? 0 : -0.025 * size).lineLimit(1).fixedSize().frame(height: size * (hand ? 1.1 : 0.92))
    }
}

/// An area of a fixed size whose children are placed with `.at(x, y)`.
struct Board<Content: View>: View {
    let w: CGFloat, h: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View { ZStack(alignment: .topLeading) { content() }.frame(width: max(0, w), height: max(0, h), alignment: .topLeading) }
}

private struct PaintKey: EnvironmentKey { static let defaultValue = Color.primary }
extension EnvironmentValues {
    /// The text colour around a view (CSS calls it currentColor).
    var paint: Color { get { self[PaintKey.self] } set { self[PaintKey.self] = newValue } }
}

private struct PlaySongKey: EnvironmentKey { static let defaultValue: ((MediaItem) -> Bool)? = nil }
extension EnvironmentValues {
    /// How a page plays one of its songs, when it's more than the songs in view (a long playlist). False: not one of its songs.
    var playSong: ((MediaItem) -> Bool)? { get { self[PlaySongKey.self] } set { self[PlaySongKey.self] = newValue } }
}

func clamp(_ low: CGFloat, _ v: CGFloat, _ high: CGFloat) -> CGFloat { max(low, min(v, high)) }
/// How many columns of about `ideal` points fit in `W`.
func columns(_ W: CGFloat, _ ideal: CGFloat, _ low: Int, _ high: Int) -> Int { Int(clamp(CGFloat(low), (W / ideal).rounded(), CGFloat(high))) }
/// The width of one of `n` columns with gaps of `g`.
func columnWidth(_ W: CGFloat, _ n: Int, _ g: CGFloat) -> CGFloat { max(0, (W - CGFloat(n - 1) * g) / CGFloat(n)) }

/// Items in `n` equal columns, read from left to right.
struct Columns<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    let n: Int
    var gap: CGFloat = 14
    var rowGap: CGFloat? = nil
    /// Read down each column instead, as a printed list of songs is.
    var down = false
    /// Build only the rows in view, for a long list in a scroll view of its own.
    var lazy = false
    let W: CGFloat
    @ViewBuilder let cell: (Item, Int, CGFloat) -> Cell

    var body: some View {
        Group {
            if lazy { LazyVStack(alignment: .leading, spacing: rowGap ?? gap) { rows } } else { VStack(alignment: .leading, spacing: rowGap ?? gap) { rows } }
        }
        .frame(width: W, alignment: .leading)
    }

    private var rows: some View {
        let w = columnWidth(W, n, gap), rows = Int(ceil(Double(items.count) / Double(max(n, 1))))
        return ForEach(0..<max(rows, 0), id: \.self) { r in
            HStack(alignment: .top, spacing: gap) {
                ForEach(0..<n, id: \.self) { c in
                    let i = down ? c * rows + r : r * n + c
                    if i < items.count { cell(items[i], i, w).frame(width: w, alignment: .leading).id(items[i].id) } else { Color.clear.frame(width: w, height: 1) }
                }
            }
        }
    }
}

// MARK: - Covers

/// A cover, cropped to a box. Dark mode dims it a little, so it doesn't glare.
struct Cover: View {
    let url: URL?
    let w: CGFloat, h: CGFloat
    var radius: CGFloat = 0
    /// Which part shows when the box isn't square: 0 the top, 1 the bottom. Faces are near the top.
    var focus: CGFloat = 0.5
    var symbol = "music.note"
    @Environment(\.colorScheme) private var scheme

    init(_ url: URL?, _ w: CGFloat, _ h: CGFloat? = nil, radius: CGFloat = 0, focus: CGFloat = 0.5, symbol: String = "music.note") {
        self.url = url; self.w = max(0, w); self.h = max(0, h ?? w); self.radius = radius; self.focus = focus; self.symbol = symbol
    }

    var body: some View {
        let side = max(w, h), shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Group {
            if w == h || w > h * 1.6 && focus == 0.5 {
                Artwork(url: url, cornerRadius: radius, aspect: w / max(h, 1), symbol: symbol, size: side)
            } else {
                Artwork(url: url, cornerRadius: 0, aspect: 1, symbol: symbol, size: side)
                    .frame(width: side, height: side)
                    .offset(y: (0.5 - focus) * (side - h))
            }
        }
        .frame(width: w, height: h)
        .overlay(Color.black.opacity(scheme == .dark ? 0.26 : 0))
        .clipShape(shape)
    }
}

/// A leaning cover with a plain copy of its shape behind it.
struct DoubledCover: View {
    let url: URL?
    let side: CGFloat
    let back: Color
    var shift: CGFloat
    var radius: CGFloat? = nil
    var angle: Double = -8
    var body: some View {
        let r = radius ?? side * 0.085, shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        ZStack {
            shape.fill(back).frame(width: side, height: side).offset(x: shift, y: -shift)
            Cover(url, side, radius: r).shadow(color: .black.opacity(0.28), radius: 13, y: 10)
        }
        .frame(width: side, height: side)
        .rotationEffect(.degrees(angle))
    }
}

/// Gives its content the main colour of a cover, ready to mix.
struct WithCover<Content: View>: View {
    let url: URL?
    @ViewBuilder let content: (NSColor) -> Content
    @Environment(\.colorScheme) private var scheme
    init(_ url: URL?, @ViewBuilder content: @escaping (NSColor) -> Content) { self.url = url; self.content = content }
    var body: some View {
        WithCoverColour(url: url) { c in content(CoverColours.resolved(c, dark: scheme == .dark)) }
    }
}

extension CoverColours {
    static func resolved(_ c: Color, dark: Bool) -> NSColor {
        var out = NSColor.gray
        NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance { out = NSColor(c).usingColorSpace(.sRGB) ?? .gray }
        return out
    }
}

/// The cover, blurred and darkened, behind a song. Song k of n shows its own strip, so a list of songs makes up the cover.
struct Frost: View {
    let url: URL?
    var k = 0, n = 1
    /// A pale strip, for dark text.
    var light = false
    /// Fades in from the left; off for an even picture.
    var fades = true
    @State private var picture: CGImage?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            if let picture {
                let side = max(g.size.width, 1)
                Image(decorative: picture, scale: 1).resizable().frame(width: side, height: side)
                    .offset(y: -(side - g.size.height) * CGFloat(k) / CGFloat(max(1, n - 1)))
                    .frame(width: g.size.width, height: g.size.height, alignment: .top).clipped()
                    .overlay(light ? Color.white.opacity(0.12) : .black.opacity(scheme == .dark ? 0.6 : 0.5))
                    .opacity(light ? 0.45 : 0.95)
                    .mask { if fades { LinearGradient(colors: [.black.opacity(0.2), .black], startPoint: .leading, endPoint: UnitPoint(x: 0.8, y: 0.5)) } else { Color.black } }
            }
        }
        .allowsHitTesting(false)
        .task(id: url) { if let url { picture = await ImageLoader.shared.frosted(url) } }
    }
}

extension ImageLoader {
    /// A small, softly blurred copy of a cover. Made once, so scrolling costs nothing.
    func frosted(_ url: URL) async -> CGImage? {
        let key = "frosted|\(url.absoluteString)" as NSString
        if let hit = Self.sharedCache.object(forKey: key)?.image { return hit }
        guard let img = await cgImage(for: Thumbs.sized(url, px: 256), maxPixel: 256) else { return nil }
        let out = await Task.detached(priority: .utility) { () -> CGImage? in
            let input = CIImage(cgImage: img)
            let soft = input.clampedToExtent().applyingGaussianBlur(sigma: 1.6).cropped(to: input.extent)
                .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.3])
            return Self.ciContext.createCGImage(soft, from: input.extent).map(Self.screenReady)
        }.value
        if let out { Self.sharedCache.setObject(CGImageBox(out), forKey: key, cost: out.bytesPerRow * out.height) }
        return out
    }
}

/// The glow of a cover: very blurred, for the background of a player.
struct Glow: View {
    let url: URL?
    /// How much of it dark mode takes away.
    var dim = 0.5
    @State private var picture: CGImage?
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Color.clear.overlay { if let picture { Image(decorative: picture, scale: 1).resizable().scaledToFill() } }
            .overlay(Color.black.opacity(scheme == .dark ? dim : 0)).clipped().allowsHitTesting(false)
            .task(id: url) { if let url { picture = await ImageLoader.shared.ambient(for: url) } }
    }
}

// MARK: - Buttons

/// Answers the pointer: a little lighter under it, a little smaller when pressed.
struct Lively: ButtonStyle {
    var grows: CGFloat = 1
    func makeBody(configuration: Configuration) -> some View { Inner(configuration: configuration, grows: grows) }
    private struct Inner: View {
        let configuration: Configuration
        let grows: CGFloat
        @State private var hover = false
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .brightness(hover ? 0.07 : 0)
                .scaleEffect(configuration.isPressed ? 0.96 : (hover ? grows : 1))
                .opacity(enabled ? 1 : 0.4)
                .animation(.easeOut(duration: 0.14), value: hover)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
                .onHover { h in if !(h && ScrollActivity.isScrolling) { hover = h } }
        }
    }
}

/// A button with words, shaped like a pill.
struct Pill: View {
    let title: String
    var icon: String? = nil
    let fill: Color, text: Color
    /// 42 high for the main buttons of a page, 36 for the small ones in a heading.
    var small = false
    var wide = false
    let action: () -> Void
    var body: some View {
        Button(action: action) { PillFace(title: title, icon: icon, fill: fill, text: text, small: small, wide: wide) }.buttonStyle(Lively())
    }
}

/// How such a button looks (also for menus).
struct PillFace: View {
    let title: String
    var icon: String? = nil
    let fill: Color, text: Color
    var small = false, wide = false
    var body: some View {
        HStack(spacing: 8) {
            if let icon { Icon(icon) }
            Text(title).letters(small ? 13.5 : 14.5, .bold).lineLimit(1).fixedSize()
        }
        .frame(maxWidth: wide ? .infinity : nil)
        .padding(.horizontal, small ? 15 : 20).frame(height: small ? 36 : 42)
        .foregroundStyle(text).background(fill, in: Capsule()).contentShape(Capsule())
    }
}

/// A round button with one icon.
struct RoundButton: View {
    let icon: String, label: String
    var fill: Color = .clear
    var size: CGFloat = 36
    var glyph: CGFloat = 18
    var tip: VerticalEdge? = nil
    var keys: ShortcutAction? = nil
    let action: () -> Void
    var body: some View {
        let b = Button(action: action) {
            Icon(icon, glyph).frame(width: size, height: size).background(fill, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(Lively(grows: 1.06)).accessibilityLabel(label)
        if let tip, let keys { b.hoverTip(label, keys: keys, edge: tip) } else if let tip { b.hoverTip(label, edge: tip) } else { b.help(label) }
    }
}

/// A row of choices in one pill.
struct Choices<Value: Hashable>: View {
    let options: [(Value, String)]
    let chosen: Value
    let t: Tones
    let pick: (Value) -> Void
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { v, name in
                Button { pick(v) } label: {
                    Text(name).letters(13, .semibold).lineLimit(1).fixedSize().padding(.horizontal, 13).frame(height: 30)
                        .foregroundStyle(v == chosen ? t.page.color : t.ink)
                        .background(v == chosen ? t.ink : .clear, in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(Lively()).accessibilityAddTraits(v == chosen ? .isSelected : [])
            }
        }
        .padding(3).background(t.soft, in: Capsule())
    }
}

// MARK: - Songs

/// Makes anything that shows a song, album, artist or mood clickable: it opens or plays, and has the right-click menu.
struct ItemButton<Label: View>: View {
    let item: MediaItem
    /// The songs it stands in, so the next one plays after it.
    var list: [MediaItem] = []
    var playlist: PlaylistContext? = nil
    var grows: CGFloat = 1
    @ViewBuilder let label: (_ playing: Bool) -> Label
    @ObservedObject private var now = PlayerController.shared.now
    @Environment(\.playSong) private var playSong

    var body: some View {
        let playing = item.videoId != nil && now.videoId == item.videoId
        Button { open(playing) } label: { label(playing).contentShape(Rectangle()) }
            .buttonStyle(Lively(grows: grows))
            .contextMenu { ItemMenu(item: item, playlistContext: playlist.map { ($0.id, $0.editable) }) { playlist?.removed(item) } }
            .accessibilityLabel(item.subtitle.isEmpty ? item.title : "\(item.title), \(item.kind.isPlayable ? item.artistLine : item.subtitle)")
            .accessibilityAddTraits(playing ? .isSelected : [])
    }

    private func open(_ playing: Bool) {
        let player = PlayerController.shared
        guard item.videoId != nil else { AppModel.shared.open(item); return }
        if playing { player.togglePlayPause(); return }
        if playSong?(item) == true { return }
        let tracks = list.compactMap(\.track)
        if let i = tracks.firstIndex(where: { $0.videoId == item.videoId }), tracks.count > 1 { player.play(tracks: tracks, startAt: i) } else { player.play(item) }
    }
}

/// The length of a song, looked up when the page didn't bring it.
struct Length: View {
    let item: MediaItem
    @ObservedObject private var durations = DurationCache.shared
    var body: some View {
        let d = item.duration ?? item.videoId.flatMap(durations.duration)
        Text(d.map(formatTime) ?? "").font(.system(size: 13, weight: .semibold).monospacedDigit()).lineLimit(1).fixedSize()
            .onAppear { if item.duration == nil, let v = item.videoId { durations.request(v) } }
    }
}

/// Three little bars that dance while a song plays.
struct Bars: View {
    @ObservedObject private var now = PlayerController.shared.now
    // In the colour of the text around them.
    var body: some View { Rectangle().frame(width: 16, height: 16).mask { PlayingBars(animating: now.isPlaying).frame(width: 16, height: 16) } }
}

/// A plain line for one song: cover, title over artist, length.
struct SongLine: View {
    let item: MediaItem
    var list: [MediaItem] = []
    /// Its place in a chart, printed large in this colour.
    var rank: (Int, Color)? = nil
    var cover = true
    var radius: CGFloat = 9
    /// A thin line above.
    var ruled = false
    @Environment(\.paint) private var paint
    @Environment(\.look) private var look
    var body: some View {
        ItemButton(item: item, list: list) { playing in
            HStack(spacing: 12) {
                if let rank { Text("\(rank.0)").font(look.theme.poster(28)).foregroundStyle(rank.1).frame(width: 36) }
                if cover { Cover(item.thumbnail, 42, radius: radius).overlay { if playing { Bars().padding(8).background(.black.opacity(0.5), in: Circle()).foregroundStyle(.white) } } }
                VStack(alignment: .leading, spacing: 1) {
                    FitText(text: item.title, size: 14, letters: .plain(.semibold), colour: paint)
                    Text(item.artistLine).letters(13).lineLimit(1).opacity(0.9)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Length(item: item).opacity(0.9)
            }
            .frame(height: 58)
            .overlay(alignment: .top) { if ruled { Rectangle().fill(paint.opacity(0.2)).frame(height: 1) } }
        }
    }
}

/// A song on a strip of its own cover.
struct SongCard<Lead: View>: View {
    let item: MediaItem
    /// Song k of n: which strip of the cover it shows.
    var k = 0, n = 1
    var list: [MediaItem] = []
    var playlist: PlaylistContext? = nil
    var h: CGFloat = 56, radius: CGFloat = 16, gap: CGFloat = 13, pad: CGFloat = 14
    /// The colour of the card while its song plays.
    var playing: NSColor
    /// A colour of its own in place of the cover's.
    var fill: NSColor? = nil
    /// Big letters at this size, or a plain title.
    var big: CGFloat? = nil
    var titleSize: CGFloat = 15, weight: NSFont.Weight = .bold
    var sub: String? = nil
    /// Off: the plain colour without the picture.
    var frost = true, light = false
    var border: (Color, CGFloat)? = nil
    let t: Tones
    /// What stands in front of the title: a number, a cover. It gets whether the song plays and the text colour.
    @ViewBuilder let lead: (Bool, Color) -> Lead

    var body: some View {
        ItemButton(item: item, list: list, playlist: playlist) { on in
            WithCover(item.thumbnail) { cover in
                let back = on ? playing : fill ?? t.calm(cover, 0.05), text = light && !on ? Color.ink : t.on(back)
                let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                HStack(spacing: gap) {
                    lead(on, text)
                    VStack(alignment: .leading, spacing: 1) {
                        if let big { FitText(text: item.title, size: big, colour: text) } else { FitText(text: item.title, size: titleSize, letters: .plain(weight), colour: text) }
                        if let sub { Text(sub).letters(13).lineLimit(1) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if on { Bars() }
                    Length(item: item)
                }
                .padding(.leading, pad).padding(.trailing, 18).frame(height: h).paint(text)
                .background { ZStack { back.color; if frost, !on { Frost(url: item.thumbnail, k: k, n: n, light: light) } } }
                .clipShape(shape)
                .overlay { if let border { shape.strokeBorder(border.0, lineWidth: border.1) } }
            }
        }
    }
}

// MARK: - Moods

enum Moods {
    /// The colours of the moods people know. Everything else takes YouTube's colour, or one picked by its name.
    private static let known: [(String, String)] = [("party", "#E31F5B"), ("relax", "#0A8060"), ("focus", "#5A2FE0"), ("energ", "#FF7A3D"), ("sleep", "#1B63CB"),
        ("romance", "#C2187E"), ("feel good", "#FFC629"), ("commute", "#0B6A66"), ("workout", "#C91C27"), ("sad", "#3A2C8F"), ("gaming", "#2F6FB0"), ("chill", "#4F5440")]
    private static let icons: [(String, String)] = [("party", "Party"), ("relax", "Relax"), ("focus", "Focus"), ("energ", "Energize"), ("sleep", "Sleep"), ("romance", "Romance"),
        ("feel good", "Feel good"), ("commute", "Commute"), ("workout", "Workout"), ("sad", "Sad"), ("gaming", "Gaming"), ("chill", "Chill")]

    static func icon(_ title: String) -> String? { let n = title.lowercased(); return icons.first { n.hasPrefix($0.0) }?.1 }

    @MainActor static func colour(_ title: String, tile: UInt32?, _ t: Tones) -> NSColor {
        let n = title.lowercased()
        if let hex = known.first(where: { n.hasPrefix($0.0) })?.1 { return t.calm(NSColor(hex: t.dark && hex == "#FFC629" ? "#C27A00" : hex)) }
        return t.calm(CoverColours.resolved(MoodLook.colour(for: title, tile: tile), dark: t.dark))
    }
}

/// A cover from your own Home in a mood's colour. `clear`…`full`: where the picture starts and where it is whole.
struct MoodPicture: View {
    let title: String
    let colour: NSColor
    var clear = UnitPoint(x: 0.16, y: 0.7), full = UnitPoint(x: 0.72, y: 0.36)
    @ObservedObject private var model = AppModel.shared
    @State private var picture: CGImage?
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let ink = 1.05 / (colour.luminance + 0.05) < 3.6, dark = scheme == .dark
        let cover = model.moodCovers[title.lowercased()] ?? MoodLook.cover(for: title, from: model.moodArt)
        colour.color.overlay {
            if let picture {
                GeometryReader { g in
                    let side = max(g.size.width, g.size.height)
                    Image(decorative: picture, scale: 1).resizable().frame(width: side, height: side)
                        .offset(x: (g.size.width - side) / 2, y: (g.size.height - side) * 0.35)
                }
                .mask(LinearGradient(colors: [.clear, .black], startPoint: clear, endPoint: full)).opacity(ink ? 0.6 : 0.9)
            }
        }
        .clipped()
        .task(id: "\(cover?.absoluteString ?? "")|\(colour)|\(dark)") {
            guard let cover else { return }
            picture = await ImageLoader.shared.moodPicture(cover, colour: colour, ink: ink, dark: dark)
        }
    }
}

/// A mood as a wide card: icon at the top, name at the bottom, a picture behind.
struct MoodCard: View {
    let item: MediaItem
    let h: CGFloat
    var radius: CGFloat = 20
    let t: Tones
    var body: some View {
        let c = Moods.colour(item.title, tile: item.tileColor, t), text = t.on(c)
        ItemButton(item: item) { _ in
            FitText(text: item.title, size: min(40, h * 0.34), colour: text)
                .padding(.leading, 16).padding(.trailing, 12).padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading).frame(height: h, alignment: .bottom)
                .overlay(alignment: .topLeading) { if let i = Moods.icon(item.title) { Icon(i, 30).padding(.leading, 16).padding(.top, 14) } }
                .paint(text)
                .background { MoodPicture(title: item.title, colour: c) }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

/// A genre: a low card with its name on a strip of a cover.
struct GenreCard: View {
    let item: MediaItem
    var k = 0
    var radius: CGFloat = 18
    let t: Tones
    @ObservedObject private var model = AppModel.shared
    var body: some View {
        let cover = item.thumbnail ?? MoodLook.cover(for: item.title, from: model.moodArt)
        ItemButton(item: item) { _ in
            WithCover(cover) { colour in
                FitText(text: item.title, size: 15, letters: .plain(.bold), colour: self.t.white)
                    .padding(.leading, 18).padding(.trailing, 18).frame(maxWidth: .infinity, alignment: .leading).frame(height: 62)
                    .background { ZStack { self.t.calm(colour, 0.05).color; Frost(url: cover, k: k % 5, n: 5) } }
                    .clipShape(RoundedRectangle(cornerRadius: min(radius, 31), style: .continuous))
            }
        }
    }
}

// MARK: - Things people read about an item

extension MediaItem {
    /// "Album", "Playlist", "Artist" …
    var kindName: String {
        switch kind {
        case .unknown, .mood: return ""
        case .ep: return "EP"
        default: return kind.rawValue.capitalized
        }
    }
    /// Who made it, without the word "Album" that YouTube puts in front.
    var maker: String {
        let parts = subtitle.components(separatedBy: " • ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let rest = parts.first.map { $0.caseInsensitiveCompare(kindName) == .orderedSame } == true ? Array(parts.dropFirst()) : parts
        return rest.isEmpty ? (artists.isEmpty ? subtitle : artistLine) : rest.joined(separator: ", ")
    }
}

// MARK: - Small helpers

/// A steady number for a title, so the same album always leans the same way.
func steadyNumber(_ s: String, below n: Int) -> Int {
    s.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % n
}

/// The colour and the cover that belong to a mood or genre: always the same ones for the same name.
enum MoodLook {
    /// `tile` is YouTube's own colour for it, when it gives one; without it, the name picks a colour.
    static func colour(for title: String, tile: UInt32?) -> Color {
        let c = tile.map { NSColor(srgbRed: CGFloat(($0 >> 16) & 0xFF) / 255, green: CGFloat(($0 >> 8) & 0xFF) / 255, blue: CGFloat($0 & 0xFF) / 255, alpha: 1) }
            ?? NSColor(colorSpace: .sRGB, hue: CGFloat(steadyNumber(title, below: 12)) / 12, saturation: 0.7, brightness: 0.8, alpha: 1)
        // YouTube's pale colours get the depth white words need.
        let deep = NSColor(colorSpace: .sRGB, hue: c.hueComponent, saturation: max(0.62, c.saturationComponent), brightness: c.brightnessComponent, alpha: 1)
        return Color(light: deep.calmed(to: 0.14), dark: deep.calmed(to: 0.055))
    }

    static func cover(for title: String, from art: [URL]) -> URL? { art.isEmpty ? nil : art[steadyNumber(title, below: art.count)] }
}

extension Track {
    /// The song as an item, for views and menus that take any kind of item.
    var asItem: MediaItem {
        MediaItem(id: videoId, kind: isVideo ? .video : .song, title: title, subtitle: artistLine, thumbnail: thumbnail,
                  videoId: videoId, artists: artists, album: album, duration: duration, isExplicit: isExplicit)
    }
}
