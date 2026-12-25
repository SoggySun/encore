// Mixtape: every album and playlist is a cassette with a handwritten label.
// The mock-up it follows is branding/themes/Mixtape/theme.js.

import SwiftUI

final class MixtapeDesign: ThemeDesign {
    override var round: CGFloat { 12 }

    // MARK: Pieces

    /// The colour of the shell of cassette `k`.
    private func shade(_ k: Int) -> NSColor { TapeLook.shade(k, t) }
    private var paper: NSColor { TapeLook.paper(t) }
    private var pen: Color { TapeLook.pen(t) }

    /// The row at the top of a page: its name, and buttons at the right.
    private func head(_ name: String, _ w: CGFloat, gap: CGFloat = 4, @ViewBuilder right: @escaping () -> some View = { EmptyView() }) -> PageRow {
        PageRow("head", 74, gap: gap) { TapeHead(name: name, w: w, t: self.t, right: right) }
    }

    /// What is written under a label: the last two parts of a line such as "2020, 16 songs, 52 min".
    private func notes(_ sub: String) -> (String, String) {
        let p = sub.components(separatedBy: ", ")
        return p.count > 1 ? (p[p.count - 2], p[p.count - 1]) : (sub, "")
    }

    /// A cassette, with the title written large beside it.
    private func intro(_ c: TopContent, _ w: CGFloat, gap: CGFloat = 36, small: String? = nil, sub: String? = nil, size: CGFloat, @ViewBuilder left: () -> some View) -> some View {
        HStack(spacing: gap) {
            left()
            VStack(alignment: .leading, spacing: 0) {
                Text(small ?? c.small).letters(14, .bold).lineLimit(1)
                Hand(text: c.title, size: size, colour: t.ink).padding(.vertical, 4)
                Text(sub ?? c.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
                ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.paint(t.ink).padding(.horizontal, 28).frame(width: w, alignment: .leading)
    }

    private func tape(_ c: TopContent, _ p: CGFloat, _ k: Int, colour: NSColor? = nil, button: Bool = false) -> Cassette {
        let n = notes(c.sub)
        return Cassette(title: c.title, url: c.url, left: n.0, right: n.1, colour: colour ?? shade(k), k: k, w: p, button: button, t: t)
    }

    /// Three tapes lying on top of each other.
    private func pile(_ xs: [MediaItem], _ p: CGFloat) -> some View {
        Board(w: p * 1.12, h: p * 0.86) {
            ForEach(Array(Array(xs.prefix(3)).enumerated().reversed()), id: \.element.id) { j, x in
                let k = 2 - j
                ItemButton(item: x) { _ in
                    Cassette(title: x.title, url: x.thumbnail, left: x.kindName, right: x.maker, colour: j == 0 ? self.t.calm(NSColor(hex: "#8A1524")) : self.shade([2, 5, 4][k]), k: [2, 5, 4][k], w: p, t: self.t)
                }.rotationEffect(.degrees([6, -5, 1.5][k])).at([p * 0.1, 0, p * 0.05][k], [0, p * 0.12, p * 0.25][k])
            }
        }
    }

    /// Cassettes in columns. `from`: the colour of the first one. `own`: each takes the colour of its cover.
    private func tapes(_ items: [MediaItem], _ W: CGFloat, _ n: Int, from: Int = 0, own: Bool = false) -> some View {
        Columns(items: items, n: n, gap: 18, rowGap: 16, W: W) { x, k, p in ItemTape(item: x, k: k + from, w: p, own: own, t: self.t) }
    }

    /// The spines of tapes in a rack.
    private func rack(_ items: [MediaItem], _ W: CGFloat, from: Int = 0, list: [MediaItem] = [], note: @escaping (MediaItem) -> String = { _ in "" }) -> some View {
        Columns(items: items, n: columns(W, 380, 1, 3), gap: 12, W: W) { x, k, w in
            ItemButton(item: x, list: list) { _ in Spine(title: x.title, url: x.thumbnail, note: note(x), colour: self.shade(k + from), w: w, t: self.t) }
        }
    }

    /// Songs as labels written by hand, in two columns that read downwards. `names`: write Side A and Side B above them.
    private func sides(_ s: PageSection, _ W: CGFloat, names: Bool, tracks: Bool = false) -> some View {
        let two = W > 640, n = two ? 2 : 1, all = s.all?.count ?? s.items.count, half = Int(ceil(Double(s.items.count) / Double(n))), cw = columnWidth(W, n, 22)
        return HStack(alignment: .top, spacing: 22) {
            ForEach(0..<n, id: \.self) { side in
                VStack(alignment: .leading, spacing: 9) {
                    if names { SideName(text: side == 0 ? "Side A" : "Side B", size: 28, t: self.t).padding(.bottom, 3) }
                    ForEach(Array(s.items.enumerated()).dropFirst(side * half).prefix(half), id: \.element.id) { i, g in
                        SongLabel(item: g, k: s.start + i, n: all, list: s.all ?? s.items, playlist: s.playlist, number: tracks || s.ranked, cover: !tracks, w: cw, t: self.t)
                    }
                }.frame(width: cw, alignment: .topLeading)
            }
        }
    }

    /// A section with its heading. `body` draws what is under it.
    private func part(_ s: PageSection?, _ w: CGFloat, _ body: @escaping (PageSection, CGFloat) -> some View) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        return [heading(s, w), PageRow(s.id, 300) { body(s, w - 56).padding(.horizontal, 28) }]
    }
    private func heading(_ s: PageSection, _ w: CGFloat) -> PageRow {
        PageRow(s.id + ".title", 28, gap: 16) { SectionHead(section: s, t: self.t) { Text(s.title).letters(22, .bold).lineLimit(1).foregroundStyle(self.t.ink) }.frame(width: w - 56, height: 27.5).padding(.horizontal, 28) }
    }

    /// A section of cassettes. A long one comes in parts, so only what you see is drawn.
    private func tapePart(_ s: PageSection?, _ w: CGFloat, _ ideal: CGFloat, from: Int = 0, own: Bool = false) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let W = w - 56, n = columns(W, ideal, 2, 5), items = whole(s, n), step = n * 4
        return (s.title.isEmpty ? [] : [heading(s, w)]) + stride(from: 0, to: items.count, by: step).map { i in
            PageRow("\(s.id).\(i)", 500, gap: i + step < items.count ? 16 : 42) { self.tapes(Array(items[i..<min(i + step, items.count)]), W, n, from: from + i, own: own).padding(.horizontal, 28) }
        }
    }

    /// Any other section: tapes for albums and moods, labels for songs, a rack for playlists and people.
    private func rest(_ list: [PageSection], _ w: CGFloat, ideal: CGFloat = 330, from: Int = 2, own: Bool = false) -> [PageRow] {
        list.flatMap { s -> [PageRow] in
            switch s.kind {
            case .cards: return s.items.allSatisfy { $0.kind == .playlist } ? part(s, w) { s, W in self.rack(self.racked(s, W), W, from: 5) { $0.maker } } : tapePart(s, w, ideal, from: from, own: own)
            case .people: return part(s, w) { s, W in self.rack(self.racked(s, W), W, from: 2) }
            case .moods: return tapePart(s, w, 290)
            case .songs: return part(s, w) { self.songs($0, $1) }
            }
        }
    }
    /// Two rows of a rack, or everything once the section is opened.
    private func racked(_ s: PageSection, _ W: CGFloat) -> [MediaItem] { s.rows == nil ? s.items : Array(s.items.prefix(columns(W, 380, 1, 3) * 2)) }

    // MARK: The kit

    override func title(_ text: String) -> AnyView { Poster(text, 32).foregroundStyle(t.ink).frame(height: 36.4).any() }

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView { sides(s, W, names: W > 640 && !s.ranked && s.start == 0 && s.items.count > 8).any() }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, W > 1000 ? 340 : 300, 2, 5)
        return tapes(whole(s, n), W, n, from: 3).any()
    }

    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView {
        guard s.items.count > 11 else { return rack(s.items, W, from: 2).any() }
        let n = even(s.items.count, columns(W, 300, 2, 5))
        return tapes(whole(s, n), W, n, from: 2).any()
    }

    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 290, 2, 5)
        return tapes(whole(s, n), W, n).any()
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        intro(c, w, size: min(90, (w - 56) * 0.085)) {
            Button(action: c.actions.play) { self.tape(c, min((w - 56) * 0.44, h * 0.6), 4, button: true) }.buttonStyle(Lively()).accessibilityLabel(c.playLabel + " " + c.title)
        }.padding(.top, 16).any()
    }

    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { Cassette(title: "", url: url, colour: shade(k), k: k, w: s, t: t).any() }

    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        Cassette(title: item.title, url: item.thumbnail, left: item.kindName, right: item.maker, colour: shade(k), k: k, w: s, t: t).any()
    }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return HStack(spacing: 0) { inner.frame(width: W - 14) }.padding(.leading, 14).frame(width: W)
            .background(alignment: .leading) { ZStack(alignment: .leading) { self.paper.color; self.t.calm(cover).color.frame(width: 14) } }
            .clipShape(shape).shadow(color: .black.opacity(0.42), radius: 40, y: 30).paint(pen).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .background { CoverOfNow { Shell(w: W + 32, h: H + 32, r: 30, colour: self.t.calm($0)) { EmptyView() } } }.any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = min(w * 0.6, h * 0.98), H = W * 0.63
        return Shell(w: W, h: H, r: W * 0.05, colour: t.deep) {
            Label(w: W * 0.88, h: H * 0.42, r: W * 0.025, t: self.t) {
                HStack(spacing: W * 0.03) { AppMark(size: H * 0.27); Poster("Encore", H * 0.24) }.frame(width: W * 0.88, height: H * 0.42)
            }.at(W * 0.06, H * 0.08)
            Pane(w: W * 0.6, h: H * 0.28, plain: true, t: self.t).at(W * 0.2, H * 0.57)
        }.frame(width: w, height: h).any()
    }

    // MARK: Pages

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("tapes", 900) { TapeShelf(lead: c.lead, items: (c.first?.items ?? []) + (c.again?.items ?? []), w: w, t: self.t) }]
            + part(c.quick, w) { s, W in SongSheet(s: s, W: W, t: self.t) }
            + part(c.again, w) { s, W in self.rack(self.racked(s, W), W, from: 4) { $0.maker } }
            + tapePart(c.moods, w, 290) + rest(c.sections, w)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, p = min(W * 0.5, h * 0.62)
        let top = head("Explore", w) { if w > 720 { ExploreTabs(t: self.t) } }
        let lead = c.lead.map { l in PageRow("lead", p * 0.565) { self.intro(l, w, gap: 34, size: min(90, W * 0.075)) { self.tape(l, p, 1) } } }
        var new = c.new
        new?.items.removeAll { $0.title == c.lead?.title }
        return [top] + [lead].compactMap { $0 } + tapePart(new, w, 330, from: 2)
            + part(c.charts, w) { s, W in SongSheet(s: s, W: W, t: self.t) } + tapePart(c.moods, w, 290) + rest(c.sections, w)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, p = min(W * 0.46, 470), rw = W - p - 28, lists = c.playlists?.items ?? []
        let beside = max(4, Int(((p * 0.565 + 12) / 62).rounded()))
        let more = PageSection(id: "more", title: "More of your tapes", kind: .cards, items: Array(lists.dropFirst(beside)), more: c.playlists?.more)
        return [head("Library", w) {
            c.tabs
            if w > 1300 || w < 1090 && w > 860 { Pill(title: "New playlist", icon: "plus", fill: self.t.ink, text: self.t.page.color, small: true, action: c.newPlaylist) }
        }, PageRow("liked", p * 0.565) {
            HStack(alignment: .top, spacing: 28) {
                Button(action: c.liked.actions.play) { self.tape(c.liked, p, 4, button: true) }.buttonStyle(Lively()).accessibilityLabel("Play " + c.liked.title)
                VStack(spacing: 12) {
                    ForEach(Array(lists.prefix(beside).enumerated()), id: \.element.id) { k, x in
                        ItemButton(item: x) { _ in Spine(title: x.title, url: x.thumbnail, note: x.maker, colour: self.shade(k), w: rw, t: self.t) }
                    }
                }.padding(.bottom, 12).frame(width: rw)
            }.padding(.horizontal, 28)
        }] + tapePart(more, w, W > 1000 ? 340 : 300, from: 3)
            + part(c.artists, w) { s, W in self.rack(Array(s.items.prefix(columns(W, 380, 1, 3) * 5)), W, from: 2) }
            + part(c.uploads, w) { s, W in self.rack(s.items, W, from: 6, list: s.all ?? s.items) { $0.duration.map { formatTime($0) } ?? "" } }
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, p = min(W * 0.46, h * 0.7, 520), n = c.tracks.count, step = n > 40 ? 24 : max(n, 1)
        let songs = stride(from: 0, to: n, by: step).map { i in
            PageRow("tracks.\(i)", CGFloat(step) * 34, gap: i + step < n ? 9 : 42) {
                self.sides(PageSection(id: "tracks", title: "", kind: .songs, items: Array(c.tracks[i..<min(i + step, n)]), start: i, all: c.tracks), W, names: i == 0, tracks: true).padding(.horizontal, 28)
            }
        }
        return [head(c.top.small.hasPrefix("Album") ? "Album" : "Playlist", w), PageRow("top", p * 0.565, gap: 34) {
            self.intro(c.top, w, size: min(104, W * 0.085)) { Tint(c.top.url) { self.tape(c.top, p, 0, colour: self.t.calm($0)) } }
        }] + songs + tapePart(c.sections.first, w, 300, from: 3)
            + c.sections.dropFirst().flatMap { s in s.kind == .cards ? part(s, w) { s, W in self.rack(self.racked(s, W), W, from: 5) { $0.maker } } : rest([s], w) }
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, p = min(W * 0.4, h * 0.58, 430), records = c.albums?.items ?? []
        return [head("Artist", w, gap: 16), PageRow("top", p * 0.86, gap: 34) {
            self.intro(c.top, w, small: "Artist", sub: c.top.small == "Artist" ? "" : c.top.small, size: min(120, W * 0.085)) {
                if records.isEmpty { self.tape(c.top, p, 4) } else { self.pile(records, p) }
            }
        }] + part(c.songs, w) { s, W in self.sides(s, W, names: s.items.count > 1) } + tapePart(c.albums, w, 300, from: 2, own: true) + rest(c.sections, w)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56
        return [PageRow("field", 78, gap: c.top == nil ? 20 : 16) { c.field }]
            + (c.top.map { top in [PageRow("top", 240, gap: 34) { self.intro(top, w, size: min(90, W * 0.085)) { self.tape(top, min(W * 0.42, 430), 4) } }] } ?? [])
            + part(c.songs, w) { s, W in self.sides(s, W, names: false) } + rest(c.sections, w, ideal: 300)
    }

    /// The parts of Settings are tapes in a rack; the chosen one is written out on paper.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, nw: CGFloat = w > 1000 ? 250 : 200, chosen = c.parts.firstIndex(of: c.chosen) ?? 0
        let sheet = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(spacing: 4) {
            TapeHead(name: "Settings", w: w, t: t) { EmptyView() }
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 9) {
                    ForEach(Array(c.parts.enumerated()), id: \.element) { i, p in
                        Button { c.choose(p) } label: {
                            Spine(title: p.short, icon: p.rawValue, colour: self.shade(i), w: nw, t: self.t)
                                .background { if p == c.chosen { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(self.t.pill.color).padding(-3) } }
                        }.buttonStyle(Lively()).accessibilityAddTraits(p == c.chosen ? .isSelected : [])
                    }
                }.frame(width: nw)
                VStack(alignment: .leading, spacing: 4) {
                    Poster(c.chosen.rawValue, 38).frame(height: 47.5)
                    c.controls.frame(width: max(200, W - nw - 80), alignment: .leading)
                }
                .padding(.horizontal, 26).padding(.top, 36).padding(.bottom, 12).frame(width: W - nw - 28, alignment: .leading)
                .background(alignment: .top) { ZStack(alignment: .top) { self.paper.color; self.shade(chosen).color.frame(height: 18) } }
                .clipShape(sheet).background(sheet.fill(self.paper.color).shadow(color: .black.opacity(0.22), radius: 13, y: 10)).paint(self.pen)
            }.padding(.horizontal, 28)
        }.any()
    }

    // MARK: The full-screen player

    /// One big cassette made of coloured glass; the cover shines through it.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let cw = min(w - 72, 820), bh = BigBoard.height(cw), p = max(200, min(w - 120, (h - 138 - bh) / 0.6, 940)), hh = p * 0.6, y = 72 + max(0, (h - 132 - hh - bh) / 2.4)
        return Board(w: w, h: h) {
            SoftCover(url: c.url, spread: 0.03, dim: self.t.dark ? 0.26 : 0).frame(width: p * 1.12, height: hh).blur(radius: 70).opacity(self.t.dark ? 0.4 : 0.55).at((w - p) / 2 - p * 0.06, y + hh * 0.05)
            PlayerTop(w: w)
            GlassTape(c: c, p: p, colour: self.t.calm(c.tint, 0.06), t: self.t).at((w - p) / 2, y)
            BigBoard(W: cw, fill: self.t.pill.color, sign: .ink, t: self.t).at((w - cw) / 2, y + hh + 34)
        }.paint(t.ink).any()
    }

    /// The words are written on the label of one big cassette.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, W = min(w - 56, H * 2.1), p = clamp(16, H * 0.036, 30), lh = H * 0.7, wh = H - lh - p * 2.7, ww = clamp(230, W * 0.42, 560)
        let z = min(170, lh * 0.215, W * 0.105), small = clamp(18, lh * 0.07, 40), lw = W - p * 3.2
        func row(_ d: Int) -> some View { HandLyric(d: d, size: small, lines: 1, lineHeight: 1.25).padding(.bottom, -small * 0.16).opacity(d < 0 ? 0.6 : 0.86) }
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            Shell(w: W, h: H, r: clamp(24, H * 0.05, 40), colour: self.t.calm(c.tint), screws: p * 0.8) {
                Label(w: lw, h: lh, r: clamp(12, H * 0.024, 20), t: self.t) {
                    LyricsOr {
                        VStack(spacing: small * 0.34) {
                            row(-1)
                            HandLyric(d: 0, size: z, lines: 2, lineHeight: 1.08).padding(.vertical, small * 0.2)
                            row(1)
                            if lh > 400 { row(2) }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }.padding(.horizontal, p * 1.5).frame(width: lw, height: lh * 0.91)
                    Stripes(colours: [self.t.calm(c.tint), self.t.bright, self.t.pill]).at(0, lh * 0.91, w: lw, h: lh * 0.09)
                }.at(p * 1.6, p * 0.9)
                Pane(w: ww, h: wh, inset: ww * 0.05, plain: true, t: self.t).at((W - ww) / 2, lh + p * 1.8)
                Poster("Side A", clamp(20, wh * 0.34, 44)).foregroundStyle(self.t.white).at(p * 2.6, lh + p * 1.8, h: wh, .leading)
            }.at((w - W) / 2, 66)
        }.paint(t.ink).any()
    }

    /// The two sides of the mixtape: cases piled up on a shelf, the next one on top.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, side = w > 800, tw = side ? clamp(230, min(w * 0.3, (H - 150) / 1.13), 560) : 0, x = side ? tw + 72 : 28, W = w - x - 28
        let n = W > 600 ? 2 : 1, all = Array(c.next.dropFirst(side ? 1 : 0)), per = Int(ceil(Double(all.count) / Double(n)))
        let u = clamp(1, (H - 110) / (CGFloat(max(1, min(8, per))) * 54), 1.6), cw = columnWidth(W, n, 30), wood = t.calm(t.deep)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            RoundedRectangle(cornerRadius: 5).fill(LinearGradient(stops: [.init(color: wood.mixed(with: .white, 0.2).color, location: 0), .init(color: wood.color, location: 0.3), .init(color: wood.mixed(with: .black, 0.25).color, location: 1)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.22), radius: 10, y: 10).at(28, 58 + H, w: w - 56, h: 12)
            if side {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Playing now").letters(14, .bold).frame(height: 40)
                    Cassette(title: c.item.title, url: c.url, left: c.item.artistLine, right: c.item.duration.map { formatTime($0) } ?? "", colour: self.t.calm(c.tint), k: 1, w: tw, t: self.t)
                    Spacer(minLength: 0)
                    if let q = c.next.first {
                        HStack { NextIn().letters(14, .bold); Spacer(); PlayNow(item: q, t: self.t) }.padding(.bottom, 12)
                        QueueButton(item: q) {
                            Tint(q.thumbnail) { Cassette(title: q.title, url: q.thumbnail, left: q.artistLine, right: q.duration.map { formatTime($0) } ?? "", colour: self.t.calm($0), k: 3, w: tw, t: self.t) }
                        }
                    }
                }.at(34, 70, w: tw, h: H - 12)
            }
            QueueHead(W: W, t: self.t).at(x, 70)
            ScrollView(showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 30) {
                    ForEach(0..<n, id: \.self) { s in
                        VStack(alignment: .leading, spacing: 0) {
                            if s * per < all.count { Poster(s == 0 ? "Side A" : "Side B", 26).padding(.leading, 12).padding(.bottom, 9) }
                            LazyVStack(alignment: .leading, spacing: 4 * u) {
                                ForEach(Array(all.enumerated()).dropFirst(s * per).prefix(per), id: \.element.id) { i, g in
                                    let k = (i - s * per + s * 3) % 7, l = [2, 8, 3, 10, 0, 6, 4][k] * u, r = [8, 2, 6, 0, 9, 3, 5][k] * u
                                    QueueButton(item: g) { CaseSpine(item: g, w: cw - l - r, u: u, t: self.t) }.padding(.leading, l)
                                }
                            }
                        }.frame(width: cw, alignment: .topLeading)
                    }
                }.frame(minHeight: H - 66, alignment: .bottom)
            }.at(x, 124, w: W, h: H - 66)
        }.paint(t.ink).any()
    }

    // MARK: The small players: each is one cassette, with the buttons in its window

    /// The song's name on a line, its artist below.
    private func words(_ c: NowContent, _ z: CGFloat, line: CGFloat = 2, small: CGFloat = 14, gap: CGFloat = 7) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Hand(text: c.item.title, size: z, colour: pen, lineHeight: 1.14)
            if line > 0 { t.calm(c.tint).color.frame(height: line) }
            Text(c.item.artistLine).letters(small, .semibold).lineLimit(1).padding(.top, gap)
        }
    }

    override func tall(_ c: NowContent) -> AnyView {
        Shell(w: 300, h: 476, r: 30, colour: t.calm(c.tint), floats: false) {
            Label(w: 268, h: 291, r: 16, t: self.t) {
                Cover(c.url, 268, 198, focus: 0.06)
                self.words(c, 36).at(16, 205, w: 236)
            }.at(16, 43)
            Pane(w: 268, h: 84, t: self.t).at(16, 346)
            HStack(spacing: 10) {
                PlayerButton(job: .like, size: 28, glyph: 19).padding(-4.5); SongTime(); TimeLine(h: 5, faint: 0.24); SongTime(left: true); PlayerButton(job: .add, size: 28, glyph: 19).padding(-4.5)
            }.font(.system(size: 12, weight: .semibold)).at(20, 442, w: 260, h: 19)
        }.paint(t.white).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        Shell(w: 384, h: 142, r: 26, colour: t.calm(c.tint), floats: false) {
            Label(w: 360, h: 62, r: 14, t: self.t) {
                Cover(c.url, 44, radius: 9).at(10, 9)
                self.words(c, 29, line: 0, small: 13, gap: 0).at(68, 5, w: 276)
            }.at(12, 12)
            SongTime().font(.system(size: 13, weight: .semibold)).at(20, 96)
            Pane(w: 240, h: 50, reel: 44, disc: 38, inset: 14, t: self.t).at(72, 82)
            SongTime(left: true).font(.system(size: 13, weight: .semibold)).at(320, 96, w: 44, .trailing)
        }.paint(t.white).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        Shell(w: 312, h: 210, r: 22, colour: t.calm(c.tint), low: true) {
            Label(w: 284, h: 90, r: 13, t: self.t) {
                Cover(c.url, 66, radius: 11).at(12, 12)
                self.words(c, 33, gap: 6).at(92, 13, w: 178)
            }.at(14, 14)
            Pane(w: 284, h: 82, inset: 8, t: self.t).at(14, 114)
        }.paint(t.white).padding(.horizontal, 14).padding(.top, 14).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        Shell(w: 620, h: 346, r: 38, colour: t.calm(c.tint), screws: 19) {
            Label(w: 552, h: 190, r: 18, t: self.t) {
                Cover(c.url, 190)
                VStack(alignment: .leading, spacing: 18) { self.words(c, 58, line: 2.5, small: 17, gap: 10); TimeLine(h: 7, faint: 0.24) }.at(216, 0, w: 310, h: 190, .leading)
            }.at(34, 26)
            Pane(w: 380, h: 92, inset: 10, t: self.t).at(120, 232)
        }.paint(t.white).any()
    }
}

