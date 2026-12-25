// Sticker: your music as stickers on a laptop lid.
// The mock-up it follows is branding/themes/Sticker/theme.js.

import SwiftUI

final class StickerDesign: ThemeDesign {
    override var round: CGFloat { 26 }

    // MARK: Pieces

    private var edge: Color { StickerLook.edge(t) }
    private func lean(_ k: Int) -> CGFloat { StickerLook.lean(k) }

    /// The row at the top of a page: its name, and buttons at the right.
    private func head(_ name: String, _ w: CGFloat, gap: CGFloat = 4, @ViewBuilder right: @escaping () -> some View = { EmptyView() }) -> PageRow {
        PageRow("head", 74, gap: gap) { StickerHead(name: name, w: w, t: self.t, right: right) }
    }

    /// A heading on a small sticker of its own.
    private func label(_ text: String, most: CGFloat = 700) -> some View {
        Wordy(text: text, size: 30, colour: t.deep, angle: -1.5, most: most, t: t)
    }

    /// The buttons of a page.
    private func buttons(_ c: TopContent) -> ActionRow { ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink) }

    /// A section under its sticker heading. `gap`: the room below it.
    private func part(_ s: PageSection?, _ w: CGFloat, gap: CGFloat = 54, _ body: @escaping (PageSection, CGFloat) -> some View) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let title = PageRow(s.id + ".title", 46, gap: 27.5) { SectionHead(section: s, t: self.t) { self.label(s.title, most: w - 160) }.padding(.leading, 6).frame(width: w - 56).padding(.horizontal, 28) }
        return (s.title.isEmpty ? [] : [title]) + [PageRow(s.id, 300, gap: gap) { body(s, w - 56).padding(.horizontal, 28) }]
    }

    /// Stickers with their names, in even rows. `rows`: how many at most.
    private func sheet(_ items: [MediaItem], _ W: CGFloat, _ ideal: CGFloat = 200, rows: Int = 2, numbers: Bool = false, list: [MediaItem] = [], start: Int = 0) -> some View {
        let most = columns(W, ideal, 4, 8), n = rows > 1 ? ([most, most - 1, most - 2].first { $0 > 2 && items.count % $0 == 0 } ?? most) : most
        return Columns(items: Array(items.prefix(n * rows)), n: n, gap: 14, rowGap: 26, W: W) { x, k, c in
            ItemButton(item: x, list: list) { _ in Named(title: x.title, sub: x.maker.isEmpty ? x.kindName : x.maker, url: x.thumbnail, k: k, number: numbers ? start + k + 1 : nil, w: c, t: self.t) }
        }
    }

    /// Songs as long labels you could peel off.
    private func labels(_ s: PageSection, _ W: CGFloat) -> some View {
        let n = W > 1000 ? 3 : 2, items = s.rows == nil ? s.items : Array(s.items.prefix(n == 3 ? 9 : 8))
        return Columns(items: items, n: n, gap: 16, rowGap: 18, W: W - 10) { g, k, w in
            let colour = k % 2 == 0 ? self.t.deep : self.t.bright, text = self.t.on(colour)
            ItemButton(item: g, list: s.all ?? s.items, playlist: s.playlist) { on in
                HStack(spacing: 12) {
                    Cover(g.thumbnail, 50, radius: 25)
                    VStack(alignment: .leading, spacing: 0) {
                        FitText(text: g.title, size: 14, letters: .plain(.bold), colour: text)
                        Text(g.artistLine).letters(13).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if on { Bars() }
                    Length(item: g)
                }
                .padding(.leading, 8).padding(.trailing, 20).frame(width: w, height: 66).background(colour.color, in: Capsule()).paint(text)
                .background { Ring(radius: 33, width: 5, t: self.t) }.rotationEffect(.degrees(self.lean(k) * 0.14))
            }
        }.padding(5)
    }

    /// The moods as words of different sizes, one after the other.
    private func words(_ items: [MediaItem], _ W: CGFloat, _ z: CGFloat) -> some View {
        Wrap(gap: z * 0.7, rowGap: z * 0.62) {
            ForEach(Array(items.enumerated()), id: \.element.id) { k, m in
                ItemButton(item: m) { _ in Wordy(text: m.title, size: z * [1.15, 0.9, 1, 0.85][k % 4], colour: Moods.colour(m.title, tile: m.tileColor, self.t), angle: self.lean(k * 3), mood: true, icon: true, most: W * 0.7, t: self.t) }
            }
        }.padding(8).frame(width: W, alignment: .leading)
    }

    /// Artists on round stickers. `rows`: how many rows of them at most.
    private func faces(_ s: PageSection, _ W: CGFloat, rows: Int) -> some View {
        let n = max(2, Int((W + 22) / 152)), items = s.rows == nil ? s.items : Array(s.items.prefix(n * rows))
        return Columns(items: items, n: n, gap: 22, W: CGFloat(n) * 152 - 22) { a, k, w in self.face(a, k, 124, w) }
    }
    private func face(_ a: MediaItem, _ k: Int, _ s: CGFloat, _ w: CGFloat) -> some View {
        ItemButton(item: a) { _ in
            VStack(spacing: 14) { Stick(url: a.thumbnail, s: s, k: k, round: true, t: self.t); Text(a.title).letters(14, .semibold).lineLimit(1) }.frame(width: w).paint(self.t.ink)
        }
    }

    /// A big sticker with its name, text and buttons beside it.
    private func lead(_ c: TopContent, _ w: CGFloat, size: CGFloat = 0.11, @ViewBuilder picture: () -> some View) -> some View {
        HStack(spacing: 44) {
            picture()
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.title, size: min(150, (w - 56) * size), lines: 2, colour: t.ink)
                Text(c.sub).letters(14, .semibold).lineLimit(1).padding(.top, 4).padding(.bottom, 18)
                buttons(c)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.paint(t.ink).padding(.horizontal, 28).frame(width: w, alignment: .leading)
    }

    /// Any other section.
    private func rest(_ list: [PageSection], _ w: CGFloat, ideal: CGFloat = 200, rows: Int = 1) -> [PageRow] {
        list.flatMap { s -> [PageRow] in
            switch s.kind {
            case .cards: return part(s, w) { s, W in self.sheet(s.items, W, ideal, rows: s.rows == nil ? 99 : rows) }
            case .people: return part(s, w) { s, W in self.faces(s, W, rows: 1) }
            case .moods: return part(s, w) { s, W in self.words(s.items, W, clamp(36, w * 0.042, 64)) }
            case .songs: return part(s, w) { s, W in self.labels(s, W) }
            }
        }
    }

    // MARK: The kit

    override func title(_ text: String) -> AnyView { label(text).padding(.leading, 6).padding(.bottom, 10).any() }

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = songColumns(s, W, 400)
        return Columns(items: whole(s, n), n: n, gap: 26, rowGap: 18, W: W - 10) { g, k, _ in
            SongCard(item: g, k: k % 4, n: 4, list: s.all ?? s.items, playlist: s.playlist, h: 64, radius: 32, pad: 8, playing: self.t.pill, titleSize: 14, sub: g.artistLine, t: self.t) { _, _ in
                HStack(spacing: 13) {
                    if s.ranked { Disc(number: s.start + k + 1, s: 44, z: 24, fill: .white, text: .ink) }
                    Cover(g.thumbnail, 48, radius: 24)
                }
            }.background { Ring(radius: 32, width: 5, t: self.t) }.rotationEffect(.degrees(self.lean(k) * 0.12))
        }.padding(5).any()
    }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { sheet(s.items, W, 215, rows: 9).any() }

    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = even(s.items.count, columns(W, 170, 4, 8))
        return Columns(items: whole(s, n), n: n, gap: 22, rowGap: 28, W: W) { a, k, w in self.face(a, k, w * 0.9, w) }.any()
    }

    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView { words(s.items, W, clamp(44, W * 0.06, 84)).any() }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        lead(c, w - 24) { Stick(url: c.url, s: clamp(190, h * 0.34, 300), k: 1, round: c.round, t: self.t) }.padding(.horizontal, 12).padding(.top, 34).any()
    }

    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { Stick(url: url, s: s * 0.92, k: k, round: k % 4 == 1, t: t).any() }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        inner.frame(width: W).background(t.panel(cover).color).clipShape(RoundedRectangle(cornerRadius: 28)).background { Ring(radius: 28, width: 7, deep: true, t: self.t) }.paint(t.ink).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 30)).background { Ring(radius: 30, width: 9, deep: true, t: self.t) }.rotationEffect(.degrees(-0.5)).any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        VStack(spacing: -h * 0.05) {
            AppMark(size: h * 0.46).background { Ring(radius: h * 0.106, width: h * 0.02, deep: true, t: self.t) }.rotationEffect(.degrees(-6))
            Wordy(text: "Encore", size: h * 0.15, colour: t.deep, angle: 3, t: t)
        }.frame(width: w, height: h).any()
    }

    // MARK: Pages

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let z = clamp(34, w * 0.036, 54)
        return [PageRow("lid", h, gap: 34) { Lid(c: c, w: w, h: h, t: self.t) }]
            + part(c.again, w, gap: 50) { s, W in self.sheet(s.items, W, rows: s.rows == nil ? 99 : 1) }
            + part(c.quick, w, gap: 50) { s, W in self.labels(s, W) }
            + part(c.first, w, gap: 50) { s, W in self.sheet(s.items, W, rows: s.rows == nil ? 99 : 1) }
            + part(c.moods, w, gap: 50) { s, W in self.words(s.items, W, z) } + rest(c.sections, w)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [head("Explore", w) { if w > 720 { ExploreTabs(t: self.t) } }]
            + (c.new == nil && c.lead == nil ? [] : [PageRow("new", 600, gap: 54) { FirstSheet(lead: c.lead, items: c.new?.items ?? [], W: w - 56, t: self.t).padding(.horizontal, 28) }])
            + part(c.charts, w) { s, W in self.sheet(s.items, W, 250, rows: s.rows == nil ? 99 : 2, numbers: true, list: s.all ?? s.items) }
            + part(c.moods, w) { s, W in self.words(s.items, W, clamp(36, w * 0.042, 64)) } + rest(c.sections, w)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, s = clamp(170, h * 0.27, 250)
        return [head("Library", w, gap: 10) {
            c.tabs
            if w > 1300 || w < 1090 && w > 860 { Pill(title: "New playlist", icon: "plus", fill: self.t.ink, text: self.t.page.color, small: true, action: c.newPlaylist) }
        }, PageRow("liked", s * 1.1, gap: 44) {
            HStack(spacing: 34) {
                Board(w: s * 1.75, h: s * 1.1) {
                    ForEach(Array(c.covers.prefix(3).enumerated()), id: \.offset) { k, u in Stick(url: u, s: s * 0.98, k: k + 1, t: self.t).at(CGFloat(k) * s * 0.36, CGFloat(k) * 6) }
                }
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.liked.title, size: min(104, W * 0.09), colour: self.t.ink)
                    Text(c.liked.sub).letters(14, .semibold).lineLimit(1).padding(.top, 4).padding(.bottom, 16)
                    self.buttons(c.liked)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.paint(self.t.ink).padding(.horizontal, 28)
        }] + part(c.playlists, w) { s, W in self.sheet(s.items, W, 215, rows: s.rows == nil ? 99 : 2) }
            + part(c.artists, w) { s, W in self.faces(s, W, rows: 2) } + part(c.uploads, w) { s, W in self.labels(s, W) }
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, s = clamp(200, h * 0.38, 340), n = W > 1200 ? 4 : W > 560 ? 2 : 1, count = c.tracks.count, step = count > 60 ? n * 12 : max(count, 1)
        let second = c.sections.first?.items.first { $0.thumbnail != nil && $0.thumbnail != c.top.url }?.thumbnail ?? c.top.url
        // "Album by Glass Animals" above the title becomes "Glass Animals" in the line below it.
        var top = c.top
        if let by = top.small.range(of: " by ") { top.sub = top.small[by.upperBound...] + ", " + top.sub }
        let songs = stride(from: 0, to: count, by: step).map { i in
            PageRow("tracks.\(i)", 500, gap: i + step < count ? 7 : 54) {
                Columns(items: Array(c.tracks[i..<min(i + step, count)]), n: n, gap: 27, rowGap: 17, down: true, W: W - 10) { g, j, _ in
                    let k = i + j
                    SongCard(item: g, k: k, n: count, list: c.tracks, h: 58, radius: 29, pad: 9, playing: self.t.bright, titleSize: 14, t: self.t) { on, _ in
                        Disc(number: k + 1, s: 40, z: 21, fill: on ? .ink : self.t.white, text: on ? self.t.white : .ink)
                    }.background { Ring(radius: 29, width: 5, t: self.t) }.rotationEffect(.degrees(self.lean(k) * 0.12))
                }.padding(5).padding(.horizontal, 28)
            }
        }
        return [head(c.top.small.hasPrefix("Album") ? "Album" : "Playlist", w, gap: 14), PageRow("top", s * 1.08, gap: 40) {
            self.lead(top, w) {
                Board(w: s * 1.34, h: s * 1.08) {
                    Stick(url: second, s: s * 0.62, k: 1, round: true, t: self.t).at(s * 0.72, s * 0.2)
                    Stick(url: c.top.url, s: s, k: 0, t: self.t).at(4, s * 0.03)
                }
            }
        }] + songs + rest(Array(c.sections.prefix(1)), w, ideal: 220) + rest(Array(c.sections.dropFirst()), w)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, s = clamp(240, min(h * 0.5, W * 0.4), 460)
        return [head("Artist", w, gap: 12), PageRow("top", s * 1.06, gap: 46) {
            HStack(spacing: 40) {
                Stick(url: c.top.url, s: s, k: 3, round: true, t: self.t).at(6, 0).frame(width: s * 1.04, height: s * 1.06, alignment: .topLeading)
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.top.title, size: min(190, (W - s) * 0.24), lines: 2, colour: self.t.ink)
                    Wordy(text: c.top.small, size: 22, colour: self.t.bright, angle: -2, most: W - s - 70, t: self.t).padding(.leading, 6).padding(.top, 16).padding(.bottom, 26)
                    self.buttons(c.top)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.paint(self.t.ink).padding(.horizontal, 28)
        }] + part(c.songs, w) { s, W in self.labels(s, W) } + part(c.albums, w) { s, W in self.sheet(s.items, W, 220, rows: s.rows == nil ? 99 : 1) } + rest(c.sections, w)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("field", 78, gap: c.top == nil ? 20 : 14) { c.field }]
            + (c.top.map { top in [PageRow("top", 280, gap: 44) { self.lead(top, w) { Stick(url: top.url, s: clamp(170, h * 0.29, 270), k: 1, round: top.round || c.topItem?.kind == .artist, t: self.t).padding(4) } }] } ?? [])
            + part(c.songs, w) { s, W in self.labels(s, W) } + rest(c.sections, w, ideal: 220, rows: 2)
    }

    /// The parts of Settings are words you stick on; the chosen one is bigger.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        VStack(alignment: .leading, spacing: 0) {
            StickerHead(name: "Settings", w: w, t: t) { EmptyView() }
            Wrap(gap: 22, rowGap: 23.5, top: true) {
                ForEach(Array(c.parts.enumerated()), id: \.element) { i, p in
                    let on = p == c.chosen
                    Button { c.choose(p) } label: { Wordy(text: p.rawValue, size: on ? 30 : 23, colour: on ? self.t.bright : self.t.deep, angle: self.lean((i + 1) * 3) * 0.4, icon: p.rawValue, t: self.t) }
                        .buttonStyle(Lively()).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(.horizontal, 34).padding(.top, 8).padding(.bottom, 37.5).frame(width: w, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Poster(c.chosen.rawValue, 48).frame(height: 52)
                c.controls.frame(width: max(200, w - 124), alignment: .leading)
            }
            .padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 12).frame(width: w - 68, alignment: .leading)
            .background(t.dark ? t.pageLow.color : .white, in: RoundedRectangle(cornerRadius: 30)).background { Ring(radius: 30, width: 8, t: self.t) }.paint(t.ink).padding(.horizontal, 34)
        }.any()
    }

    // MARK: The full-screen player

    /// One huge sticker with its name stuck over it, the next songs round the edge, the buttons on a sticker below.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let pw = clamp(330, h * 0.56, 500), W = pw - 52, u = min(h < 620 ? 0.76 : 1, W / 330), ph = 36 + 12 + 78 * u + 16 + max(36, 44 * u) + 42, y = h - ph - 28
        let s = min(y - 126, w * 0.44), z = clamp(44, s * 0.2, 112), x0 = (w - s) / 2, small = clamp(84, min((x0 - 60) / 2.05, h * 0.2), 190)
        // Which of the next songs lie at the left and at the right, and where.
        let spots: [(CGFloat, CGFloat, Int, Int)] = [(0.06, 0.06, 0, 3), (0.52, 0.3, 1, 5), (0.1, 0.56, 2, 6)]
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            if x0 > 150 {
                ForEach(spots, id: \.2) { fx, fy, k, r in
                    let x = 30 + fx * (x0 - 30 - small), top = 84 + fy * (y - 84 - small)
                    if k < c.next.count { QueueButton(item: c.next[k]) { Stick(url: c.next[k].thumbnail, s: small, k: k, round: k == 1, t: self.t) }.at(x, top) }
                    if r < c.next.count { QueueButton(item: c.next[r]) { Stick(url: c.next[r].thumbnail, s: small, k: k + 3, round: k != 1, t: self.t) }.at(w - x - small, top + CGFloat(k - 1) * 14) }
                }
            }
            Stick(url: c.url, s: s, angle: -3, t: self.t).at(x0, 74)
            Wordy(text: c.item.title, size: z, colour: self.t.calm(self.t.deep), angle: 2, most: min(w - 160, s * 1.15), t: self.t).at(0, y - 22 - z * 1.6, w: w, h: z * 1.52, .center)
            BigBoard(W: W, fill: self.t.pill.color, sign: .ink, u: u, t: self.t, glass: false).padding(.top, 20).frame(width: pw, height: ph, alignment: .top)
                .background(self.t.dark ? Color(hex: "#1D181B")! : .white, in: RoundedRectangle(cornerRadius: 38)).background { Ring(radius: 38, width: 7, t: self.t) }.at((w - pw) / 2, y)
            Wordy(text: c.item.artistLine, size: clamp(20, s * 0.055, 30), colour: self.t.bright, angle: 5, most: max(120, w - x0 - s * 0.62 - 60), t: self.t).at(x0 + s * 0.62, 88)
        }.paint(t.ink).any()
    }

    /// Every line is a sticker; the one being sung is the big one.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, z = min(124, H * 0.155, w * 0.1), small = clamp(20, h * 0.04, 38), W = min(w - 90, 1080)
        let after = H > 620 ? 3 : H > 430 ? 2 : 1
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            if w > 1050 {
                ForEach(Array([(0, 0.1), (1, 0.62), (0, 0.7), (1, 0.12)].enumerated()), id: \.offset) { i, spot in
                    if i < c.next.count { Stick(url: c.next[i].thumbnail, s: 130, k: i + 2, round: i % 2 == 1, t: self.t).at(spot.0 == 1 ? w - 150 - w * 0.02 : w * 0.02 + 10, 76 + H * spot.1) }
                }
            }
            LyricsOr {
                VStack(spacing: clamp(14, H * 0.034, 28)) {
                    if H > 560 { LyricChip(d: -2, size: small, w: w, most: W, t: self.t) }
                    LyricChip(d: -1, size: small, w: w, most: W, t: self.t)
                    SungSticker(z: z, most: W, t: self.t)
                    ForEach(1...after, id: \.self) { LyricChip(d: $0, size: small, w: w, most: W, t: self.t) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.at(0, 66, w: w, h: H)
        }.paint(t.ink).any()
    }

    /// A sheet of labels in the order they play, the next song as the big sticker.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, side = w > 800, lw = side ? clamp(230, w * 0.29, 420) : 0, x = side ? 74 + lw : 28, W = w - x - 34, n = W > 700 ? 2 : 1, s = min(lw * 0.86, H * 0.52)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            if side, let q = c.next.first {
                VStack(spacing: 0) {
                    QueueButton(item: q) {
                        VStack(spacing: -s * 0.13) {
                            Stick(url: q.thumbnail, s: s, angle: -3, t: self.t)
                            Wordy(text: q.title, size: s * 0.17, colour: self.t.deep, angle: 2, most: lw * 0.8, t: self.t)
                        }
                    }
                    NextIn(words: q.artistLine + ", in ").letters(14, .bold).padding(.top, 20).padding(.bottom, 14)
                    NextButtons(item: q, fill: self.t.ink, text: self.t.page.color, fill2: self.t.soft, text2: self.t.ink)
                }.at(28, 70 + (H - s - 150) / 2, w: lw, h: s + 150, .top)
            }
            QueueHead(W: W, t: self.t).at(x, 70)
            QueueScroll(x: x, y: 124, W: W, h: h) {
                let list = Array(c.next.dropFirst(side ? 1 : 0)), cw = columnWidth(W - 10, n, 28), first = side ? 2 : 1
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(cw), spacing: 28), count: n), alignment: .leading, spacing: 18) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { k, g in
                        QueueButton(item: g) { QueueLabel(item: g, number: k + first, colour: self.t.calm((k + k / n) % 2 == 0 ? self.t.deep : self.t.bright), w: cw, t: self.t) }
                    }
                }.padding(.horizontal, 5).padding(.vertical, 4)
            }
        }.paint(t.ink).any()
    }

    // MARK: The small players

    /// The song's name on a leaning sticker.
    private func say(_ text: String, _ z: CGFloat, _ colour: NSColor, letters: CGFloat? = nil, centred: Bool = false) -> some View {
        let c = t.calm(colour)
        return FitText(text: text, size: letters ?? z, colour: t.on(c), centred: centred).padding(.horizontal, z * 0.42).padding(.top, z * 0.2).padding(.bottom, z * 0.26)
            .background(c.color, in: RoundedRectangle(cornerRadius: z * 0.44)).background { Ring(radius: z * 0.44, width: z * 0.12, t: self.t) }
    }

    override func tall(_ c: NowContent) -> AnyView {
        Board(w: 300, h: 452) {
            Stick(url: c.url, s: 264, angle: -3, t: self.t).at(18, 0)
            Wordy(text: c.item.artistLine, size: 20, colour: self.t.bright, angle: 5, most: 120, t: self.t).at(150, 16)
            self.say(c.item.title, 46, self.t.deep, centred: true).frame(width: 264).rotationEffect(.degrees(2)).at(0, 222, w: 300, .top)
            VStack(spacing: 15) { TimeLine(h: 7, faint: 0.24); Trio(s: 52, fill: self.t.pill.color, sign: .ink, gap: 0, more: true) }.padding(.horizontal, 20).padding(.top, 20).frame(width: 268, height: 122, alignment: .top)
                .background(self.t.paleBody(c.tint).color, in: RoundedRectangle(cornerRadius: 32)).background { Ring(radius: 32, width: 6, t: self.t) }.at(16, 320)
        }.paint(t.ink).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        Board(w: 384, h: 104) {
            Capsule().fill(self.t.paleBody(c.tint).color).background { Ring(radius: 39, width: 6, t: self.t) }.at(52, 14, w: 326, h: 78)
            Stick(url: c.url, s: 104, round: true, angle: -4, t: self.t).at(0, 0)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 29, colour: self.t.ink)
                Text(c.item.artistLine).letters(13, .semibold).lineLimit(1).padding(.bottom, 7)
                TimeLine(h: 5, faint: 0.24)
            }.at(118, 24, w: 120)
            Trio(s: 44, fill: self.t.pill.color, sign: .ink, gap: 2).at(246, 31)
        }.paint(t.ink).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        Board(w: 340, h: 160) {
            self.t.pageLow.color
            Stick(url: c.url, s: 126, angle: -4, t: self.t).at(16, 16)
            self.say(c.item.title, 32, self.t.deep, letters: 34).rotationEffect(.degrees(2)).at(126, 40, w: 196)
            Wordy(text: c.item.artistLine, size: 18, colour: self.t.calm(self.t.bright), angle: -2, low: true, most: 135, t: self.t).at(168, 104)
        }.clipped().paint(t.ink).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        Board(w: 640, h: 268) {
            RoundedRectangle(cornerRadius: 48).fill(self.t.paleBody(c.tint).color).background { Ring(radius: 48, width: 7, t: self.t) }.at(56, 18, w: 584, h: 232)
            Stick(url: c.url, s: 244, angle: -4, t: self.t).at(0, 12)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 68, colour: self.t.word(0)).padding(.leading, -2)
                Text(c.item.artistLine).letters(17, .semibold).lineLimit(1).padding(.bottom, 16)
                TimeLine(h: 7, faint: 0.24)
                Trio(s: 56, fill: self.t.pill.color, sign: .ink, gap: 18).padding(.top, 14)
            }.at(284, 18, w: 322, h: 232, .leading)
        }.paint(t.ink).any()
    }
}

