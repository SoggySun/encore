// Backstage: laminated passes on straps, wristbands and a guest list.
// The mock-up it follows is branding/themes/Backstage/theme.js.

import SwiftUI

final class BackstageDesign: ThemeDesign {
    override var round: CGFloat { 13 }

    // MARK: Pieces

    /// The colours the passes on Home and Explore take in turn.
    private static let colours = ["#C3173F", "#0B6A66", "#F23FA9", "#1650C8", "#C9431A", "#5A2FE0", "#7A4A12", "#0A8060"].map { NSColor(hex: $0) }
    private func colour(_ k: Int) -> NSColor { t.calm(Self.colours[k % Self.colours.count]) }
    /// The strap that goes with a pass of this colour.
    private func strapOf(_ c: NSColor) -> NSColor { c.mixed(with: .white, t.dark ? 0.24 : 0.5) }

    /// One pass hanging from the rail above it. `tilt` is its place in the row; nil hangs it straight.
    private func pass(_ i: MediaItem, _ W: CGFloat, _ c: NSColor, strap: NSColor, tilt: Int?, sub: String, foot: String) -> some View {
        let down = tilt.map { [56, 84, 62, 94, 70, 80][$0 % 6] * 0.8 } ?? 52, text = t.on(c), mood = i.kind == .mood
        return ZStack(alignment: .top) {
            Strap(x: W / 2, y: down, colour: strap.lighter.color)
            PassCard(W: W, h: W * 1.57, c: c, hole: CGRect(x: 40, y: W * 0.055, width: 40, height: 9), t: t) {
                VStack(alignment: .leading, spacing: 0) {
                    if mood { self.moodSquare(i.title, W, c) } else { Cover(i.thumbnail, W * 0.86, radius: W * 0.05, symbol: i.kind == .artist ? "person.fill" : "music.note") }
                    FitText(text: i.title, size: W * (mood ? 0.2 : 0.17), colour: text).padding(EdgeInsets(top: 10, leading: 1, bottom: 1, trailing: 4))
                    Text(sub).letters(13, .semibold).lineLimit(1)
                }.padding(.top, W * 0.15).padding(.horizontal, W * 0.07)
            }
            .overlay(alignment: .bottomLeading) { Text(foot).letters(13, .bold).lineLimit(1).foregroundStyle(text).padding(.leading, W * 0.08).padding(.bottom, W * 0.05) }
            .shadow(color: .black.opacity(0.3), radius: 13, y: 12)
            .rotationEffect(.degrees(tilt.map { [-2, 1.4, -1, 2, -1.6, 1.2][$0 % 6] } ?? 0), anchor: .top)
            .padding(.top, down)
        }.frame(width: W)
    }

    /// The picture on the pass of a mood, with its sign in the corner.
    private func moodSquare(_ name: String, _ W: CGFloat, _ c: NSColor) -> some View {
        MoodPicture(title: name, colour: c.mixed(with: t.carriesWhite(c) ? .black : .white, 0.2), clear: UnitPoint(x: -1, y: 0), full: .topLeading)
            .frame(width: W * 0.86, height: W * 0.86)
            .overlay(alignment: .bottomLeading) { if let icon = Moods.icon(name) { Icon(icon, W * 0.17).foregroundStyle(t.on(c)).padding(W * 0.06) } }
            .clipShape(RoundedRectangle(cornerRadius: W * 0.05, style: .circular))
    }

    /// How many passes hang side by side: one fewer when that fills the last rail.
    private func across(_ count: Int, _ W: CGFloat, _ ideal: CGFloat, _ low: Int = 3, _ high: Int = 6) -> Int {
        let n = columns(W, ideal, low, high)
        return count > n && count % n != 0 && n > 3 && count % (n - 1) == 0 ? n - 1 : n
    }