// MARK: - What cassettes are made of

/// The colours of tapes, paper and pen.
@MainActor
private enum TapeLook {
    private static let shells = ["#C9247F", "#1B63CB", "#FF7A3D", "#FFC629", "#C91C27", "#0B7A73", "#3A2C8F", "#A9B884", "#7A2016", "#2F6FB0", "#C9431A", "#4F5440"]
    /// How much of the tape is on the right reel.
    private static let wound: [CGFloat] = [0.45, 0.1, 0.8, 0, 0.62, 0.25, 0.93, 0.35, 0.5, 0.2, 0.7, 0.4]

    static func shade(_ k: Int, _ t: Tones) -> NSColor { let hex = shells[k % 12]; return t.calm(NSColor(hex: t.dark && hex == "#FFC629" ? "#C27A00" : hex)) }
    static func paper(_ t: Tones) -> NSColor { t.dark ? NSColor(hex: "#2A2427") : .white }
    static func pen(_ t: Tones) -> Color { t.dark ? t.ink : .ink }
    static func tape(_ t: Tones) -> Color { Color(hex: t.dark ? "#4A3329" : "#6B4A3C")! }

    /// The black window with its two reels, drawn 240 wide and 66 high.
    static func drawReels(_ g: GraphicsContext, _ k: Int, _ t: Tones) {
        let hub = Color(hex: t.dark ? "#9A9296" : "#FFFFFF")!, right = wound[k % 12]
        g.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: 240, height: 66), cornerRadius: 33), with: .color(.ink))
        for (x, r) in [(48.0, 16 + 12 * (1 - right)), (192.0, 16 + 12 * right)] {
            g.fill(disc(x, 33, r), with: .color(tape(t)))
            g.fill(disc(x, 33, 13), with: .color(hub))
            for a in [0.0, 60, 120] { g.fill(turned(CGRect(x: x - 1.8, y: 20, width: 3.6, height: 26), a, x, 33), with: .color(.ink)) }
            g.fill(disc(x, 33, 6.5), with: .color(hub))
        }
    }

    static func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
    /// A box turned by `a` degrees round the point x, y.
    static func turned(_ box: CGRect, _ a: CGFloat, _ x: CGFloat, _ y: CGFloat, corner: CGFloat = 0) -> Path {
        Path(roundedRect: box, cornerRadius: corner).applying(CGAffineTransform(translationX: x, y: y).rotated(by: a * .pi / 180).translatedBy(x: -x, y: -y))
    }
}