// MARK: - What stickers are made of

@MainActor
private enum StickerLook {
    /// The colour left round a sticker when it is cut out.
    static func edge(_ t: Tones) -> Color { t.dark ? Color(hex: "#332C30")! : .white }
    /// How far sticker `k` leans, in degrees.
    static func lean(_ k: Int) -> CGFloat { [-6, 5, -4, 6, -5, -4, 7, -5][k % 8] }
}

/// The cut edge round a shape, with the shadow it throws. `radius`: the corners of the shape itself.
private struct Ring: View {
    let radius: CGFloat, width: CGFloat
    /// A long shadow, for things that float above the page.
    var deep = false
    let t: Tones
    var body: some View {
        RoundedRectangle(cornerRadius: radius + width).fill(StickerLook.edge(t)).padding(-width)
            .shadow(color: .black.opacity(deep ? 0.42 : 0.24), radius: deep ? 40 : 9, y: deep ? 30 : 8)
    }
}

/// A cover as a sticker: square with round corners, or round.
private struct Stick: View {
    let url: URL?
    let s: CGFloat
    var k = 0
    var round = false
    /// Leans this far; left out, its number decides.
    var angle: CGFloat? = nil
    let t: Tones
    var body: some View {
        let inner = s * 0.91
        Cover(url, inner, radius: round ? inner / 2 : inner * 0.15)
            .frame(width: s, height: s)
            .background(RoundedRectangle(cornerRadius: round ? s / 2 : s * 0.19).fill(StickerLook.edge(t)).shadow(color: .black.opacity(0.26), radius: 8, y: 7))
            .rotationEffect(.degrees(angle ?? StickerLook.lean(k)))
    }
}