    /// Passes in rows, each row on a rail. Without `colours` (the pass, its strap) every pass takes the colour of its own cover.
    private func hang(_ items: [MediaItem], all: [MediaItem]? = nil, _ W: CGFloat, n: Int, tilts: Bool = false, from: Int = 0,
                      sub: @escaping (MediaItem) -> String = { $0.maker }, foot: @escaping (MediaItem) -> String = { $0.kindName },
                      colours: ((Int, MediaItem) -> (NSColor, NSColor))? = nil) -> AnyView {
        let w = columnWidth(W, n, 26)
        return VStack(alignment: .leading, spacing: 34) {
            ForEach(Array(stride(from: 0, to: items.count, by: n)), id: \.self) { first in
                VStack(alignment: .leading, spacing: -4) {
                    Rail(W: W, dark: self.t.dark).zIndex(1)
                    HStack(alignment: .top, spacing: 26) {
                        ForEach(Array(items[first..<min(first + n, items.count)].enumerated()), id: \.element.id) { k, item in
                            let place = k + first / n * 3 + from
                            ItemButton(item: item, list: all ?? items) { _ in
                                if let pair = colours?(place, item) {
                                    self.pass(item, w, pair.0, strap: pair.1, tilt: tilts ? place : nil, sub: sub(item), foot: foot(item))
                                } else {
                                    WithCover(item.thumbnail) { cover in
                                        let c = self.t.calm(cover)
                                        self.pass(item, w, c, strap: self.strapOf(c), tilt: tilts ? place : nil, sub: sub(item), foot: foot(item))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }.frame(width: W, alignment: .leading).any()
    }

    /// The first ones of a section. Everything when there is no "See all" that leads to the rest.
    private func shown(_ s: PageSection, _ most: Int) -> [MediaItem] { s.more == nil ? s.items : Array(s.items.prefix(most)) }

    /// One row of straight passes: in the colours of their covers, or all in one colour.
    private func row(_ s: PageSection, _ W: CGFloat, _ c: NSColor? = nil, sub: @escaping (MediaItem) -> String = { $0.maker }, foot: @escaping (MediaItem) -> String = { $0.kindName }) -> AnyView {
        let n = columns(W, 215, 3, 6), strap = t.bright
        return hang(shown(s, n), all: s.all ?? s.items, W, n: n, sub: sub, foot: foot, colours: c.map { c in { _, _ in (self.t.calm(c), strap) } })
    }
    /// One row of passes in turning colours, each leaning its own way.
    private func leaning(_ s: PageSection, _ W: CGFloat, from: Int = 0) -> AnyView {
        let n = columns(W, 210, 3, 7)
        return hang(shown(s, n), all: s.all ?? s.items, W, n: n, tilts: true, from: from) { k, _ in (self.colour(k), self.colour(k)) }
    }

    /// Wristbands next to each other: two or three across, at most nine.
    private func bands(_ s: PageSection, _ W: CGFloat, _ band: @escaping (MediaItem, Int, Bool) -> Band) -> AnyView {
        let wide = W > 1080
        return Columns(items: shown(s, wide ? 9 : 8), n: wide ? 3 : 2, gap: 12, W: W) { g, k, _ in
            ItemButton(item: g, list: s.all ?? s.items) { playing in band(g, k, playing) }
        }.any()
    }
    /// Songs on wristbands in the theme's colour.
    private func songBands(_ s: PageSection, _ W: CGFloat, numbers: Bool) -> AnyView {
        bands(s, W) { g, k, on in Band(title: (numbers ? "\(k + 1)  " : "") + g.title, end: g.duration.map(formatTime) ?? "", url: g.thumbnail, cover: true, playing: on, c: self.t.deep, t: self.t) }
    }
    /// Songs on wristbands printed with the picture of their own album.
    private func printed(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 1080 ? 3 : W > 560 ? 2 : 1
        return Columns(items: shown(s, n == 3 ? 9 : 8), n: n, gap: 12, W: W) { g, k, _ in
            SongCard(item: g, k: k % 3, n: 3, list: s.all ?? s.items, h: 62, radius: 13, gap: 14, playing: self.t.bright, big: 25, t: self.t) { _, _ in
                Holes(); Cover(g.thumbnail, 44, radius: 9)
            }.shadow(color: .black.opacity(0.2), radius: 6, y: 5)
        }.any()
    }

    /// The wide pass on two straps.
    private func wide(_ c: TopContent, _ W: CGFloat, _ H: CGFloat, _ back: NSColor, _ strap: NSColor) -> some View {
        let z = min(100, H * 0.37), s = H - 56, text = t.on(back)
        return VStack(spacing: -4) {
            Rail(W: W, dark: t.dark).zIndex(1)
            ZStack(alignment: .topLeading) {
                ForEach([0.16, 0.84], id: \.self) { f in Strap(x: W * f, y: 52, spread: 24, line: 14, clipUp: 10, end: 6, colour: strap.color) }
                HStack(spacing: 28) {
                    Cover(c.url, s, radius: c.round ? s / 2 : 16)
                    VStack(alignment: .leading, spacing: H > 220 ? 15 : 10) {
                        Text(c.small).letters(14, .semibold).lineLimit(1).frame(height: 14)
                        FitText(text: c.title, size: z, colour: text, lineHeight: 0.82).padding(.leading, -2).padding(.bottom, -0.08 * z)
                        Text(c.sub).letters(14, .semibold).lineLimit(1).frame(height: 14)
                        ActionRow(c: c, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: text)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 28).frame(width: W, height: H).paint(text)
                .background { RoundedRectangle(cornerRadius: 26, style: .circular).fill(back.color).shadow(color: .black.opacity(0.3), radius: 17, y: 16) }
                .padding(.top, 52)
            }
        }.frame(width: W)
    }

    /// A big pass that hangs from the top edge of the page: `x` is its middle, `y` where the card starts.
    private func drop<V: View>(_ x: CGFloat, _ y: CGFloat, _ W: CGFloat, _ H: CGFloat, _ c: NSColor, _ strap: NSColor, _ lean: Double, @ViewBuilder _ inner: @escaping () -> V) -> some View {
        ZStack(alignment: .topLeading) {
            Strap(x: x, top: -10, y: y, spread: W * 0.17, foot: 8, line: W * 0.06, clip: CGSize(width: 24, height: 38), clipUp: 14, end: 12, colour: strap.color)
            PassCard(W: W, h: H, radius: W * 0.085, c: c, hole: CGRect(x: 0, y: W * 0.05, width: 52, height: 11), t: t) {
                VStack(alignment: .leading, spacing: 0) { inner() }.padding(.top, W * 0.13).padding(.horizontal, W * 0.065)
            }
            .paint(t.on(c)).shadow(color: .black.opacity(0.38), radius: 28, y: 26).rotationEffect(.degrees(lean), anchor: .top).at(x - W / 2, y)
        }
    }

    /// The buttons of a page: Play in the text colour, the rest see-through.
    private func buttons(_ c: TopContent) -> ActionRow { ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink) }

    /// A heading and what stands under it. `gap` is the space under it.
    /// A long list without "See all" comes rail by rail, `rail` passes each, so only what you see is drawn.
    private func part(_ s: PageSection?, _ w: CGFloat, gap: CGFloat = 42, rail: Int? = nil, _ body: (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let head = s.title.isEmpty ? [] : [PageRow(s.id + ".title", 27, gap: 16) { SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: w - 56).padding(.horizontal, 28) }]
        guard let n = rail, s.items.count > 3 * n, s.rows == nil else { return head + [PageRow(s.id, 340, gap: gap) { body(s, w - 56).padding(.horizontal, 28) }] }
        return head + stride(from: 0, to: s.items.count, by: n).map { i in
            var p = s
            p.items = Array(s.items[i..<min(i + n, s.items.count)]); p.all = s.all ?? s.items
            return PageRow("\(s.id).\(i)", 400, gap: i + n < s.items.count ? 34 : gap) { body(p, w - 56).padding(.horizontal, 28) }
        }
    }
    /// The last sections of a page: covers hang in one row, everything else is drawn as usual.
    private func rest(_ list: [PageSection], _ w: CGFloat) -> [PageRow] {
        list.flatMap { s in
            s.kind == .cards ? part(s, w, gap: 34) { self.row($0, $1) } : s.kind == .people ? part(s, w, gap: 34) { self.row($0, $1, sub: { _ in "" }) } : section(s, w)
        }
    }

    // MARK: The kit

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: songColumns(s, W, 390), gap: 12, W: W) { g, k, _ in
            SongCard(item: g, k: k % 3, n: 3, list: s.all ?? s.items, playlist: s.playlist, h: 64, radius: 13, gap: 14, playing: self.t.bright, sub: g.artistLine, t: self.t) { _, _ in
                Holes()
                if s.ranked { Text("\(s.start + k + 1)").font(self.look.theme.poster(30)).fixedSize().frame(width: 32) }
                Cover(g.thumbnail, 46, radius: 9)
            }.shadow(color: .black.opacity(0.2), radius: 6, y: 5)
        }.any()
    }

    /// The passes of the kit; the number across is worked out from the whole list, so that parts of it line up.
    private func passes(_ s: PageSection, _ W: CGFloat, _ n: Int) -> AnyView {
        switch s.kind {
        case .people: return hang(whole(s, n), all: s.all, W, n: n, sub: { _ in "" }, foot: { _ in "Artist" }) { _, _ in (self.t.calm(self.t.deep), self.t.bright) }
        case .moods: return hang(whole(s, n), W, n: n, sub: { _ in "" }, foot: { _ in "Mix" }) { _, m in
            let c = Moods.colour(m.title, tile: m.tileColor, self.t)
            return (c, self.strapOf(c))
        }
        default: return hang(whole(s, n), all: s.all, W, n: n)
        }
    }
    private func acrossFor(_ s: PageSection, _ W: CGFloat) -> Int { across(s.rows == 1 ? 0 : s.items.count, W, s.kind == .cards ? 215 : 200, 3, 7) }
    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { passes(s, W, acrossFor(s, W)) }
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView { passes(s, W, acrossFor(s, W)) }
    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView { passes(s, W, acrossFor(s, W)) }

    /// Long lists of passes come rail by rail.
    override func section(_ s: PageSection, _ w: CGFloat) -> [PageRow] {
        guard s.rows == nil, s.kind == .cards || s.kind == .people else { return super.section(s, w) }
        let n = acrossFor(s, w - 56)
        return part(s, w, rail: n) { self.passes($0, $1, n) }
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        wide(c, w - 56, clamp(196, h * 0.3, 270), t.calm(t.deep), t.bright).padding(.horizontal, 28).padding(.top, 16).any()
    }

    /// A small pass with only a cover on it.
    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        WithCover(url) { cover in
            let c = self.t.calm(cover), W = s * 0.72
            ZStack(alignment: .top) {
                Strap(x: s / 2, y: s * 0.2, spread: s * 0.12, foot: s * 0.03, line: s * 0.06, clip: CGSize(width: s * 0.09, height: s * 0.14), clipUp: s * 0.06, colour: self.strapOf(c).lighter.color)
                PassCard(W: W, h: s * 0.8, c: c, hole: CGRect(x: 0, y: W * 0.045, width: W * 0.2, height: W * 0.05), t: self.t) { Cover(url, W * 0.86, radius: W * 0.05).padding(.top, W * 0.15).padding(.horizontal, W * 0.07) }.padding(.top, s * 0.2)
            }.frame(width: s, height: s)
        }.any()
    }

    /// A whole pass with its name, for the wall of covers on the sign-in page.
    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        WithCover(item.thumbnail) { cover in
            let c = self.t.calm(cover)
            self.pass(item, s, c, strap: self.strapOf(c), tilt: nil, sub: item.maker, foot: item.kindName)
        }.any()
    }

    /// A pass with a purple edge at the top.
    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        VStack(spacing: 0) {
            t.calm(NSColor(hex: "#A02073")).color.frame(height: 26)
            inner.frame(width: W)
        }.frame(width: W).background(t.panel(cover).color).clipShape(RoundedRectangle(cornerRadius: 24, style: .circular))
            .shadow(color: .black.opacity(0.45), radius: 40, y: 30).paint(t.ink).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        ZStack(alignment: .topLeading) {
            ForEach([0.16, 0.84], id: \.self) { f in Strap(x: W * f, top: -140, y: 0, foot: 7, line: 14, clip: CGSize(width: 20, height: 30), clipUp: 8, end: 8, colour: self.t.bright.color) }
            inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 24, style: .circular)).shadow(color: .black.opacity(0.42), radius: 30, y: 26)
        }.frame(width: W, height: H).any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = min(h * 0.46, w * 0.36)
        return Board(w: w, h: h) {
            Beams(w: w, h: h, t: self.t)
            self.drop(w / 2, h * 0.2, W, W * 1.45, self.t.deep, self.t.bright, -1.4) {
                VStack(spacing: W * 0.09) { AppMark(size: W * 0.76); Poster("Encore", W * 0.33) }.padding(.top, W * 0.06).frame(maxWidth: .infinity)
            }
        }.any()
    }