/// A cassette of any width: coloured shell, paper label with the cover in it, the title by hand, two reels.
private struct Cassette: View {
    let title: String
    var url: URL? = nil
    /// The words under the label.
    var left = "", right = ""
    let colour: NSColor
    /// Its place among others: decides how much tape is on each reel.
    var k = 0
    let w: CGFloat
    /// Shows a play button on the lower edge.
    var button = false
    var icon = "play"
    /// A mood: a label in its own colour, with an icon in place of the cover.
    var mood = false
    let t: Tones

    var body: some View {
        // Everything is measured on a cassette 384 wide.
        let u = w / 384, h = w * 0.565, lw = 350 * u, lh = h * 0.68, text = t.on(colour)
        let label = mood ? colour.mixed(with: t.carriesWhite(colour) ? .black : .white, 0.22) : TapeLook.paper(t), pen = mood ? text : TapeLook.pen(t)
        Board(w: w, h: h) {
            RoundedRectangle(cornerRadius: 20 * u).fill(colour.color).shadow(color: .black.opacity(0.25), radius: button ? 18 : 9, y: button ? 18 : 8)
            Board(w: lw, h: lh) {
                label.color
                if mood { MoodPicture(title: title, colour: label, clear: UnitPoint(x: -0.19, y: 0.5), full: UnitPoint(x: 0.75, y: 0.5)) } else { picture(u, label.color) }
                Canvas { g, _ in
                    let s = lw * 0.64 / 240
                    g.translateBy(x: lw * 0.18, y: lh - 10 * u - 66 * s); g.scaleBy(x: s, y: s)
                    TapeLook.drawReels(g, k, t)
                }
                Hand(text: title, size: 27 * u, colour: pen, lineHeight: 1.08).padding(.bottom, -1.1 * u).at(14 * u, 8 * u, w: lw - 82 * u, h: 46 * u - 2, .bottomLeading)
                Rectangle().fill(mood ? pen : colour.color).at(14 * u, 54 * u - 2, w: lw - 82 * u, h: 2)
                if mood { if let i = Moods.icon(title) { Icon(i, 42 * u).foregroundStyle(pen).at(lw - 55 * u, 10 * u) } } else { Cover(url, 46 * u, radius: 7).at(lw - 57 * u, 9 * u) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12 * u)).at(17 * u, 15 * u)
            // The shorter of the two is always whole; the longer one gets the room that is left.
            HStack(spacing: 10) { Text(left).lineLimit(1).layoutPriority(left.count <= right.count ? 2 : 0); Spacer(minLength: 0).layoutPriority(-1); Text(right).lineLimit(1).layoutPriority(1) }
                .letters(max(12, 13.5 * min(1, u * 1.1)), .semibold).foregroundStyle(text).at(18 * u, h * 0.76, w: w - 36 * u, h: h * 0.24, .leading)
            if button {
                Icon(icon, 20 * u).offset(x: icon == "play" ? 1.3 * u : 0).foregroundStyle(t.dark ? Color.ink : .white).frame(width: 44 * u, height: 44 * u)
                    .background(t.dark ? t.whiteFill : .ink, in: Circle()).shadow(color: .black.opacity(0.28), radius: 9, y: 6).at(w / 2 - 24 * u, h - 48 * u)
            }
        }
    }