/// A word as a sticker, in poster letters.
private struct Wordy: View {
    let text: String
    let size: CGFloat
    let colour: NSColor
    var angle: CGFloat = 0
    /// Shows the picture of this mood behind the word.
    var mood = false
    var icon: String? = nil
    /// A lower sticker, with less room round the word.
    var low = false
    /// Width of the cut edge; left out, it follows the letters.
    var ring: CGFloat? = nil
    /// The word gets smaller, or rolls, when it would be wider than this.
    var most: CGFloat = .infinity
    let t: Tones

    init(text: String, size: CGFloat, colour: NSColor, angle: CGFloat = 0, mood: Bool = false, icon: Bool, most: CGFloat = .infinity, t: Tones) {
        self.init(text: text, size: size, colour: colour, angle: angle, mood: mood, icon: icon ? Moods.icon(text) : nil, most: most, t: t)
    }
    init(text: String, size: CGFloat, colour: NSColor, angle: CGFloat = 0, mood: Bool = false, icon: String? = nil, low: Bool = false, ring: CGFloat? = nil, most: CGFloat = .infinity, t: Tones) {
        self.text = text; self.size = size; self.colour = colour; self.angle = angle; self.mood = mood; self.icon = icon; self.low = low; self.ring = ring; self.most = most; self.t = t
    }