    // MARK: Home and Explore

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let more = h > 760 && !(c.again?.items ?? []).isEmpty
        var out = [PageRow("stage", h - 76, gap: 26) {
            Board(w: w, h: h - 76) {
                Beams(w: w, h: h, t: self.t)
                self.stage(c, w, h - 104 - (more ? 128 : 0))
                if more, let again = c.again { self.chips(again, w).at(28, h - 232) }
            }
        }]
        if let first = c.sections.first { out += first.kind == .cards ? part(first, w) { self.leaning($0, $1) } : section(first, w) }
        out += part(c.quick, w) { s, W in self.plainSongs(s, W - 48, line: true).padding(.horizontal, 24).padding(.vertical, 12).background(self.t.soft, in: RoundedRectangle(cornerRadius: 20, style: .circular)).any() }
        out += part(c.moods, w) { s, W in self.bands(s, W) { m, _, _ in Band(title: m.title, end: "", mood: true, c: Moods.colour(m.title, tile: m.tileColor, self.t), t: self.t) } }
        out += part(c.again, w, gap: 34) { self.leaning($0, $1, from: 3) }
        return out + c.sections.dropFirst().flatMap { section($0, w) }
    }

    /// The passes on stage: what you played last is the big one in the middle, the first shelf hangs around it.
    private func stage(_ c: HomeContent, _ w: CGFloat, _ room: CGFloat) -> some View {
        var others = c.first?.items ?? []
        // What you played last may be on that shelf too; it hangs only once.
        if let lead = c.lead { others.removeAll { $0.title == lead.title } }
        let middle = c.lead == nil && !others.isEmpty ? others.removeFirst() : nil
        let most = w > 1240 ? 5 : w > 900 ? 4 : 3, n = others.count > 3 ? most : others.count > 1 ? 2 : 1, mid = n / 2, each = w / CGFloat(n)
        let list = c.first?.items ?? []
        return ForEach(0..<n, id: \.self) { k in
            // Place j of the five that the mock-up draws; the middle one is always the third.
            let j = k + 2 - mid, H0 = min(room * 0.7, each * 1.46), x = each * (CGFloat(k) + 0.5)
            if k == mid {
                let H = H0 * 1.14, y = room - H - 30
                if let lead = c.lead {
                    WhilePlaying(c: lead) { lead in Button(action: lead.actions.play) { self.stagePass(lead.title, lead.sub, "", lead.url, H / 1.6, H, 2, x, y, 0, icon: lead.playIcon) }.buttonStyle(Lively()).help(lead.small) }
                } else if let middle {
                    ItemButton(item: middle, list: list) { _ in self.stagePass(middle.title, middle.maker, middle.kindName, middle.thumbnail, H / 1.6, H, 2, x, y, 0, icon: "play") }
                }
            } else {
                let item = others[[0, 1, 0, 3, 2][j]]
                ItemButton(item: item, list: list) { _ in
                    self.stagePass(item.title, item.maker, item.kindName, item.thumbnail, H0 / 1.6, H0, j, x, room - H0 - 46 - [0, 34, 4, 40, 10][j] * 0.6, [-2.5, 1.5, 0, -1.5, 2.5][j])
                }
            }
        }
    }

    /// One pass on stage, with its strap from the top edge.
    private func stagePass(_ title: String, _ sub: String, _ foot: String, _ url: URL?, _ W: CGFloat, _ H: CGFloat, _ j: Int, _ x: CGFloat, _ y: CGFloat, _ lean: Double, icon: String? = nil) -> some View {
        let c = colour(j), text = t.on(c)
        return ZStack(alignment: .topLeading) {
            Strap(x: x, top: -10, y: y, spread: 34, line: 16, clip: CGSize(width: 20, height: 34), clipUp: 14, end: 10, colour: c.lighter.color)
            PassCard(W: W, h: H, c: c, hole: CGRect(x: 0, y: W * 0.055, width: 44, height: 10), t: t) {
                VStack(alignment: .leading, spacing: 0) {
                    Cover(url.map { Thumbs.upscale($0, size: 700) }, W * 0.86, radius: W * 0.05)
                    FitText(text: title, size: W * 0.19, colour: text).padding(EdgeInsets(top: 10, leading: 1, bottom: 1, trailing: 4))
                    Text(sub).letters(13, .semibold).lineLimit(1)
                }.padding(.top, W * 0.15).padding(.horizontal, W * 0.07)
            }
            .overlay(alignment: .bottomLeading) { Text(foot).letters(13, .bold).lineLimit(1).padding(.leading, W * 0.08).padding(.bottom, W * 0.055) }
            .overlay(alignment: .bottomTrailing) {
                if let icon {
                    Icon(icon, W * 0.078).offset(x: icon == "play" ? W * 0.005 : 0).foregroundStyle(self.t.dark ? Color.ink : .white).frame(width: W * 0.17, height: W * 0.17)
                        .background(self.t.dark ? self.t.whiteFill : .ink, in: Circle()).shadow(color: .black.opacity(0.28), radius: 9, y: 6).padding(.trailing, W * 0.07).padding(.bottom, W * 0.055)
                }
            }
            .paint(text).shadow(color: .black.opacity(0.36), radius: icon != nil ? 28 : 15, y: icon != nil ? 28 : 14).rotationEffect(.degrees(lean), anchor: .top).at(x - W / 2, y)
        }
    }

    /// Small covers in one line at the foot of the first screen.
    private func chips(_ s: PageSection, _ w: CGFloat) -> some View {
        let n = Int(clamp(1, (w - 40) / 225, 6))
        return VStack(alignment: .leading, spacing: 12) {
            SectionHead(section: s, t: t) { self.title(s.title) }
            Columns(items: Array(s.items.prefix(n)), n: n, gap: 18, W: w - 56) { x, _, _ in
                ItemButton(item: x, list: s.all ?? s.items) { _ in
                    HStack(spacing: 11) {
                        Cover(x.thumbnail, 52, radius: 11)
                        VStack(alignment: .leading, spacing: 2) {
                            FitText(text: x.title, size: 14, letters: .plain(.semibold), colour: self.t.ink)
                            Text(x.maker).letters(13).foregroundStyle(self.t.dim).lineLimit(1)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }.frame(width: w - 56)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        var out: [PageRow] = []
        if let s = c.new, !s.items.isEmpty {
            // Two rails of new releases.
            let W = w - 56, n = across(s.items.count, W, clamp(210, h * 0.29, 280), 3, 7), items = shown(s, max(n, min(2 * n, s.items.count / n * n)))
            out = [PageRow("head", 74, gap: 0) {
                       HStack(spacing: 14) {
                           self.title(s.title); Text(s.note ?? "Fresh passes this week").letters(14).foregroundStyle(self.t.dim).lineLimit(1); Spacer(minLength: 0)
                           if w > 720 { ExploreTabs(t: self.t) }
                       }.besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
                   },
                   PageRow("new", 900, gap: 34) { self.hang(items, all: s.items, W, n: n, tilts: true) { k, _ in (self.colour(k), self.colour(k)) }.padding(.horizontal, 28) }]
        }
        out += part(c.charts, w) { s, W in self.bands(s, W) { g, k, on in Band(title: "\(k + 1)  \(g.title)", end: g.artistLine, url: g.thumbnail, cover: true, playing: on, c: self.colour(k), t: self.t) } }
        out += part(c.moods, w) { s, W in
            let n = columns(W, 170, 4, 7)
            return self.hang(self.shown(s, n), W, n: n, tilts: true, sub: { _ in "" }, foot: { _ in "Mix" }) { _, m in let c = Moods.colour(m.title, tile: m.tileColor, self.t); return (c, c) }
        }
        return out + c.sections.flatMap { section($0, w) }
    }

    // MARK: Library, album, artist, search

    /// Calmer than the other pages: straight passes, one colour to a row.
    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let n = columns(w - 56, 215, 3, 6)
        var lists = c.playlists
        lists?.items.removeAll { $0.kind == .album }
        let albums = PageSection(id: "library.albums", title: "Albums", kind: .cards, items: (c.playlists?.items ?? []).filter { $0.kind == .album })
        return [PageRow("head", 74, gap: 0) {
                    HStack(spacing: 14) { self.title("Library"); Spacer(minLength: 0); c.tabs; Pill(title: "New playlist", icon: "plus", fill: self.t.ink, text: self.t.page.color, small: true, action: c.newPlaylist) }.besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
                },
                PageRow("liked", 320, gap: 38) { self.wide(c.liked, w - 56, clamp(196, h * 0.28, 260), self.t.deep, self.t.bright).padding(.horizontal, 28) }]
            + part(lists, w, gap: 34, rail: n) { self.row($0, $1, self.t.deep) } + part(albums, w, gap: 34, rail: n) { self.row($0, $1, .white) }
            + part(c.uploads, w) { self.songBands($0, $1, numbers: false) }
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, pw = clamp(210, min(W * 0.3, h * 0.42), 360), H = pw * 1.46, ww = W - pw - 50, two = ww > 640
        let rh = two ? clamp(48, (H + 18) / 8 - 9, 68) : 54, by = c.top.small.components(separatedBy: " by ").last ?? c.top.small
        return [PageRow("top", H + 150) {
            WithCover(c.top.url) { cover in
                let back = self.t.calm(cover)
                ZStack(alignment: .topLeading) {
                    Beams(w: w, h: H + 150, at: [0.2, 0.6], t: self.t)
                    self.drop(28 + pw / 2 + 6, 96, pw, H, back, self.strapOf(back), 0) {
                        Cover(c.top.url, pw * 0.87, radius: pw * 0.05)
                        FitText(text: c.top.title, size: pw * 0.2, colour: self.t.on(back)).padding(.top, 12).padding(.bottom, 1)
                        Text(by).letters(14, .semibold).lineLimit(1)
                        Text(c.top.sub).letters(13).opacity(0.92).lineLimit(1).padding(.top, 3)
                    }
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 14) { self.title("On the list"); Spacer(minLength: 0); self.buttons(c.top) }.frame(height: 42)
                        Columns(items: c.tracks, n: two ? 2 : 1, gap: 9, down: true, W: ww) { g, k, _ in
                            SongCard(item: g, k: k, n: c.tracks.count, list: c.tracks, h: rh, radius: 13, playing: self.t.bright, big: 24, t: self.t) { _, _ in
                                Holes(); Text("\(k + 1)").font(self.look.theme.poster(24)).fixedSize().frame(width: 26)
                            }.shadow(color: .black.opacity(0.18), radius: 5, y: 4)
                        }
                    }.frame(width: ww).padding(.leading, pw + 78).padding(.top, 24)
                }.frame(width: w, alignment: .topLeading).frame(minHeight: H + 150, alignment: .topLeading).paint(self.t.ink)
            }
        }] + rest(c.sections, w)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let hh = clamp(430, h * 0.76, 700), pw = min((hh - 120) / 1.5, (w - 56) * 0.42)
        return [PageRow("top", hh, gap: 10) {
            Board(w: w, h: hh) {
                Beams(w: w, h: hh, t: self.t)
                VStack(alignment: .leading, spacing: 0) {
                    Text([c.top.small, c.top.sub].filter { !$0.isEmpty }.joined(separator: ", ")).letters(14, .semibold).lineLimit(1)
                    FitText(text: c.top.title, size: min(200, (w - pw) * 0.22), lines: 2, colour: self.t.ink).padding(.top, 8).padding(.bottom, 18).padding(.leading, -4)
                    self.buttons(c.top)
                }.at(28, 0, w: w - pw - 150, h: hh, .leading)
                self.drop(w - pw / 2 - 70, 74, pw, pw * 1.5, self.t.deep, self.t.bright, 2.2) {
                    Cover(c.top.url, pw * 0.87, pw * 1.02, radius: pw * 0.05, focus: 0.2, symbol: "person.fill")
                    FitText(text: "Artist", size: pw * 0.2, colour: self.t.on(self.t.deep)).padding(.top, 14)
                }
            }.paint(self.t.ink)
        }] + part(c.songs, w) { self.songBands($0, $1, numbers: true) } + part(c.albums, w, gap: 34) { self.row($0, $1, .white) }
            + c.sections.flatMap { s in s.kind == .people ? part(s, w, gap: 34) { self.row($0, $1, self.t.deep, sub: { _ in "" }) } : rest([s], w) }
    }

    /// Everything here takes its colour from the cover it belongs to.
    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("field", 78, gap: 6) { c.field }]
            + (c.top.map { top in [PageRow("top", 320, gap: 38) {
                WithCover(top.url) { cover in let back = self.t.calm(cover); self.wide(self.circled(top, c.topItem), w - 56, clamp(196, h * 0.28, 260), back, self.strapOf(back)) }.padding(.horizontal, 28)
            }] } ?? []) + part(c.songs, w) { self.printed($0, $1) } + rest(c.sections, w)
    }
    /// Artists are shown in a circle.
    private func circled(_ c: TopContent, _ item: MediaItem?) -> TopContent { var c = c; c.round = c.round || item?.kind == .artist; return c }

    // MARK: Settings

    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, nw: CGFloat = w > 1000 ? 184 : 158, pw = W - nw - 28
        return VStack(alignment: .leading, spacing: 0) {
            title("Settings").besidePill().padding(.horizontal, 28).frame(height: 74)
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 9) { ForEach(c.parts) { self.settingsBand($0, c) } }.frame(width: nw).padding(.top, 46)
                ZStack(alignment: .topLeading) {
                    Strap(x: pw / 2, top: -74, y: 46, spread: 60, foot: 8, line: 18, clip: CGSize(width: 22, height: 34), clipUp: 14, end: 2, colour: self.t.bright.color)
                    self.settingsPass(c, pw).padding(.top, 46)
                }.frame(width: pw)
            }.padding(.horizontal, 28)
        }.frame(width: w, alignment: .leading).any()
    }

    /// The big pass that holds the controls.
    private func settingsPass(_ c: SettingsContent, _ pw: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .circular)
        return VStack(alignment: .leading, spacing: 6) {
            FitText(text: c.chosen.rawValue, size: 56, colour: t.ink)
            c.controls.frame(width: pw - 60, alignment: .leading)
        }
        .padding(EdgeInsets(top: 44, leading: 30, bottom: 14, trailing: 30)).frame(width: pw, alignment: .leading)
        .background { shape.fill(self.t.dark ? self.t.pageLow.color : .white).shadow(color: .black.opacity(0.24), radius: 20, y: 18) }
        .overlay { shape.strokeBorder(self.t.line, lineWidth: 2) }
        .overlay(alignment: .top) { Capsule().fill(self.t.pageLow.color).frame(width: 54, height: 11).padding(.top, 14) }
    }

    /// One part of Settings as a small wristband.
    private func settingsBand(_ p: SettingsView.Section, _ c: SettingsContent) -> some View {
        let fill = p == c.chosen ? t.bright : t.deep
        return Button { c.choose(p) } label: {
            HStack(spacing: 10) {
                Icon(p.rawValue, 20)
                Text(p.short).font(self.look.theme.poster(18.5)).tracking(-0.2).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                Clasp(w: 10, h: 24, on: fill, t: self.t)
            }
            .padding(.leading, 12).padding(.trailing, 9).frame(height: 46).foregroundStyle(self.t.on(fill))
            .background { RoundedRectangle(cornerRadius: 11, style: .circular).fill(fill.color).shadow(color: .black.opacity(0.18), radius: 5, y: 4) }.contentShape(Rectangle())
        }.buttonStyle(Lively()).accessibilityAddTraits(p == c.chosen ? .isSelected : [])
    }

    // MARK: The full-screen player

    /// One big pass hangs from the top of the window, in the light; the next songs are wristbands.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let y = clamp(84, h * 0.13, 130), pw = min((h - y - 34) / 1.36, w * 0.4), x = 60 + pw / 2 + clamp(0, (w - 1100) * 0.12, 60)
        let X2 = x + pw / 2 + clamp(40, w * 0.06, 96), W = min(660, w - X2 - 48)
        return Board(w: w, h: h) {
            Beams(w: w, h: h, at: [x / w, 0.72], t: self.t)
            self.drop(x, y, pw, pw * 1.34, self.t.deep, self.t.bright, -1.2) {
                Cover(c.url, pw * 0.87, radius: pw * 0.05)
                FitText(text: c.item.album?.name ?? c.item.title, size: pw * 0.17, colour: self.t.on(self.t.deep)).padding(.top, 14)
                Text(c.item.artistLine).letters(15, .semibold).lineLimit(1)
            }
            PlayerTop(w: w)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: min(200, W * 0.3), lines: 2, colour: self.t.ink).padding(.bottom, 6).padding(.leading, -4)
                Text(c.item.artistLine).letters(20, .semibold).lineLimit(1).padding(.bottom, 28)
                ControlBoard(W: W, fill: self.t.ink, sign: self.t.page.color)
                if h > 700, !c.next.isEmpty {
                    Text("Up next").letters(14, .bold).padding(.top, 34).padding(.bottom, 12)
                    VStack(spacing: 9) {
                        ForEach(Array(c.next.prefix(2).enumerated()), id: \.element.id) { k, g in
                            QueueButton(item: g) { Band(title: g.title, end: g.artistLine, url: g.thumbnail, cover: true, c: k == 0 ? self.t.bright : self.t.deep, t: self.t) }
                        }
                    }
                }
            }.at(X2, 64, w: W, h: h - 64, .leading)
        }.paint(t.ink).any()
    }

    /// The line being sung is printed on a wristband across the stage.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, z = min(112, H * 0.15, w * 0.066), small = clamp(20, h * 0.042, 40), after = H > 620 ? 3 : H > 420 ? 2 : 1
        return Board(w: w, h: h) {
            Beams(w: w, h: h, at: [0.24, 0.76], t: self.t)
            PlayerTop(w: w)
            LyricsOr {
                VStack(spacing: 0) {
                    if H > 520 { self.quietLine(-2, small, w) }
                    self.quietLine(-1, small, w)
                    self.sungBand(c, w, z).padding(.top, small * 0.7).padding(.bottom, small * 0.8)
                    ForEach(1...after, id: \.self) { self.quietLine($0, small, w) }
                }.frame(width: w, height: H).padding(.horizontal, -40)
            }.at(40, 66, w: w - 80, h: H)
        }.paint(t.ink).any()
    }

    /// A line before or after the one being sung.
    private func quietLine(_ d: Int, _ size: CGFloat, _ w: CGFloat) -> some View {
        LyricText(d: d, size: size, lines: 1, centred: true).opacity(d < 0 ? 0.6 : 0.95).padding(.vertical, size * 0.2).padding(.horizontal, clamp(34, w * 0.08, 130))
    }

    private func sungBand(_ c: NowContent, _ w: CGFloat, _ z: CGFloat) -> some View {
        let back = t.calm(t.deep)
        return HStack(spacing: clamp(16, w * 0.024, 38)) {
            if w > 640 { Holes(n: w > 1000 ? 4 : 2, size: z * 0.2, gap: z * 0.14, dark: 0.36) }
            if w > 900 { Cover(c.item.thumbnail ?? c.url, z * 1.5, radius: z * 0.2) }
            LyricText(d: 0, size: z, lines: 1).frame(maxWidth: .infinity, alignment: .leading)
            RoundedRectangle(cornerRadius: z * 0.1, style: .circular).fill(.black.opacity(0.34)).frame(width: z * 0.3, height: z * 1.1)
        }
        .paint(t.on(back)).padding(EdgeInsets(top: z * 0.3, leading: clamp(34, w * 0.04, 64), bottom: z * 0.26, trailing: clamp(34, w * 0.04, 64))).frame(width: w + 40)
        .background { Rectangle().fill(Paper.fill(back, light: 0.1, from: 0.18)).shadow(color: .black.opacity(0.34), radius: 20, y: 16) }
        .rotationEffect(.degrees(-1.2))
    }

    /// A wristband for every song. The end that tears off says when it starts and how long it is.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, side = w > 800, pw = side ? clamp(200, min(w * 0.25, (H - 70) / 1.42), 380) : 0, x = side ? 96 + pw : 28, W = w - x - 28
        let n = max(1, ((H - 45) / 63).rounded(.down)), rh = min(62, (H - 45) / n - 9)
        return Board(w: w, h: h) {
            Beams(w: w, h: h, at: [(56 + pw / 2) / w, 0.7], t: self.t)
            if side {
                self.drop(56 + pw / 2, 110, pw, pw * 1.3 + 36, self.t.deep, self.t.bright, -1.2) {
                    Cover(c.url, pw * 0.87, radius: pw * 0.05)
                    Text("On stage").letters(14, .semibold).padding(.top, 12)
                    FitText(text: c.item.title, size: pw * 0.17, colour: self.t.on(self.t.deep))
                    Text(c.item.artistLine).letters(14, .semibold).lineLimit(1)
                }
            }
            PlayerTop(w: w)
            QueueHead(W: W, t: self.t).at(x, 70)
            QueueScroll(x: x, y: 124, W: W, h: h) { QueueBands(c: c, W: W, h: rh, t: self.t) }
        }.paint(t.ink).any()
    }

    // MARK: The small players

    override func tall(_ c: NowContent) -> AnyView {
        let back = t.calm(t.deep)
        return Board(w: 292, h: 498) {
            self.smallStrap(146, 40, 74)
            Board(w: 292, h: 464) {
                Slot().at(124, 13)
                Cover(c.url, 252, 212, radius: 17).at(20, 44)
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.item.title, size: 48, colour: self.t.on(back)).padding(.leading, -1)
                    Text(c.item.artistLine).letters(14, .semibold).lineLimit(1).padding(.top, 1).padding(.bottom, 18)
                    TimeLine(h: 6, faint: 0.24)
                    BandKeys(s: 76, gap: 4, more: true, t: self.t).padding(.top, 20)
                }.at(22, 272, w: 248)
            }.background { RoundedRectangle(cornerRadius: 30, style: .circular).fill(back.color) }.at(0, 34)
        }.paint(t.on(back)).any()
    }

    override var miniLights: CGPoint { CGPoint(x: 14, y: 43) }
    override var menuKeys: AnyView? { BandKeys(s: 76, gap: 9, t: t).any() }
    override func sleeve(_ url: URL?, _ s: CGFloat) -> AnyView { Cover(url, s, radius: 13).any() }

    /// The strap of a small player, in a lighter shade of its pass.
    private func smallStrap(_ x: CGFloat, _ y: CGFloat, _ up: CGFloat) -> Strap {
        Strap(x: x, top: y - up, y: y, foot: 7, clip: CGSize(width: 20, height: 32), clipUp: 8, end: 6, colour: strapOf(t.calm(t.deep)).color)
    }

    override func strip(_ c: NowContent) -> AnyView {
        let back = t.calm(t.deep), paper = Paper.fill(back)
        return HStack(spacing: 0) {
            HStack(spacing: 16) {
                Cover(c.url, 88)
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.item.title, size: 29, colour: self.t.on(back))
                    Text(c.item.artistLine).letters(13, .semibold).lineLimit(1).padding(.top, 1).padding(.bottom, 9)
                    TimeLine(h: 5, faint: 0.24)
                }
            }.padding(.trailing, 16).frame(width: 230, height: 88).background(paper).clipShape(Paper.left(20, 9))
            BandKeys(s: 56, gap: 6, t: self.t).frame(width: 154, height: 88).background(paper).overlay(alignment: .leading) { TearLine() }.clipShape(Paper.right(20, 9))
        }.paint(t.on(back)).any()
    }

    /// The window around it is the pass itself, so only the holes and the ends of the clips are drawn here.
    override func menu(_ c: NowContent) -> AnyView {
        let back = t.calm(t.deep), xs: [CGFloat] = [86, 254]
        return Board(w: 340, h: 140) {
            ForEach(xs, id: \.self) { Slot().at($0 - 22, 13) }
            Cover(c.url, 96, radius: 14).at(18, 38)
            VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 42, colour: self.t.on(back)); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }.at(130, 38, w: 192, h: 96, .leading)
            ForEach(xs, id: \.self) { Clip(size: CGSize(width: 20, height: 30)).at($0 - 10, -4) }
        }.paint(t.on(back)).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        let back = t.calm(t.deep), xs: [CGFloat] = [160, 500]
        return Board(w: 660, h: 336) {
            ForEach(xs, id: \.self) { self.smallStrap($0, 28, 42) }
            Board(w: 660, h: 316) {
                back.color
                Path { p in
                    p.addLines([CGPoint(x: 440, y: 0), CGPoint(x: 330, y: 316), CGPoint(x: 520, y: 316)])
                    p.addLines([CGPoint(x: 600, y: 0), CGPoint(x: 470, y: 316), CGPoint(x: 700, y: 316)])
                }.fill(.white.opacity(0.06))
                Cover(c.url, 350, 316, focus: 0.45).mask(LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
                ForEach(xs, id: \.self) { Slot().at($0 - 22, 13) }
                VStack(alignment: .leading, spacing: 0) {
                    Text("On stage").letters(15, .semibold)
                    FitText(text: c.item.title, size: 74, colour: self.t.on(back)).padding(.leading, -3)
                    Text(c.item.artistLine).letters(17, .semibold).lineLimit(1).padding(.top, 2).padding(.bottom, 20)
                    TimeLine(h: 7, faint: 0.24)
                    BandKeys(s: 100, gap: 14, t: self.t).frame(maxWidth: .infinity).padding(.top, 22)
                }.at(346, 34, w: 286, h: 282, .leading)
            }
            .clipShape(RoundedRectangle(cornerRadius: 38, style: .circular)).shadow(color: .black.opacity(0.42), radius: 40, y: 30).at(0, 20)
            ForEach(xs, id: \.self) { Clip(size: CGSize(width: 20, height: 30)).at($0 - 10, 18) }
        }.paint(t.on(back)).any()
    }
}