    /// The cover, blurred, running out into the paper towards the top.
    private func picture(_ u: CGFloat, _ paper: Color) -> some View {
        SoftCover(url: url, spread: 0.018, dim: t.dark ? 0.38 : 0)
            .overlay(LinearGradient(stops: [.init(color: paper, location: 0.26), .init(color: paper.opacity(t.dark ? 0.2 : 0.22), location: 0.62)], startPoint: .top, endPoint: .bottom))
            .at(-21 * u, -14.75 * u, w: 392 * u, h: 191.8 * u)
    }
}

/// A cassette that opens or plays its item.
private struct ItemTape: View {
    let item: MediaItem
    let k: Int
    let w: CGFloat
    var own = false
    let t: Tones
    var body: some View {
        ItemButton(item: item) { _ in
            if item.kind == .mood { Cassette(title: item.title, left: "Endless mix", colour: Moods.colour(item.title, tile: item.tileColor, t), k: k, w: w, mood: true, t: t) }
            else if own { Tint(item.thumbnail) { face(t.calm($0)) } } else { face(TapeLook.shade(k, t)) }
        }
    }
    private func face(_ c: NSColor) -> some View {
        Cassette(title: item.title, url: item.thumbnail, left: item.kindName, right: item.kind == .artist && item.maker == item.title ? "" : item.maker, colour: c, k: k, w: w, t: t)
    }
}