    var body: some View {
        let z = size, room = most - z * (icon == nil ? 0.84 : 1.78), shape = RoundedRectangle(cornerRadius: z * (low ? 0.44 : 0.46))
        let wide = (text as NSString).size(withAttributes: [.font: AppTheme.sticker.posterNS(z), .kern: -0.025 * z]).width > room
        HStack(spacing: z * 0.22) {
            if let icon { Icon(icon, z * 0.72).offset(y: z * 0.04) }
            if wide { FitText(text: text, size: z, colour: t.on(colour)).frame(width: max(20, room)).padding(.bottom, -z * 0.14) } else { Poster(text, z) }
        }
        .padding(.horizontal, z * 0.42).padding(.top, z * (low ? 0.2 : 0.26)).padding(.bottom, z * (low ? 0.26 : 0.34)).foregroundStyle(t.on(colour))
        .background { if mood { MoodPicture(title: text, colour: colour, clear: UnitPoint(x: -0.4, y: 0.5), full: UnitPoint(x: 0.8, y: 0.5)) } else { colour.color } }
        .clipShape(shape).background { Ring(radius: z * 0.46, width: ring ?? z * 0.12, t: t) }
        .rotationEffect(.degrees(angle))
    }
}

/// A round number.
private struct Disc: View {
    let number: Int
    let s: CGFloat, z: CGFloat
    let fill: Color, text: Color
    var body: some View { Poster("\(number)", z).foregroundStyle(text).frame(width: s, height: s).background(fill, in: Circle()) }
}