// MARK: - Straps, clips and passes

private extension NSColor {
    /// A little brighter, as straps are next to their pass.
    var lighter: NSColor {
        guard let c = usingColorSpace(.sRGB) else { return self }
        return NSColor(srgbRed: min(1, c.redComponent * 1.12), green: min(1, c.greenComponent * 1.12), blue: min(1, c.blueComponent * 1.12), alpha: 1)
    }
}

/// The strap of a pass: two ribbons that come together in a metal clip. `x` is its middle, `y` the top edge of the pass.
private struct Strap: View {
    let x: CGFloat
    var top: CGFloat = 0
    let y: CGFloat
    /// How far the ribbons are from the middle, at the top and at the clip.
    var spread: CGFloat = 26, foot: CGFloat = 6
    var line: CGFloat = 13
    var clip = CGSize(width: 18, height: 30)
    /// How far the clip stands above the pass, and how far the ribbons reach behind it.
    var clipUp: CGFloat = 12, end: CGFloat = 4
    let colour: Color
    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { p in
                for side: CGFloat in [-1, 1] { p.move(to: CGPoint(x: x + side * spread, y: top)); p.addLine(to: CGPoint(x: x + side * foot, y: y + end)) }
            }.stroke(colour, lineWidth: line)
            Clip(size: clip).at(x - clip.width / 2, y - clipUp)
        }.allowsHitTesting(false)
    }
}