/// The spine of a tape in the rack.
private struct Spine: View {
    let title: String
    var url: URL? = nil
    /// An icon in place of the cover.
    var icon: String? = nil
    var note = ""
    let colour: NSColor
    let w: CGFloat
    let t: Tones
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        HStack(spacing: 0) {
            colour.color.frame(width: 22)
            if let icon { Icon(icon, 24).padding(.leading, 14) } else { Cover(url, 38, radius: 9).padding(.leading, 8) }
            Hand(text: title, size: 21, colour: TapeLook.pen(t)).padding(.leading, icon == nil ? 14 : 10).padding(.trailing, icon == nil ? 14 : 8).frame(maxWidth: .infinity, alignment: .leading)
            if !note.isEmpty { ShortText(text: note, size: 13, weight: .semibold, most: w * 0.36).opacity(0.8).padding(.trailing, 14) }
            colour.color.frame(width: 8)
        }
        .frame(width: w, height: 50).background(TapeLook.paper(t).color).clipShape(shape).paint(TapeLook.pen(t))
        .background(shape.fill(colour.color).shadow(color: .black.opacity(0.2), radius: 4.5, y: 3))
    }
}

/// A case in the pile of Up next: its spine, with the song's name written on it. `u`: how much larger it is drawn.
private struct CaseSpine: View {
    let item: MediaItem
    let w: CGFloat, u: CGFloat
    let t: Tones
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9 * u)
        Tint(item.thumbnail) { cover in
            let c = t.calm(cover).color
            HStack(spacing: 0) {
                c.frame(width: 20 * u)
                Cover(item.thumbnail, 38 * u, radius: 8 * u).padding(.leading, 8 * u).padding(.trailing, 12 * u)
                VStack(alignment: .leading, spacing: 0) {
                    Hand(text: item.title, size: 19 * u, colour: TapeLook.pen(t), lineHeight: 1.2).padding(.bottom, -4 * u)
                    Text(item.artistLine).letters(12 * u, .semibold).lineLimit(1).opacity(0.82)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Text(item.duration.map { formatTime($0) } ?? "").font(.system(size: 13 * u, weight: .semibold).monospacedDigit()).fixedSize().padding(.leading, 10 * u).padding(.trailing, 13 * u)
                c.frame(width: 8 * u)
            }
            .frame(width: w, height: 50 * u).background(TapeLook.paper(t).color).clipShape(shape).paint(TapeLook.pen(t))
            .background(shape.fill(c).shadow(color: .black.opacity(0.22), radius: 4, y: 3))
        }
    }
}

/// A song as a label stuck on a tape: paper with the cover showing through, the title written by hand.
private struct SongLabel: View {
    let item: MediaItem
    let k: Int, n: Int
    let list: [MediaItem]
    let playlist: PlaylistContext?
    let number: Bool, cover: Bool
    let w: CGFloat
    let t: Tones
    var body: some View {
        ItemButton(item: item, list: list, playlist: playlist) { on in
            Tint(item.thumbnail) { colour in
                let own = t.calm(colour), text = on ? t.on(own) : TapeLook.pen(t), shape = RoundedRectangle(cornerRadius: 12)
                HStack(spacing: 13) {
                    if number { Text("\(k + 1)").font(Font(AppTheme.mixtape.posterNS(22))).tracking(0).fixedSize().frame(width: 28, alignment: .leading) }
                    if cover { Cover(item.thumbnail, 42, radius: 8) }
                    Hand(text: item.title, size: 23, colour: text).frame(maxWidth: .infinity, alignment: .leading)
                    if cover, w > 300 { ShortText(text: item.artistLine, size: 13, weight: .semibold, most: w * 0.32) }
                    if on { Bars() }
                    Length(item: item)
                }
                .padding(.leading, 26).padding(.trailing, 18).frame(width: w, height: 58).paint(text)
                .background(alignment: .leading) {
                    ZStack(alignment: .leading) {
                        (on ? own : TapeLook.paper(t)).color
                        if !on { Frost(url: item.thumbnail, k: k, n: n, light: !t.dark) }
                        own.color.frame(width: 12)
                    }
                }
                .clipShape(shape).background(shape.fill(own.color).shadow(color: .black.opacity(0.18), radius: 6, y: 5))
            }
        }
    }
}