/// A name on a small black sticker.
private struct NameTag: View {
    let title: String, sub: String
    var size: CGFloat = 14, small: CGFloat = 12.5
    var across: CGFloat = 13, up: CGFloat = 7, radius: CGFloat = 14, ring: CGFloat = 4
    /// The widest it may get.
    let most: CGFloat
    let t: Tones
    var body: some View {
        let font = NSFont.systemFont(ofSize: size, weight: .bold), room = most - across * 2
        let natural = max((title as NSString).size(withAttributes: [.font: font]).width, (sub as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: small, weight: .medium)]).width) + 1
        VStack(spacing: 0) {
            FitText(text: title, size: size, letters: .plain(.bold), colour: t.white, centred: true)
            if !sub.isEmpty { Text(sub).letters(small).lineLimit(1).opacity(0.88) }
        }
        .frame(width: max(10, min(ceil(natural), room))).padding(.horizontal, across).padding(.vertical, up).foregroundStyle(t.white)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: radius)).background { Ring(radius: radius, width: ring, t: t) }
    }
}

/// A cover sticker with its name on a second, smaller sticker.
private struct Named: View {
    let title: String, sub: String
    let url: URL?
    let k: Int
    var number: Int? = nil
    let w: CGFloat
    let t: Tones
    var body: some View {
        Board(w: w, h: w * 1.08) {
            Stick(url: url, s: w * 0.86, k: k, round: k % 4 == 1, t: t).at(w * 0.07, w * 0.05)
            NameTag(title: title, sub: sub, most: w, t: t).rotationEffect(.degrees(-StickerLook.lean(k) * 0.4)).at(0, 0, w: w, h: w * 1.08, .bottom)
            if let number {
                let c = k % 2 == 0 ? t.bright : t.deep
                Disc(number: number, s: w * 0.27, z: w * 0.16, fill: c.color, text: t.on(c)).background { Ring(radius: w * 0.135, width: 4, t: t) }.rotationEffect(.degrees(-8)).at(2, 0)
            }
        }
    }
}