/// The metal clip at the end of a strap.
private struct Clip: View {
    let size: CGSize
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        RoundedRectangle(cornerRadius: size.width > 20 ? 7 : 6, style: .circular).fill(Color(hex: scheme == .dark ? "#6A6368" : "#B9B2BD")!).frame(width: size.width, height: size.height)
    }
}

/// The card of a pass with the hole its clip goes through. The hole is always in the middle; only its height and size count.
private struct PassCard<Content: View>: View {
    let W: CGFloat, h: CGFloat
    var radius: CGFloat? = nil
    let c: NSColor
    let hole: CGRect
    let t: Tones
    @ViewBuilder let content: () -> Content
    var body: some View {
        content().frame(width: W, height: h, alignment: .topLeading).foregroundStyle(t.on(c))
            .background { c.color }
            .overlay(alignment: .top) { Capsule().fill(t.page.color).frame(width: hole.width, height: hole.height).padding(.top, hole.minY) }
            .clipShape(RoundedRectangle(cornerRadius: radius ?? W * 0.1, style: .circular))
    }
}

/// The metal rail the passes hang from.
private struct Rail: View {
    let W: CGFloat
    let dark: Bool
    var body: some View {
        LinearGradient(colors: dark ? [Color(hex: "#726E73")!, Color(hex: "#4E4950")!] : [Color(hex: "#CFC8D2")!, Color(hex: "#8D8592")!], startPoint: .top, endPoint: .bottom)
            .frame(width: W + 12, height: 9).clipShape(RoundedRectangle(cornerRadius: 6, style: .circular)).frame(width: W, height: 9)
    }
}