/// The paper card that comes with a tape: songs written on lines, in two halves.
private struct SongSheet: View {
    let s: PageSection
    let W: CGFloat
    let t: Tones
    var body: some View {
        let items = Array(s.items.prefix(10)), n = W > 640 ? 2 : 1, half = Int(ceil(Double(items.count) / Double(n))), cw = columnWidth(W - 56, n, 44)
        HStack(alignment: .top, spacing: 44) {
            ForEach(0..<n, id: \.self) { side in
                VStack(alignment: .leading, spacing: 0) {
                    SideName(text: side == 0 ? "Side A" : "Side B", size: 26, t: t).frame(height: 32.5).padding(.bottom, 4)
                    ForEach(Array(items.enumerated()).dropFirst(side * half).prefix(half), id: \.element.id) { i, g in line(g, i, cw) }
                }.frame(width: cw, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 28).padding(.top, 22).padding(.bottom, 30).frame(width: W, alignment: .leading).paint(TapeLook.pen(t))
        .background(RoundedRectangle(cornerRadius: 14).fill(TapeLook.paper(t).color).shadow(color: .black.opacity(0.22), radius: 13, y: 10))
    }

    private func line(_ g: MediaItem, _ i: Int, _ w: CGFloat) -> some View {
        ItemButton(item: g, list: s.all ?? s.items) { on in
            HStack(spacing: 12) {
                if s.ranked { Text("\(i + 1)").font(Font(AppTheme.mixtape.posterNS(21))).tracking(0).fixedSize().frame(width: 22, alignment: .leading) }
                Cover(g.thumbnail, 38, radius: 9)
                Hand(text: g.title, size: 21, colour: TapeLook.pen(t)).frame(maxWidth: .infinity, alignment: .leading)
                if on { Bars() }
                ShortText(text: g.artistLine, size: 13, weight: .medium, most: w * 0.38).opacity(0.8)
                Text(g.duration.map { formatTime($0) } ?? "").letters(13).monospacedDigit().fixedSize().opacity(0.8)
            }
            .frame(width: w, height: 54)
            .overlay(alignment: .bottom) { Color(hex: t.dark ? "#E6E1E3" : "#1B63CB")!.opacity(t.dark ? 0.2 : 0.3).frame(height: 1.5) }
        }
    }
}

/// "Side A" in red pencil.
private struct SideName: View {
    let text: String
    let size: CGFloat
    let t: Tones
    var body: some View { Poster(text, size).foregroundStyle(Color(hex: t.dark ? "#E89B9B" : "#B3202A")!).frame(height: size * 1.25) }
}

/// Words that take only the room they need, and never more than `most`.
private struct ShortText: View {
    let text: String
    let size: CGFloat
    let weight: NSFont.Weight
    let most: CGFloat
    var body: some View {
        let need = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .kern: -0.01 * size]).width
        Text(text).letters(size, weight).lineLimit(1).frame(width: min(ceil(need) + 1, most), alignment: .trailing)
    }
}

/// The name of a page with its buttons at the right.
private struct TapeHead<Right: View>: View {
    let name: String
    let w: CGFloat
    let t: Tones
    @ViewBuilder let right: () -> Right
    var body: some View {
        HStack(spacing: 14) { Text(name).letters(22, .bold).lineLimit(1).fixedSize(); Spacer(minLength: 0); right() }.paint(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }
}

/// The first screen of Home: your tapes side by side, in the order you choose.
private struct TapeShelf: View {
    let lead: TopContent?
    let items: [MediaItem]
    let w: CGFloat
    let t: Tones
    enum Order: String, CaseIterable { case recent = "Recent", played = "Most played", name = "A to Z" }
    @State private var order = Order.recent

    /// Nil stands for the tape you played last.
    private struct Entry: Identifiable { let id: String; let item: MediaItem? }

    private var entries: [Entry] {
        var seen: Set<String> = [lead?.title ?? ""], out: [Entry] = lead == nil ? [] : [Entry(id: "lead", item: nil)]
        for i in items where !seen.contains(i.browseId ?? i.videoId ?? i.id) && i.title != lead?.title { seen.insert(i.browseId ?? i.videoId ?? i.id); out.append(Entry(id: i.id, item: i)) }
        switch order {
        case .recent: return out
        case .played: let n = Dictionary(uniqueKeysWithValues: out.map { ($0.id, plays($0)) }); return out.sorted { n[$0.id]! > n[$1.id]! }
        case .name: return out.sorted { name($0).localizedStandardCompare(name($1)) == .orderedAscending }
        }
    }
    private func name(_ e: Entry) -> String { e.item?.title ?? lead?.title ?? "" }
    /// How often you played songs of this album or artist, or the song itself.
    private func plays(_ e: Entry) -> Int {
        let n = name(e)
        return PlayStats.shared.entries.values.filter { $0.track.title == n || $0.track.album?.name == n || $0.track.artists.contains { $0.name == n } }.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        let W = w - 56, n = columns(W, 400, 2, 5), all = entries, shown = Array(all.prefix(max(n, min(12, all.count) / n * n)))
        VStack(spacing: 2) {
            TapeHead(name: "Your mixtapes", w: w, t: t) {
                if w > 820 { Choices(options: Order.allCases.map { ($0, $0.rawValue) }, chosen: order, t: t) { order = $0 } }
                Pill(title: "New", icon: "plus", fill: t.ink, text: t.page.color, small: true) { AppModel.shared.newPlaylistFor = [] }
            }
            Columns(items: shown, n: n, gap: 18, rowGap: 16, W: W) { e, k, p in
                if let item = e.item { ItemTape(item: item, k: k, w: p, t: t) } else if let lead {
                    WhilePlaying(c: lead) { lead in
                        Button(action: lead.actions.play) { Cassette(title: lead.title, url: lead.url, left: lead.sub, colour: TapeLook.shade(k, t), k: k, w: p, button: true, icon: lead.playIcon, t: t) }
                            .buttonStyle(Lively()).accessibilityLabel("\(lead.playLabel) \(lead.title)")
                    }
                }
            }
        }
    }
}

// MARK: - Large cassettes

/// A cover blurred far beyond recognition. The picture is made once and kept, so it costs no more than a plain one.
private struct SoftCover: View {
    let url: URL?
    /// How far the colours run, as a part of the cover's width.
    var spread: Double
    var dim: Double = 0
    @State private var picture: CGImage?
    var body: some View {
        Color.clear.overlay { if let picture { Image(decorative: picture, scale: 1).resizable().scaledToFill().overlay(Color.black.opacity(dim)) } }.clipped().allowsHitTesting(false)
            .task(id: url) { if let url { picture = await ImageLoader.shared.softened(url, spread) } }
    }
}

private extension ImageLoader {
    func softened(_ url: URL, _ spread: Double) async -> CGImage? {
        let key = "softened|\(spread)|\(url.absoluteString)" as NSString
        if let hit = Self.sharedCache.object(forKey: key)?.image { return hit }
        guard let img = await cgImage(for: Thumbs.sized(url, px: 128), maxPixel: 128) else { return nil }
        let out = await Task.detached(priority: .utility) { () -> CGImage? in
            let input = CIImage(cgImage: img)
            let soft = input.clampedToExtent().applyingGaussianBlur(sigma: spread * 128).cropped(to: input.extent).applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: spread > 0.02 ? 1.5 : 1.15])
            return Self.ciContext.createCGImage(soft, from: input.extent).map(Self.screenReady)
        }.value
        if let out { Self.sharedCache.setObject(CGImageBox(out), forKey: key, cost: out.bytesPerRow * out.height) }
        return out
    }
}

/// Gives its content the full colour of a cover. (`WithCover` gives one already dimmed for dark rooms; `calm` dims it here.)
struct Tint<Content: View>: View {
    let url: URL?
    @ViewBuilder let content: (NSColor) -> Content
    init(_ url: URL?, @ViewBuilder content: @escaping (NSColor) -> Content) { self.url = url; self.content = content }
    var body: some View { WithCoverColour(url: url) { content(CoverColours.resolved($0, dark: false)) } }
}