/// The newest album and the others, on one sheet.
private struct FirstSheet: View {
    let lead: TopContent?
    let items: [MediaItem]
    let W: CGFloat
    let t: Tones
    private struct Entry: Identifiable { let id: String; let item: MediaItem? }
    var body: some View {
        let all = (lead == nil ? [] : [Entry(id: "lead", item: nil)]) + items.filter { $0.title != lead?.title }.map { Entry(id: $0.id, item: $0) }
        let most = columns(W, 300, 4, 8), n = [most, most - 1, most - 2].first { $0 > 2 && all.count % $0 == 0 } ?? most
        Columns(items: Array(all.prefix(n * 2)), n: n, gap: 14, rowGap: 26, W: W) { e, k, c in
            if let x = e.item { ItemButton(item: x) { _ in Named(title: x.title, sub: x.maker.isEmpty ? x.kindName : x.maker, url: x.thumbnail, k: k, w: c, t: t) } } else if let lead {
                Button(action: lead.actions.play) { Named(title: lead.title, sub: lead.sub, url: lead.url, k: k, w: c, t: t) }.buttonStyle(Lively()).accessibilityLabel("Play " + lead.title)
            }
        }
    }
}

/// Puts its children one after the other and starts a new row when one is full.
private struct Wrap: Layout {
    let gap: CGFloat, rowGap: CGFloat
    /// Lines up the tops of a row, in place of the middles.
    var top = false
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let r = rows(subviews, proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? r.map(\.w).max() ?? 0, height: r.map(\.h).reduce(0, +) + rowGap * CGFloat(max(0, r.count - 1)))
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = b.minY
        for row in rows(subviews, b.width) {
            var x = b.minX
            for i in row.items { let s = subviews[i].sizeThatFits(.unspecified); subviews[i].place(at: CGPoint(x: x, y: top ? y : y + (row.h - s.height) / 2), proposal: .unspecified); x += s.width + gap }
            y += row.h + rowGap
        }
    }
    private func rows(_ subviews: Subviews, _ width: CGFloat) -> [(items: [Int], w: CGFloat, h: CGFloat)] {
        var out: [(items: [Int], w: CGFloat, h: CGFloat)] = []
        for i in subviews.indices {
            let s = subviews[i].sizeThatFits(.unspecified)
            if let last = out.last, last.w + gap + s.width <= width { out[out.count - 1] = (last.items + [i], last.w + gap + s.width, max(last.h, s.height)) } else { out.append(([i], s.width, s.height)) }
        }
        return out
    }
}