/// Stage light that falls from the top of the page.
private struct Beams: View {
    let w: CGFloat, h: CGFloat
    var at: [CGFloat] = [0.18, 0.5, 0.82]
    let t: Tones
    var body: some View {
        ZStack {
            ForEach(at, id: \.self) { f in
                Path { p in p.addLines([CGPoint(x: w * f - 16, y: 0), CGPoint(x: w * (f - 0.17), y: h), CGPoint(x: w * (f + 0.17), y: h), CGPoint(x: w * f + 16, y: 0)]) }.fill(t.ink.opacity(0.045))
            }
        }.frame(width: w, height: h).allowsHitTesting(false)
    }
}

/// The hole in the top of a small player.
private struct Slot: View {
    var W: CGFloat = 44
    var body: some View { Capsule().fill(.black.opacity(0.42)).frame(width: W, height: 10) }
}

// MARK: - Wristbands

/// The round holes at the end of a wristband.
private struct Holes: View {
    var n = 1
    var size: CGFloat = 9, gap: CGFloat = 6
    var dark = 0.42
    var body: some View { HStack(spacing: gap) { ForEach(0..<n, id: \.self) { _ in Circle().fill(.black.opacity(dark)).frame(width: size, height: size) } } }
}

/// What closes a wristband.
private struct Clasp: View {
    var w: CGFloat = 16, h: CGFloat = 30
    let on: NSColor
    let t: Tones
    static func colour(_ on: NSColor, _ t: Tones) -> Color { t.carriesWhite(on) ? .black.opacity(0.34) : Color.ink.opacity(0.3) }
    var body: some View { RoundedRectangle(cornerRadius: w > 12 ? 5 : 4, style: .circular).fill(Self.colour(on, t)).frame(width: w, height: h) }
}