extension NowContent {
    /// The full colour of the cover that plays.
    @MainActor var tint: NSColor { CoverColours.known(PlayerController.shared.current?.thumbnail).map { CoverColours.resolved($0, dark: false) } ?? cover }
}

/// Gives its content the colour of the cover that plays.
private struct CoverOfNow<Content: View>: View {
    @ViewBuilder let content: (NSColor) -> Content
    @ObservedObject private var now = PlayerController.shared.now
    var body: some View { Tint(PlayerController.shared.current?.thumbnail) { content($0) } }
}

/// A line written by hand, that gets smaller or rolls when it is too long.
private struct Hand: View {
    let text: String
    let size: CGFloat
    var lines = 1
    let colour: Color
    var centred = false
    var lineHeight: CGFloat? = nil
    var lyric = false
    var sung: Int? = nil
    /// The tiny tracking keeps Marker Felt's own spacing between pairs of letters: exactly 0 would switch it off.
    var body: some View { FitText(text: text, size: size, lines: lines, colour: colour, centred: centred, lineHeight: lineHeight, tracking: 0.0001, lyric: lyric, sung: sung, unsung: sung == nil ? nil : colour.opacity(0.42)) }
}

/// A line of the lyrics, written by hand. `d`: how far it is from the one being sung. A click goes there.
private struct HandLyric: View {
    let d: Int
    let size: CGFloat
    let lines: Int
    let lineHeight: CGFloat
    @Environment(\.paint) private var paint
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        if let line = feed.line(d) {
            Hand(text: line.text, size: size, lines: lines, colour: paint, centred: true, lineHeight: lineHeight, lyric: true, sung: d == 0 ? feed.sung : nil)
                .id(line.id).transition(.opacity).contentShape(Rectangle()).onTapGesture { feed.jump(d) }.accessibilityAddTraits(.isButton)
        }
    }
}

/// The body of a large cassette in a colour, lit from above. `screws`: how far they sit from its corners (0: none).
private struct Shell<Content: View>: View {
    let w: CGFloat, h: CGFloat, r: CGFloat
    let colour: NSColor
    var screws: CGFloat = 0
    /// Throws only a short shadow.
    var low = false
    /// The mini player has a shadow of its own, so there it throws none.
    var floats = true
    @ViewBuilder let content: () -> Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r), angle = 165 * CGFloat.pi / 180, dx = sin(angle), dy = -cos(angle), long = (abs(w * dx) + abs(h * dy)) / 2
        Board(w: w, h: h) {
            shape.fill(LinearGradient(stops: [.init(color: colour.mixed(with: .white, 0.14).color, location: 0), .init(color: colour.color, location: 0.42), .init(color: colour.mixed(with: .black, 0.2).color, location: 1)],
                                      startPoint: UnitPoint(x: 0.5 - dx * long / w, y: 0.5 - dy * long / h), endPoint: UnitPoint(x: 0.5 + dx * long / w, y: 0.5 + dy * long / h)))
                .shadow(color: .black.opacity(!floats ? 0 : low ? 0.26 : 0.36), radius: low ? 9 : 28, y: low ? 8 : 24)
            Canvas { g, _ in
                let body = shape.path(in: CGRect(x: 0, y: 0, width: w, height: h))
                edge(g, body, by: 1.5, .white.opacity(0.32)); edge(g, body, by: -2, .black.opacity(0.2))
                if screws > 0 { for (x, y) in [(screws, screws), (w - screws, screws), (screws, h - screws), (w - screws, h - screws)] { screw(g, x, y, screws * 0.72) } }
            }
            content()
        }
    }
    /// A thin line along the inside of the top (or the bottom, when `by` is negative).
    private func edge(_ g: GraphicsContext, _ p: Path, by: CGFloat, _ c: Color) { g.fill(p.subtracting(p.applying(CGAffineTransform(translationX: 0, y: by))), with: .color(c)) }
    private func screw(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        g.fill(TapeLook.disc(x, y, s / 2), with: .color(.black.opacity(0.32)))
        let thick = max(1.5, s * 0.14)
        g.fill(TapeLook.turned(CGRect(x: x - s * 0.3, y: y - thick / 2, width: s * 0.6, height: thick), (x + y).truncatingRemainder(dividingBy: 90), x, y), with: .color(.white.opacity(0.5)))
    }
}

/// The paper label of a large cassette.
private struct Label<Content: View>: View {
    let w: CGFloat, h: CGFloat, r: CGFloat
    let t: Tones
    @ViewBuilder let content: () -> Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r)
        Board(w: w, h: h, content: content).background(TapeLook.paper(t).color).clipShape(shape).overlay(shape.strokeBorder(.black.opacity(0.1), lineWidth: 1)).paint(TapeLook.pen(t))
            .background(shape.fill(TapeLook.paper(t).color).shadow(color: .black.opacity(0.2), radius: 3, y: 2))
    }
}

/// Three printed stripes along the foot of the label.
private struct Stripes: View {
    let colours: [NSColor]
    var body: some View {
        GeometryReader { g in
            ForEach(0..<3, id: \.self) { k in colours[k].color.frame(height: g.size.height * [0.34, 0.24, 0.22][k]).offset(y: g.size.height * [0, 0.44, 0.78][k]) }
        }
    }
}

/// The black window. The left reel goes back a song, the right one to the next. `plain`: only the reels.
private struct Pane: View {
    let w: CGFloat, h: CGFloat
    /// Sizes of the reels and of the pause button; left out, they follow the height.
    var reel: CGFloat? = nil, disc: CGFloat? = nil
    var inset: CGFloat = 0
    var plain = false
    let t: Tones
    var body: some View {
        let s = reel ?? h * 0.86, shape = RoundedRectangle(cornerRadius: h * 0.32)
        HStack(spacing: 0) {
            Hub(size: s, full: 0.75, job: plain ? nil : .previous, t: t)
            Spacer(minLength: 0)
            if !plain { PlayDisc(size: disc ?? h * 0.62, fill: t.pill.color, sign: .ink); Spacer(minLength: 0) }
            Hub(size: s, full: 0.2, job: plain ? nil : .next, t: t)
        }
        .padding(.horizontal, (h - s) / 2 + inset).frame(width: w, height: h)
        .background {
            shape.fill(.white.opacity(0.22)).offset(y: 1.5)
            shape.fill(LinearGradient(colors: [Color(hex: "#0E0A10")!, Color(hex: "#1D171F")!], startPoint: .top, endPoint: .bottom))
        }
    }
}

/// A reel in the window. `full`: how much tape is on it. `job`: the button in its middle.
private struct Hub: View {
    let size: CGFloat
    let full: CGFloat
    let job: PlayerButton.Job?
    let t: Tones
    var body: some View {
        ZStack {
            Canvas { g, _ in
                g.scaleBy(x: size / 100, y: size / 100)
                let hub = Color(hex: t.dark ? "#CFC7CB" : "#FFFFFF")!
                g.fill(TapeLook.disc(50, 50, 36 + 13 * full), with: .color(TapeLook.tape(t)))
                g.stroke(TapeLook.disc(50, 50, 36 + 6 * full), with: .color(.white.opacity(0.09)), lineWidth: 1.5)
                g.fill(TapeLook.disc(50, 50, 27), with: .color(hub))
                for k in 0..<6 { g.fill(TapeLook.turned(CGRect(x: 45, y: 17, width: 10, height: 12), CGFloat(k) * 60, 50, 50, corner: 2.5), with: .color(hub)) }
                if job == nil { g.fill(TapeLook.disc(50, 50, 11), with: .color(.ink)) }
            }
            if let job { PlayerButton(job: job, size: size, glyph: size * 0.33).foregroundStyle(Color.ink) }
        }.frame(width: size, height: size)
    }
}