/// The name of a page with its buttons at the right.
private struct StickerHead<Right: View>: View {
    let name: String
    let w: CGFloat
    let t: Tones
    @ViewBuilder let right: () -> Right
    var body: some View {
        HStack(spacing: 14) { Text(name).letters(22, .bold).lineLimit(1).fixedSize(); Spacer(minLength: 0); right() }.paint(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }
}

// MARK: - Home

/// The lid of the laptop, covered in stickers. The one you played last is the big one in the middle.
private struct Lid: View {
    let c: HomeContent
    let w: CGFloat, h: CGFloat
    let t: Tones
    /// Straight rows in place of leaning stickers.
    @State private var tidy = false

    /// Where the words lie (column, row), and which mood each one shows.
    private static let places: [(x: Int, y: Int, mood: Int)] = [(2, 0, 0), (0, 1, 1), (4, 1, 2), (1, 3, 8), (3, 3, 6), (5, 2, 5)]
    private struct Cell: Identifiable { let id: Int; let x: Int, y: Int; var item: MediaItem; var k = 0 }

    var body: some View {
        let n = Int(clamp(4, ((w - 32) / 205).rounded(), 8)), c1 = (w - 32) / CGFloat(n), rows = max(2, Int(ceil((h - 66) / c1))), bx = (n - 2) / 2, by = rows > 3 ? 1 : 0
        Board(w: w, h: 70 + CGFloat(rows) * c1 * 0.97) {
            StickerHead(name: "Your stickers", w: w, t: t) {
                HStack(spacing: 14) {
                    if w > 640 { Pill(title: tidy ? "Shake up" : "Tidy up", icon: "grid", fill: t.soft, text: t.ink, small: true) { withAnimation(.spring(duration: 0.45, bounce: 0.3)) { tidy.toggle() } } }
                    Pill(title: "Add", icon: "plus", fill: t.ink, text: t.page.color, small: true) { AppModel.shared.newPlaylistFor = [] }
                }
            }
            ForEach(cells(n, rows, bx, by)) { cell in
                let angle = tidy ? 0 : StickerLook.lean(cell.x * 3 + cell.y * 5)
                ItemButton(item: cell.item) { _ in
                    if cell.item.kind == .mood { Wordy(text: cell.item.title, size: c1 * (cell.item.title.count > 6 ? 0.21 : 0.28), colour: Moods.colour(cell.item.title, tile: cell.item.tileColor, t), angle: angle, mood: true, ring: c1 * 0.034, most: c1, t: t) }
                    else { LidSticker(item: cell.item, s: c1 * 0.87, round: cell.k % 4 == 1, angle: angle, t: t) }
                }
                .frame(width: c1, height: c1 * 0.95).at(16 + CGFloat(cell.x) * c1, 70 + CGFloat(cell.y) * c1 * 0.97)
            }
            if let lead = c.lead { big(lead, c1).at(16 + CGFloat(bx) * c1 + c1 * 0.14, 70 + CGFloat(by) * c1 * 0.97 + c1 * 0.08) }
        }
    }