/// A wristband: a hole on the left, the clasp on the right. A mood shows its sign and its picture.
private struct Band: View {
    let title: String, end: String
    var url: URL? = nil
    var cover = false, mood = false, playing = false
    let c: NSColor
    let t: Tones
    var body: some View {
        let back = t.calm(c), text = t.on(back)
        HStack(spacing: 14) {
            if mood, let icon = Moods.icon(title) { Icon(icon, 24) } else { Circle().fill(Clasp.colour(back, t)).frame(width: 8, height: 8) }
            if cover { Cover(url, 38, radius: 8) }
            FitText(text: title, size: 26, colour: text, tracking: -0.015).frame(maxWidth: .infinity, alignment: .leading)
            if playing { Bars() }
            if !end.isEmpty { Text(end).letters(13, .semibold).monospacedDigit().lineLimit(1).frame(maxWidth: 170, alignment: .trailing).fixedSize(horizontal: end.count < 22, vertical: false) }
            Clasp(on: back, t: t)
        }
        .padding(.horizontal, 14).frame(height: 56).paint(text)
        .background { if mood { MoodPicture(title: title, colour: back, clear: UnitPoint(x: 0.2, y: 0.5), full: UnitPoint(x: 0.75, y: 0.5)) } else { back.color } }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .circular)).shadow(color: .black.opacity(0.2), radius: 6, y: 5)
    }
}