/// Play now, in the heading of the next tape.
private struct PlayNow: View {
    let item: MediaItem
    let t: Tones
    var body: some View {
        let player = PlayerController.shared
        Pill(title: "Play now", icon: "play", fill: t.ink, text: t.page.color, small: true) { if let track = player.upNext.first(where: { $0.id.uuidString == item.id }) { player.jump(to: track) } }
    }
}

/// The big cassette of the full-screen player, made of coloured glass. Measured on one 860 wide and 516 high.
private struct GlassTape: View {
    let c: NowContent
    let p: CGFloat
    let colour: NSColor
    let t: Tones
    var body: some View {
        let u = p / 860, h = p * 0.6, shape = RoundedRectangle(cornerRadius: 34 * u), text = clamp(13, 20 * u, 20)
        Board(w: p, h: h) {
            SoftCover(url: c.url, spread: 0.026, dim: t.dark ? 0.55 : 0.08).at(-40, -40, w: p + 80, h: h + 80)
            (t.dark ? Color(hex: "#140E12")!.opacity(0.5) : .white.opacity(0.2))
            LinearGradient(stops: [.init(color: .white.opacity(t.dark ? 0.08 : 0.34), location: 0), .init(color: .white.opacity(0), location: 0.32), .init(color: .white.opacity(0), location: 0.6), .init(color: .white.opacity(t.dark ? 0.05 : 0.2), location: 1)],
                           startPoint: UnitPoint(x: 0, y: 0.1), endPoint: UnitPoint(x: 1, y: 0.9))
            Canvas { g, _ in g.scaleBy(x: u, y: u); hardware(g) }
            Label(w: 756 * u, h: 346 * u, r: 20 * u, t: t) {
                Cover(c.url, 112 * u, radius: 12 * u).at(20 * u, 20 * u)
                VStack(alignment: .leading, spacing: 0) {
                    Hand(text: c.item.title, size: 68 * u, colour: TapeLook.pen(t), lineHeight: 1.12).padding(.bottom, -6.8 * u)
                    colour.color.frame(height: max(1.5, 2.5 * u))
                    HStack(spacing: 16) { Text(c.item.artistLine).lineLimit(1); Spacer(minLength: 0); Text(c.item.album?.name ?? "").lineLimit(1) }.letters(text, .bold).padding(.top, 9 * u)
                }.at(154 * u, 18 * u, w: 580 * u)
                Canvas { g, _ in g.scaleBy(x: u, y: u); window(g) }.at(0, 152 * u, w: 756 * u, h: 166 * u)
                Poster("A", 68 * u).foregroundStyle(t.white).frame(height: 81.6 * u).at(26 * u, 190 * u)
                Text(c.item.duration.map { formatTime($0) } ?? "").letters(clamp(13, 22 * u, 22), .bold).foregroundStyle(t.white).at(640 * u, 208 * u, w: 92 * u, .topTrailing)
            }.at(52 * u, 34 * u)
        }
        .clipShape(shape).overlay(shape.strokeBorder(.white.opacity(t.dark ? 0.16 : 0.5), lineWidth: 2 * u))
        .background(shape.fill(colour.color).shadow(color: .black.opacity(0.36), radius: 35, y: 34))
    }

    /// The four screws, and the raised part at the foot with its holes.
    private func hardware(_ g: GraphicsContext) {
        for (x, y) in [(28.5, 26.5), (831.5, 26.5), (28.5, 489.5), (831.5, 489.5)] {
            g.fill(TapeLook.disc(x, y + 1, 9.5), with: .color(.black.opacity(0.3)))
            g.fill(TapeLook.disc(x, y, 8.5), with: .radialGradient(Gradient(colors: [t.dark ? Color(hex: "#F0ECEE")! : .white, Color(hex: "#A79FAC")!]), center: CGPoint(x: x - 2.5, y: y - 3.4), startRadius: 0, endRadius: 11.4))
            g.fill(TapeLook.turned(CGRect(x: x - 5.1, y: y - 0.85, width: 10.2, height: 1.7), 35, x, y), with: .color(.black.opacity(0.55)))
        }
        var foot = Path()
        foot.addLines([CGPoint(x: 224, y: 404), CGPoint(x: 636, y: 404), CGPoint(x: 670, y: 516), CGPoint(x: 190, y: 516)]); foot.closeSubpath()
        g.fill(foot, with: .color(t.dark ? .black.opacity(0.34) : .white.opacity(0.34)))
        for (x, y, r) in [(286.0, 476.0, 18.0), (360, 466, 14), (500, 466, 14), (574, 476, 18)] { g.fill(TapeLook.disc(x, y, r), with: .color(Color(hex: "#140A10")!.opacity(0.6))) }
    }

    /// The coloured band with its two stripes, and the window with the reels.
    private func window(_ g: GraphicsContext) {
        g.fill(Path(CGRect(x: 0, y: 0, width: 756, height: 166)), with: .color(colour.color))
        for y in [12.0, 149] { g.fill(Path(CGRect(x: 0, y: y, width: 756, height: 5)), with: .color(t.pill.color)) }
        var g = g
        g.translateBy(x: 158, y: 23)
        let glass = Path(roundedRect: CGRect(x: 0, y: 0, width: 440, height: 120), cornerRadius: 60)
        g.fill(glass, with: .color(Color(hex: "#120C0F")!))
        var inside = g
        inside.clip(to: glass)
        reel(inside, 92, 72); reel(inside, 348, 52)
        var shine = Path()
        shine.addLines([CGPoint(x: 150, y: 0), CGPoint(x: 225, y: 0), CGPoint(x: 170, y: 120), CGPoint(x: 95, y: 120)]); shine.closeSubpath()
        inside.fill(shine, with: .color(.white.opacity(0.06)))
        g.stroke(Path(roundedRect: CGRect(x: 1.5, y: 1.5, width: 437, height: 117), cornerRadius: 58.5), with: .color(.white.opacity(0.28)), lineWidth: 3)
    }

    /// A wound reel with its toothed hub.
    private func reel(_ g: GraphicsContext, _ x: CGFloat, _ r: CGFloat) {
        let hub = Color(hex: t.dark ? "#CFC9CC" : "#FFFFFF")!
        g.fill(TapeLook.disc(x, 60, r), with: .color(Color(hex: "#2B1F22")!))
        g.stroke(TapeLook.disc(x, 60, r - 3), with: .color(Color(hex: "#4A373B")!), lineWidth: 1.5)
        for f in [0.8, 0.62] { g.stroke(TapeLook.disc(x, 60, r * f), with: .color(Color(hex: "#3C2C30")!), lineWidth: 1) }
        g.fill(TapeLook.disc(x, 60, 31), with: .color(hub))
        g.fill(TapeLook.disc(x, 60, 20), with: .color(Color(hex: "#1B1417")!))
        for a in 0..<6 { g.fill(TapeLook.turned(CGRect(x: x - 3.5, y: 38, width: 7, height: 11), CGFloat(a) * 60, x, 60, corner: 2), with: .color(hub)) }
    }
}