    /// What lies where. The four places in the middle stay free for the big one.
    private func cells(_ n: Int, _ rows: Int, _ bx: Int, _ by: Int) -> [Cell] {
        var seen: Set<String> = [c.lead?.title ?? ""], covers: [MediaItem] = []
        for s in [c.first, c.again, c.quick].compactMap({ $0 }) + c.sections.filter({ $0.kind != .moods }) {
            for i in s.items where i.thumbnail != nil && seen.insert(i.title).inserted { covers.append(i) }
        }
        let moods = c.moods?.items ?? []
        var out: [Cell] = [], k = 0
        for y in 0..<rows {
            for x in 0..<n where c.lead == nil || !(x >= bx && x < bx + 2 && y >= by && y < by + 2) {
                if let p = Self.places.first(where: { $0.x == x && $0.y == y }), p.mood < moods.count { out.append(Cell(id: y * n + x, x: x, y: y, item: moods[p.mood])); continue }
                // With enough covers the lid is always full: they start again from the first.
                guard k < covers.count || covers.count > 7 else { continue }
                out.append(Cell(id: y * n + x, x: x, y: y, item: covers[k % covers.count], k: k)); k += 1
            }
        }
        return out
    }

    private func big(_ lead: TopContent, _ c1: CGFloat) -> some View {
        let s = c1 * 1.72
        return WhilePlaying(c: lead) { lead in Button(action: lead.actions.play) {
            Board(w: s, h: s) {
                RoundedRectangle(cornerRadius: s * 0.15).fill(StickerLook.edge(t)).shadow(color: .black.opacity(0.34), radius: 17, y: 14)
                Cover(lead.url, s - c1 * 0.1, radius: s * 0.115).at(c1 * 0.05, c1 * 0.05)
                Icon(lead.playIcon, c1 * 0.175).offset(x: lead.playIcon == "play" ? c1 * 0.011 : 0).foregroundStyle(Color.ink).frame(width: c1 * 0.38, height: c1 * 0.38).background(t.whiteFill, in: Circle())
                    .shadow(color: .black.opacity(0.28), radius: 9, y: 6).at(0, 0, w: s, h: s * 0.88, .center)
                NameTag(title: lead.title, sub: lead.sub, small: 13, across: 15, up: 9, radius: 16, most: s * 0.84, t: t).at(0, 0, w: s, h: s + c1 * 0.05, .bottom)
            }.rotationEffect(.degrees(tidy ? 0 : 3))
        }.buttonStyle(Lively()).accessibilityLabel("\(lead.playLabel) \(lead.title)") }
    }
}

/// A sticker on the lid. Its name shows when the pointer is on it.
private struct LidSticker: View {
    let item: MediaItem
    let s: CGFloat
    let round: Bool
    let angle: CGFloat
    let t: Tones
    @State private var hover = false
    var body: some View {
        Stick(url: item.thumbnail, s: s, round: round, angle: angle, t: t)
            .overlay(alignment: .bottom) {
                if hover { NameTag(title: item.title, sub: item.maker, size: 13.5, across: 11, up: 6, radius: 13, ring: 3, most: s + 16, t: t).fixedSize().offset(y: 6).transition(.opacity) }
            }
            .onHover { on in withAnimation(.easeOut(duration: 0.15)) { hover = on } }
            .zIndex(hover ? 4 : 0).accessibilityElement(children: .ignore).accessibilityLabel("\(item.title), \(item.maker)")
    }
}

// MARK: - Lyrics and Up next

/// A line before or after the one being sung, on a small sticker. A click goes there.
private struct LyricChip: View {
    let d: Int
    let size: CGFloat
    /// Width of the window, and the widest a sticker may get.
    let w: CGFloat, most: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        if let line = feed.line(d) {
            let n = (feed.at ?? 0) + d, aside = ([0.36, 0.62, 0.44, 0.6, 0.4, 0.58, 0.46][((n % 7) + 7) % 7] - 0.5) * w * 0.42
            Wordy(text: line.text, size: size, colour: t.calm(d % 2 == 0 ? t.deep : t.bright), angle: StickerLook.lean(max(0, n)) * 0.42, low: true, most: min(most, w * 0.84), t: t)
                .offset(x: aside).id(line.id).transition(.opacity).onTapGesture { feed.jump(d) }.accessibilityAddTraits(.isButton)
        }
    }
}

/// The line being sung, on the big sticker.
private struct SungSticker: View {
    let z: CGFloat, most: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        if let line = feed.line(0) {
            LyricText(d: 0, size: z * 0.638, lines: 3, centred: true, unsung: t.ink.opacity(0.55)).paint(t.word(0))
                .padding(.horizontal, z * 0.4).padding(.top, z * 0.24).padding(.bottom, z * 0.2).frame(width: min(most, z * (line.text.count > 40 ? 9 : 6)))
                .background { Ring(radius: z * 0.5, width: z * 0.12, t: t) }
                .rotationEffect(.degrees(-1.4))
        }
    }
}

/// A song of Up next on a label.
private struct QueueLabel: View {
    let item: MediaItem
    let number: Int
    let colour: NSColor
    let w: CGFloat
    let t: Tones
    var body: some View {
        let text = t.on(colour)
        HStack(spacing: 13) {
            Cover(item.thumbnail, 44, radius: 22)
            Poster("\(number)", 25).frame(width: 30)
            VStack(alignment: .leading, spacing: 0) { FitText(text: item.title, size: 15, letters: .plain(.bold), colour: text); Text(item.artistLine).letters(13).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
            Text(item.duration.map { formatTime($0) } ?? "").letters(13, .semibold).monospacedDigit().fixedSize()
        }
        .padding(.leading, 8).padding(.trailing, 20).frame(width: w, height: 58).background(colour.color, in: Capsule()).paint(text)
        .background { Ring(radius: 29, width: 5, t: t) }.rotationEffect(.degrees(StickerLook.lean(number - 1) * 0.12))
    }
}