/// The paper of a wristband: a little light on top, a little shade below. And the shapes it is cut in.
private enum Paper {
    static func fill(_ c: NSColor, light: CGFloat = 0.12, from: CGFloat = 0.2) -> LinearGradient {
        LinearGradient(stops: [.init(color: c.mixed(with: .white, light).color, location: 0), .init(color: c.color, location: from), .init(color: c.color, location: 1 - from), .init(color: c.mixed(with: .black, 0.18).color, location: 1)], startPoint: .top, endPoint: .bottom)
    }
    static func left(_ big: CGFloat, _ small: CGFloat) -> UnevenRoundedRectangle { UnevenRoundedRectangle(topLeadingRadius: big, bottomLeadingRadius: big, bottomTrailingRadius: small, topTrailingRadius: small, style: .circular) }
    static func right(_ big: CGFloat, _ small: CGFloat) -> UnevenRoundedRectangle { UnevenRoundedRectangle(topLeadingRadius: small, bottomLeadingRadius: small, bottomTrailingRadius: big, topTrailingRadius: big, style: .circular) }
}

/// The dashes along which the end of a wristband tears off.
private struct TearLine: View {
    var body: some View {
        GeometryReader { g in
            Path { p in p.move(to: CGPoint(x: 1, y: 0)); p.addLine(to: CGPoint(x: 1, y: g.size.height)) }.stroke(.white.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
        }.frame(width: 2)
    }
}

/// Buttons cut from a wristband: pause is a wide band, back and next are round. `s` is how wide pause is.
private struct BandKeys: View {
    let s: CGFloat, gap: CGFloat
    /// Adds like and add at the ends.
    var more = false
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        let h = s * 0.62
        HStack(spacing: gap) {
            if more { PlayerButton(job: .like, size: 28, glyph: 20); Spacer(minLength: 0) }
            PlayerButton(job: .previous, size: h, glyph: h * 0.48, fill: .white.opacity(0.17))
            if more { Spacer(minLength: 0) }
            Button { player.togglePlayPause() } label: {
                Icon(player.isPlaying ? "pause" : "play", h * 0.48).foregroundStyle(Color.ink).frame(width: s, height: h).background(t.pill.color, in: Capsule()).contentShape(Capsule())
            }.buttonStyle(Lively(grows: 1.03)).disabled(player.current == nil).accessibilityLabel(player.isPlaying ? "Pause" : "Play").help(player.isPlaying ? "Pause" : "Play")
            if more { Spacer(minLength: 0) }
            PlayerButton(job: .next, size: h, glyph: h * 0.48, fill: .white.opacity(0.17))
            if more { Spacer(minLength: 0); PlayerButton(job: .add, size: 28, glyph: 20) }
        }
    }
}

// MARK: - Up next

/// The song before, the one that plays and all that follow, each on a wristband.
private struct QueueBands: View {
    let c: NowContent
    let W: CGFloat, h: CGFloat
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        let before = player.index.flatMap { $0 > 0 && $0 <= player.queue.count ? player.queue[$0 - 1] : nil }, starts = starts
        LazyVStack(spacing: 9) {
            if let before {
                Button { player.previous() } label: { band(before.title, before.artistLine, before.thumbnail, NSColor(hex: t.dark ? "#2A282B" : "#6C686E"), faded: true) { Icon("ok", 22) } }.buttonStyle(Lively())
            }
            band(c.item.title, c.item.artistLine, c.item.thumbnail ?? c.url, t.calm(t.deep, 0.06), playing: true) { TimeLeft() }
            ForEach(Array(c.next.enumerated()), id: \.element.id) { k, g in
                QueueButton(item: g) {
                    WithCover(g.thumbnail) { cover in
                        band(g.title, g.artistLine, g.thumbnail, t.calm(cover, 0.06)) { StartTime(after: starts[k], length: g.duration.map(formatTime) ?? "") }
                    }
                }
            }
        }
    }

    /// How many seconds after the end of this song each of the next ones starts.
    private var starts: [Double] {
        var sum = 0.0
        let lengths = player.upNext.map { $0.duration ?? 0 }
        return c.next.indices.map { k in defer { sum += lengths.indices.contains(k) ? lengths[k] : 0 }; return sum }
    }

    private func band<End: View>(_ title: String, _ by: String, _ url: URL?, _ back: NSColor, playing: Bool = false, faded: Bool = false, @ViewBuilder end: () -> End) -> some View {
        let paper = Paper.fill(back), text = t.on(back)
        return HStack(spacing: 0) {
            HStack(spacing: 14) {
                Holes(n: 2, size: 8, gap: 5.6)
                Cover(url, h - 16, radius: 9).opacity(faded ? 0.6 : 1)
                FitText(text: title, size: h * 0.47, colour: text).frame(maxWidth: .infinity, alignment: .leading)
                if W > 430 { Text(by).letters(14, .semibold).lineLimit(1).frame(maxWidth: W * 0.3, alignment: .trailing).fixedSize(horizontal: by.count < 28, vertical: false) }
                if playing { Bars().foregroundStyle(t.pill.color) }
            }.padding(.horizontal, 18).frame(maxWidth: .infinity).frame(height: h).background(paper, in: Paper.left(15, 8))
            end().letters(12.5, .semibold).lineLimit(1).frame(width: clamp(74, W * 0.12, 104), height: h).background(paper, in: Paper.right(15, 8)).overlay(alignment: .leading) { TearLine() }
        }.paint(text).shadow(color: .black.opacity(0.24), radius: 3, y: 3)
    }
}

/// "2:27 left"
private struct TimeLeft: View {
    @EnvironmentObject private var clock: PlaybackClock
    var body: some View { Text(formatTime(max(0, clock.duration - clock.time)) + " left").monospacedDigit() }
}

/// The time of day at which a song will start, and its length. It is worked out again every minute.
private struct StartTime: View {
    /// Seconds between the end of the song that plays and the start of this one.
    let after: Double
    let length: String
    var body: some View {
        TimelineView(.everyMinute) { now in
            let clock = PlayerController.shared.clock
            VStack(spacing: 0) {
                Text(Date().addingTimeInterval(max(0, clock.duration - clock.now()) + after), format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()).letters(15.5, .bold)
                Text(length)
            }.monospacedDigit()
        }
    }
}
