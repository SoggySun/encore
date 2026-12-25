// Flyer: a wall of taped-up gig posters, each one designed around its cover.
// The mock-up it follows is branding/themes/Flyer/theme.js.

import SwiftUI

/// How far the posters and the strips lean, in degrees, used in turn.
private let leans: [Double] = [-1, 0.8, -0.7, 1, -0.8, 0.9]
private let stripLeans: [Double] = [-0.35, 0.3, -0.2, 0.4, 0.25, -0.4, 0.35, -0.25]

final class FlyerDesign: ThemeDesign {
    override var round: CGFloat { 2 }

    // MARK: Pieces

    private func paper(_ t: Tones) -> Color { flyerPaper(t) }
    private var paperInk: Color { flyerInk(t) }

    /// A sheet of paper taped to the wall.
    private func sheet<V: View>(_ W: CGFloat, lean: Double = 0, radius: CGFloat = 0, top: CGFloat = 26, side: CGFloat = 28, bottom: CGFloat = 26, @ViewBuilder _ inner: () -> V) -> some View {
        inner().paint(paperInk).padding(.horizontal, side).padding(.top, top).padding(.bottom, bottom).frame(width: W, alignment: .topLeading)
            .background { RoundedRectangle(cornerRadius: radius).fill(paper(t)).shadow(color: .black.opacity(0.26), radius: 13, y: 10) }
            .taped(lean == 0 ? 0.6 : lean, t).rotationEffect(.degrees(lean))
    }

    /// A heading: big letters on a coloured slip.
    private func label(_ text: String) -> some View {
        Poster(text, 34).foregroundStyle(t.white).padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 10)
            .background { Rectangle().fill(t.deep.color).shadow(color: .black.opacity(0.22), radius: 6, y: 5) }
            .rotationEffect(.degrees(-1.2))
    }

    /// The quiet first line of a page: its name, a few words, its buttons.
    private func head<V: View>(_ name: String, _ sub: String, _ w: CGFloat, @ViewBuilder _ right: () -> V) -> some View {
        HStack(spacing: 14) {
            Text(name).letters(22, .bold).lineLimit(1).fixedSize()
            Text(sub).letters(14).foregroundStyle(t.dim).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            right()
        }
        .paint(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }
    private func headRow(_ name: String, _ sub: String, _ w: CGFloat, top: TopContent? = nil) -> PageRow {
        PageRow("head", 74, gap: 8) {
            self.head(name, sub, w) { if let top { ActionRow(c: top, fill: self.t.ink, text: self.t.page.color, fill2: self.t.soft, text2: self.t.ink) } }
        }
    }

    /// Posters in columns of about `ideal` points. `from` is where the row of layouts starts.
    private func wall(_ s: PageSection, _ W: CGFloat, _ ideal: CGFloat, from: Int) -> AnyView {
        let n = wallColumns(W, ideal)
        return Columns(items: whole(s, n), n: n, gap: 20, rowGap: 22, W: W) { c, k, p in WallPoster(item: c, k: k + from, p: p, t: self.t) }.any()
    }
    private func wallColumns(_ W: CGFloat, _ ideal: CGFloat) -> Int { Int(clamp(2, max(W > 640 ? 3 : 2, (W / ideal).rounded()), 6)) }

    /// A section of its own: the slip with its name, then `body`.
    private func part(_ s: PageSection?, _ w: CGFloat, gap: CGFloat = 54, _ body: @escaping (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let title = PageRow(s.id + ".title", 48, gap: 26) { SectionHead(section: s, t: self.t) { self.label(s.title) }.frame(width: w - 56).padding(.horizontal, 28) }
        return (s.title.isEmpty ? [] : [title]) + [PageRow(s.id, 330, gap: gap) { body(s, w - 56).padding(.horizontal, 28) }]
    }

    /// The other sections of a page. Songs hang on a sheet of their own.
    private func rest(_ list: [PageSection], _ w: CGFloat, _ ideal: CGFloat = 250, from: Int = 4) -> [PageRow] {
        list.flatMap { s -> [PageRow] in
            switch s.kind {
            case .cards: return part(s, w) { self.wall($0, $1, ideal, from: from) }
            case .songs where s.items.count <= 10: return running(s, w, lean: -0.4)
            default: return part(s, w) { self.body($0, $1) }
            }
        }
    }

    /// A list of songs under a big title, on one wide sheet.
    private func running(_ s: PageSection?, _ w: CGFloat, lean: Double, ranked: Bool = true, most: Int = 10, gap: CGFloat = 54) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let W = w - 56, w1 = W - 56, songs = Array(s.items.prefix(most))
        return [PageRow(s.id, 430, gap: gap) {
            self.sheet(W, lean: lean) {
                VStack(alignment: .leading, spacing: 12 - min(76, W * 0.1) * 0.16) {
                    SectionHead(section: s, t: self.t) { FitText(text: s.title, size: min(76, W * 0.1), colour: self.paperInk) }
                    Columns(items: songs, n: W > 1106 ? 2 : 1, gap: 34, rowGap: 0, down: true, W: w1) { g, k, _ in
                        SongLine(item: g, list: s.all ?? s.items, rank: ranked ? (k + 1, self.paperInk) : nil, radius: 0, ruled: true)
                    }
                }
            }.padding(.horizontal, 28)
        }]
    }

    /// A wide poster in one colour: `picture` fills it, the words stand at the left.
    private func billboard<V: View>(_ c: TopContent, _ W: CGFloat, _ H: CGFloat, _ colour: NSColor, words: CGFloat, big: CGFloat, lean: Double, small: Bool = true, @ViewBuilder _ picture: @escaping () -> V) -> some View {
        Board(w: W, h: H) {
            Rectangle().fill(colour.color).shadow(color: .black.opacity(0.3), radius: 14, y: 12)
            picture().frame(width: W, height: H).clipped()
            VStack(alignment: .leading, spacing: 0) {
                if small { Text(c.small).letters(14, .bold).lineLimit(1) }
                FitText(text: c.title, size: big, colour: self.t.on(colour)).padding(.vertical, small ? 6 : 0)
                if !c.sub.isEmpty { Text(c.sub).letters(14, .semibold).lineLimit(1).padding(.top, small ? 0 : 4).padding(.bottom, small ? 16 : 14) }
                ActionRow(c: c, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.on(colour))
            }.at(small ? 30 : 28, 0, w: words, h: H, .leading)
        }
        .paint(t.on(colour)).taped(lean < 0 ? 0.5 : -0.5, t).rotationEffect(.degrees(lean))
    }

    /// A big poster with a taped sheet next to it.
    private func pair<P: View, V: View>(_ w: CGFloat, _ h: CGFloat, title: String, poster: (CGFloat) -> P, inner: (CGFloat) -> V) -> some View {
        let W = w - 56, p = clamp(230, min(W * 0.4, h - 230), 560), sw = W - p - 34
        return HStack(alignment: .top, spacing: 34) {
            poster(p)
            sheet(sw, lean: 0.35) {
                VStack(alignment: .leading, spacing: 12) { FitText(text: title, size: min(64, sw * 0.12), colour: paperInk); inner(sw - 56) }
            }
        }.padding(.horizontal, 28).padding(.top, 2)
    }

    /// The poster of a whole page: it plays the album or opens the artist.
    private func topPoster(_ c: TopContent, item: MediaItem? = nil, caption: String, k: Int, p: CGFloat) -> AnyView {
        if let item { return WallPoster(item: item, k: k, p: p, t: t, url: c.url, caption: caption).any() }
        return Button(action: c.actions.play) {
            VStack(alignment: .leading, spacing: 14) { PosterArt(title: c.title, url: c.url, k: k, p: p, t: self.t); Caption(text: caption, t: self.t) }
        }.buttonStyle(Lively()).any()
    }

    // MARK: The kit

    override func title(_ text: String) -> AnyView { label(text).padding(.bottom, 10).any() }

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: songColumns(s, W, 440), gap: 20, rowGap: 12, W: W) { g, k, _ in
            SongStrip(item: g, k: k % 4, n: 4, lean: stripLeans[k % 8], list: s.all ?? s.items, playlist: s.playlist, h: 58, sub: g.artistLine, t: self.t) { _ in
                if s.ranked { Text("\(s.start + k + 1)").font(self.look.theme.poster(30)).frame(width: 54, height: 58).background(.black.opacity(0.3)) } else { Cover(g.thumbnail, 58) }
            }
        }.any()
    }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { wall(s, W, 235, from: 2) }
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView { wall(s, W, 235, from: 5) }

    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 210, 3, 6)
        return Columns(items: whole(s, n), n: n, gap: 22, rowGap: 26, W: W) { m, k, p in TearOff(item: m, k: k, p: p, t: self.t) }.any()
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, H = clamp(230, h * 0.36, 330)
        return FullColour(c.url) { cover in
            self.billboard(c, W, H, self.t.calm(cover, 0.06), words: W * 0.6, big: min(140, H * 0.42), lean: -0.4) {
                Ink(url: c.url, contrast: 1.5, focus: 0.4, onOwn: true).opacity(0.9).fadesIn(from: 0, to: 0.55).at(W * 0.38, 0, w: W * 0.62, h: H)
            }
        }.padding(.horizontal, 28).padding(.top, 26).any()
    }

    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        let lean = leans[((k % 6) + 6) % 6]
        return Cover(url, s).background { Rectangle().shadow(color: .black.opacity(0.3), radius: 8, y: 6) }.taped(lean, t).rotationEffect(.degrees(lean * 1.4)).any()
    }

    /// A poster without the line under it, for the wall of the sign-in page.
    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        PosterArt(title: item.title, url: item.thumbnail, k: k, p: s, t: t).any()
    }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        inner.frame(width: W).background { Rectangle().fill(paper(t)).shadow(color: .black.opacity(0.45), radius: 40, y: 30) }
            .taped(0.5, t).rotationEffect(.degrees(-0.35)).paint(paperInk).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipped().padding(12)
            .background { Rectangle().fill(paper(t)).shadow(color: .black.opacity(0.4), radius: 25, y: 22) }
            .taped(0.4, t).rotationEffect(.degrees(-0.3)).padding(-12).any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h * 0.8, W = H * 0.72
        return VStack(spacing: 0) {
            AppMark(size: W * 0.62)
            Spacer(minLength: 0)
            Poster("Encore", W * 0.34).foregroundStyle(t.white)
        }
        .padding(.top, H * 0.12).padding(.bottom, H * 0.05).frame(width: W, height: H)
        .background { Rectangle().fill(t.deep.color).shadow(color: .black.opacity(0.4), radius: 35, y: 30) }
        .overlay {
            Dots(cell: 7, strength: 0.22).mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .clear, location: 0.7)], startPoint: .top, endPoint: .bottom))
        }
        .taped(1, t).rotationEffect(.degrees(-1.4)).any()
    }

    // MARK: Pages

    /// The first covers of Home as one wall: what you played last, then what YouTube made for you.
    private func homeWall(_ c: HomeContent, _ w: CGFloat) -> [PageRow] {
        let W = w - 56, n = wallColumns(W, 310), lead = c.lead
        var seen = Set([lead?.title ?? ""]), items: [MediaItem] = []
        for i in (c.first?.items ?? []) + (c.again?.items ?? []) where seen.insert(i.title).inserted { items.append(i) }
        let one = lead == nil ? 0 : 1, count = min(items.count + one, 12)
        items = Array(items.prefix(max(n, count / n * n) - one))
        let cells = (lead == nil ? [] : [WallCell(id: "lead", item: nil)]) + items.map { WallCell(id: $0.id, item: $0) }
        guard !cells.isEmpty else { return [] }
        return [headRow("On your wall", "", w), PageRow("wall", 1100, gap: 54) {
            Columns(items: cells, n: n, gap: 20, rowGap: 22, W: W) { cell, k, p in
                if let i = cell.item { WallPoster(item: i, k: k, p: p, t: self.t) } else if let lead { self.topPoster(lead, caption: lead.sub, k: k, p: p) }
            }.padding(.horizontal, 28)
        }]
    }
    private struct WallCell: Identifiable { let id: String, item: MediaItem? }

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        homeWall(c, w) + running(c.quick, w, lean: -0.4) + part(c.moods, w, gap: 58) { self.moods($0, $1) } + rest(c.sections, w)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, hh = clamp(260, h * 0.4, 380)
        var rows = [PageRow("head", 74, gap: 8) { self.head("Explore", "", w) { if w > 720 { ExploreTabs(t: self.t) } } }]
        if let lead = c.lead {
            rows.append(PageRow("lead", hh, gap: 52) {
                FullColour(lead.url) { cover in
                    self.billboard(lead, W, hh, self.t.calm(cover, 0.06), words: W * 0.46, big: min(140, hh * 0.38), lean: -0.4) {
                        // The cover, cut in four strips that slipped a little.
                        ForEach(0..<4, id: \.self) { k in
                            let y = CGFloat(k) * hh / 4
                            Cover(lead.url, W * 0.5).offset(y: -(W * 0.12 + y)).frame(width: W * 0.5, height: hh / 4 - 6, alignment: .top).clipped()
                                .at(W * 0.5 - [-20, 24, -6, 30][k], y)
                        }.frame(width: W, height: hh, alignment: .topLeading)
                    }
                }.padding(.horizontal, 28)
            })
        }
        return rows + part(rest(of: c.new, without: c.lead), w) { self.wall($0, $1, 280, from: 1) } + running(c.charts, w, lean: -0.4) + part(c.moods, w) { self.moods($0, $1) } + rest(c.sections, w)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, hh = clamp(180, h * 0.26, 240), many = W > 1100 ? 5 : 3, covers = Array(c.covers.prefix(many)), cw = hh * 0.62
        var lists = c.playlists
        lists?.title = ""
        return [PageRow("head", 74, gap: 8) {
            self.head("Library", "", w) {
                c.tabs.fixedSize()
                if w > 1300 || w < 1090 && w > 860 { Pill(title: "New playlist", icon: "plus", fill: self.t.ink, text: self.t.page.color, small: true, action: c.newPlaylist) } else {
                    RoundButton(icon: "plus", label: "New playlist", fill: self.t.soft, action: c.newPlaylist)
                }
            }
        }, PageRow("liked", hh, gap: 40) {
            self.billboard(c.liked, W, hh, self.t.deep, words: W - (cw + 6) * CGFloat(many) - 50, big: min(100, hh * 0.4), lean: 0.3, small: false) {
                HStack(spacing: 6) { ForEach(covers.indices, id: \.self) { Cover(covers[$0], cw, hh) } }.frame(width: W, height: hh, alignment: .trailing)
            }.padding(.horizontal, 28)
        }] + part(lists, w) { self.wall($0, $1, 235, from: 2) } + part(c.artists, w, gap: 58) { self.wall($0, $1, 235, from: 5) } + running(c.uploads, w, lean: -0.3, ranked: false, most: 6)
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        // "Album by Glass Animals": the kind names the page, the rest goes under the poster.
        let kind = c.top.small.components(separatedBy: " by ").first ?? c.top.small
        return [headRow(kind, w > 800 ? c.top.sub : "", w, top: c.top), PageRow("top", 700, gap: 56) {
            self.pair(w, h, title: "The line-up") { p in self.topPoster(c.top, caption: c.top.small.replacingOccurrences(of: " by ", with: ", "), k: 8, p: p) } inner: { iw in
                Columns(items: c.tracks, n: iw > 620 ? 2 : 1, gap: 9, down: true, W: iw) { g, k, _ in
                    SongStrip(item: g, k: k, n: 16, lean: stripLeans[k % 8], list: c.tracks, h: 54, big: 23, cover: c.top.url, t: self.t) { on in
                        Text("\(k + 1)").font(self.look.theme.poster(27)).foregroundStyle(self.t.white).frame(width: 50, height: 54).background(on ? Color.ink : .black.opacity(0.3))
                    }
                }
            }
        }] + rest(Array(c.sections.prefix(1)), w, 250, from: 1) + rest(Array(c.sections.dropFirst()), w, 235, from: 4)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, hh = clamp(300, h * 0.56, 540), red = t.calm(NSColor(hex: "#E4241F"), 0.06), iw = min(W * 0.66, hh * 1.5)
        return [headRow("Artist", c.top.small == "Artist" ? "" : c.top.small, w, top: c.top), PageRow("top", hh, gap: 50) {
            Board(w: W, h: hh) {
                Rectangle().fill(red.color).shadow(color: .black.opacity(0.32), radius: 16, y: 14)
                Ink(url: c.top.url, contrast: 1.35, focus: 0.22, grey: true).opacity(self.t.dark ? 0.55 : 1).fadesIn(from: 0, to: 0.3).at(W - iw, 0, w: iw, h: hh)
                FitText(text: c.top.title, size: min(220, hh * 0.4), lines: 2, colour: self.t.white).at(26, 0, w: W * 0.56, h: hh - 22, .bottomLeading)
            }.taped(0.5, self.t).rotationEffect(.degrees(-0.5)).padding(.horizontal, 28)
        }] + running(c.songs, w, lean: 0.3, gap: 56) + part(c.albums, w) { self.wall($0, $1, 250, from: 1) } + rest(c.sections, w, 235, from: 4)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        var rows = [PageRow("field", 78, gap: 8) { c.field }]
        if let top = c.top, let songs = c.songs, !songs.items.isEmpty {
            rows.append(PageRow("top", 640, gap: 52) {
                self.pair(w, h, title: songs.title) { p in self.topPoster(top, item: c.topItem, caption: top.sub, k: 7, p: p) } inner: { iw in
                    VStack(spacing: 0) { ForEach(Array(songs.items.prefix(8).enumerated()), id: \.element.id) { k, g in PlayedSong(item: g, list: songs.items, ruled: k > 0, t: self.t).frame(width: iw) } }
                }
            })
        } else {
            if let top = c.top { rows.append(PageRow("top", 330, gap: 52) { self.top(top, w, h) }) }
            rows += running(c.songs, w, lean: 0.35, ranked: false)
        }
        return rows + rest(c.sections, w, 280, from: 0)
    }

    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, wide = w > 1000, nw: CGFloat = wide ? 251 : 172, gap: CGFloat = wide ? 15 : 30
        return VStack(alignment: .leading, spacing: 8) {
            head("Settings", "", w) {}
            HStack(alignment: .top, spacing: gap) {
                VStack(spacing: 9) { ForEach(c.parts) { p in self.settingsButton(p, c, wide) } }.frame(width: nw)
                sheet(max(260, W - nw - gap), radius: 16) {
                    VStack(alignment: .leading, spacing: 1) { FitText(text: c.chosen.rawValue, size: 58, colour: paperInk); c.controls.frame(maxWidth: .infinity, alignment: .leading) }
                }
            }.padding(.horizontal, 28)
        }.padding(.bottom, 28).any()
    }

    /// One part of Settings, on a slip of paper.
    private func settingsButton(_ p: SettingsView.Section, _ c: SettingsContent, _ wide: Bool) -> some View {
        let on = p == c.chosen
        return Button { c.choose(p) } label: {
            HStack(spacing: 12) { Icon(p.rawValue, 22); Text(wide ? p.rawValue : p.short).font(self.look.theme.poster(wide ? 23 : 20)).tracking(-0.23).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 0) }
                .padding(.horizontal, 15).frame(height: 50).foregroundStyle(on ? self.t.on(self.t.bright) : self.paperInk)
                .background { RoundedRectangle(cornerRadius: 12).fill(on ? self.t.bright.color : self.paper(self.t)).shadow(color: .black.opacity(0.18), radius: 5, y: 4) }
                .contentShape(Rectangle())
        }.buttonStyle(Lively()).accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: The full-screen player

    /// The whole wall is one poster: the photo printed in one ink, the title as large as it goes, the buttons on a taped sheet.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        FullColour(c.item.thumbnail) { self.wallPoster(c, self.t.calm($0, 0.075), w, h) }.any()
    }

    private func wallPoster(_ c: NowContent, _ colour: NSColor, _ w: CGFloat, _ h: CGFloat) -> some View {
        let m = clamp(22, w * 0.024, 38), cw = min(w - 2 * m - 60, 860), bh = BigBoard.height(cw - 60), sheetH = bh + 46, y = h - sheetH - 26
        let pH = h - 70 - max(44, sheetH * 0.42), pW = w - 2 * m, ns = min(170, (w - cw - 2 * m - 90) / 2)
        let next = w > 1240 ? Array(c.next.prefix(2)) : []
        return Board(w: w, h: h) {
            self.bigPoster(c, pW, pH, colour, words: y - 84, title: min(330, (y - 150) * 0.44, pW * 0.2), small: clamp(20, h * 0.034, 34)).at(m, 70)
            self.sheet(cw, lean: 0.35, top: 24, side: 30, bottom: 20) { BigBoard(W: cw - 60, fill: self.paperInk, sign: self.paper(self.t), t: self.t, glass: false) }.at(m + 30, y)
            ForEach(Array(next.enumerated()), id: \.element.id) { j, n in
                self.snapshot(n, ns, j == 0 ? "Up next" : "Then", lean: j == 0 ? -2.2 : 2.4).at(w - m - 24 - CGFloat(2 - j) * (ns + 14), h - ns * 1.42 - 16)
            }
            PlayerTop(w: w)
        }.paint(t.ink)
    }

    /// The poster of the song that plays.
    private func bigPoster(_ c: NowContent, _ pW: CGFloat, _ pH: CGFloat, _ colour: NSColor, words: CGFloat, title: CGFloat, small: CGFloat) -> some View {
        let iw = min(pW * 0.74, pH * 1.5), text = t.on(colour), from = [c.item.artistLine, c.item.album?.name ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        return Board(w: pW, h: pH) {
            Rectangle().fill(colour.color).shadow(color: .black.opacity(0.36), radius: 25, y: 22)
            Ink(url: c.url, contrast: 1.55, light: 1.06, focus: 0.38, onOwn: true).opacity(self.t.dark ? 0.85 : 1)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.2), location: 0.16), .init(color: .black, location: 0.52)], startPoint: .leading, endPoint: .trailing))
                .at(pW - iw, 0, w: iw, h: pH)
            Dots(cell: 6, strength: 0.34).fadesIn(from: 0.3, to: 1)
            self.t.bright.color.frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text("Now playing").letters(16, .bold)
                FitText(text: c.item.title, size: title, lines: 2, colour: text).padding(.vertical, 8).padding(.leading, -6)
                self.tag(from, small, side: 14, top: 5, bottom: 8)
            }.at(46, 0, w: pW * 0.62, h: words, .leading)
        }.paint(text).taped(0.4, t).rotationEffect(.degrees(-0.4))
    }

    /// A name on a slip in the bright colour.
    private func tag(_ text: String, _ size: CGFloat, side: CGFloat = 10, top: CGFloat = 3, bottom: CGFloat = 5) -> some View {
        FitText(text: text, size: size, colour: t.on(t.bright), lineHeight: 0.92).padding(.vertical, -size * 0.08)
            .padding(.horizontal, side).padding(.top, top).padding(.bottom, bottom).background(t.bright.color)
    }

    /// A small photo of one of the next songs.
    private func snapshot(_ n: MediaItem, _ s: CGFloat, _ words: String, lean: Double) -> some View {
        QueueButton(item: n) {
            VStack(alignment: .leading, spacing: 0) {
                Cover(n.thumbnail, s - 20)
                Text(words).letters(13).padding(.top, 9)
                FitText(text: n.title, size: 15, letters: .plain(.bold), colour: self.paperInk)
            }
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 12).frame(width: s, alignment: .leading).paint(self.paperInk)
            .background { Rectangle().fill(self.paper(self.t)).shadow(color: .black.opacity(0.34), radius: 13, y: 12) }.taped(0.7, self.t)
        }.rotationEffect(.degrees(lean))
    }

    /// The words are a poster on the wall. What has been sung is marked with a wide marker.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, side = w > 860, pw = side ? clamp(210, min(w * 0.29, H * 0.62), 500) : 0, W = w - 56 - (side ? pw + 44 : 0)
        let z = min(210, H * 0.21, (W - 56) * 0.155), small = clamp(20, h * 0.044, 42), before = H > 470 ? 2 : 1, after = H > 600 ? 3 : H > 400 ? 2 : 1
        return Board(w: w, h: h) {
            if side {
                VStack(alignment: .leading, spacing: 14) { PosterArt(title: c.item.title, url: c.url, k: 1, p: pw, t: self.t); Caption(text: "Playing, " + c.item.artistLine, t: self.t) }
                    .at(w - 28 - pw, 72 + (H - pw - 34) / 2, w: pw)
            }
            self.sheet(W, lean: -0.35) {
                LyricsOr {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach((-before)..<0, id: \.self) { LyricText(d: $0, size: small, lines: 1).opacity(0.62).padding(.vertical, small * 0.24) }
                        MarkedLyric(size: z, W: W - 56, t: self.t).padding(.vertical, small * 0.4 + z * 0.08).offset(y: -z * 0.055)
                        ForEach(1..<(after + 1), id: \.self) { LyricText(d: $0, size: small, lines: 1).opacity(0.9).padding(.vertical, small * 0.24) }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }.frame(height: H - 52).clipped()
            }.at(28, 72)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// The wall for tonight: the next song is the big poster, the ones after it hang beside it in order.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, side = w > 860 && !c.next.isEmpty, pw = side ? min(w * 0.3, H - 164, 480) : 0, x = side ? 72 + pw : 28, W = w - 28 - x
        let (n, p) = wallForQueue(W, H), y: CGFloat = 128, others = Array(c.next.dropFirst(side ? 1 : 0))
        return Board(w: w, h: h) {
            TonightHead(W: w - 56, t: self.t).at(28, 68)
            if side, let q = c.next.first {
                VStack(alignment: .leading, spacing: 16) {
                    self.queuePoster(q, 0, number: 1, pw)
                    NextButtons(item: q, fill: self.t.ink, text: self.t.page.color, fill2: self.t.soft, text2: self.t.ink)
                }.at(28, y + max(0, (H - 58 - pw - 110) / 2))
            }
            QueueScroll(x: x, y: y, W: W, h: h) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(p), spacing: 24), count: n), alignment: .leading, spacing: 30) {
                    ForEach(Array(others.enumerated()), id: \.element.id) { k, g in self.queuePoster(g, [6, 2, 3, 4, 0, 2, 3][k % 7], number: k + (side ? 2 : 1), p) }
                }.padding(.top, 8)
            }
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// The number of columns that shows the most poster, and how wide each is.
    private func wallForQueue(_ W: CGFloat, _ H: CGFloat) -> (Int, CGFloat) {
        var best = (3, max(60, columnWidth(W, 3, 24))), most: CGFloat = 0
        for n in 3...7 {
            let p = columnWidth(W, n, 24), rows = ((H - 38) / (p + 70)).rounded(.down), use = p < 150 ? 0 : min(rows * CGFloat(n), 14) * p * p
            if use > most { best = (n, p); most = use }
        }
        return best
    }

    /// A song of the queue: its poster, its number, who made it, how long it is.
    private func queuePoster(_ g: MediaItem, _ k: Int, number: Int, _ p: CGFloat) -> some View {
        QueueButton(item: g) {
            VStack(alignment: .leading, spacing: 13) {
                PosterArt(title: g.title, url: g.thumbnail, k: k, p: p, t: self.t, wraps: true)
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Poster("\(number)", 21)
                    Text(g.artistLine).letters(14, .semibold).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Length(item: g)
                }
            }.frame(width: p)
        }
    }

    // MARK: The small players

    /// The cover printed in one ink on its own colour.
    private func print(_ c: NowContent, _ w: CGFloat, _ h: CGFloat, focus: CGFloat = 0.5) -> some View {
        Ink(url: c.url, contrast: 1.55, light: 1.06, focus: focus, onOwn: true).opacity(t.dark ? 0.85 : 1).frame(width: w, height: h)
    }

    /// The colour the cover is printed on, and the paler (or deeper) one behind the buttons.
    private func small<V: View>(_ c: NowContent, @ViewBuilder _ content: @escaping (Color, Color) -> V) -> some View {
        FullColour(c.item.thumbnail) { content(self.t.calm($0, 0.075).color, self.t.paleBody($0).color) }
    }

    override func tall(_ c: NowContent) -> AnyView {
        small(c) { colour, pale in Board(w: 296, h: 446) {
            colour
            self.print(c, 296, 280, focus: 0.4).mask(LinearGradient(stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            VStack(alignment: .leading, spacing: 4) { FitText(text: c.item.title, size: 62, colour: self.t.white).padding(.leading, -2); self.tag(c.item.artistLine, 20) }.at(18, 190, w: 260)
            VStack(spacing: 14) { TimeLine(h: 6, faint: 0.24); Trio(s: 50, fill: self.t.ink, sign: pale, more: true).padding(.horizontal, 7) }
                .padding(.horizontal, 16).padding(.top, 15).frame(width: 272, height: 114, alignment: .top).background(pale).paint(self.t.ink).at(12, 318)
        }.paint(self.t.white)}.taped(1, t).rotationEffect(.degrees(-1.4)).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        small(c) { colour, pale in Board(w: 384, h: 96) {
            pale
            self.print(c, 104, 96).background(colour)
            VStack(alignment: .leading, spacing: 1) {
                FitText(text: c.item.title, size: 31, colour: self.t.ink)
                self.tag(c.item.artistLine, 14).padding(.bottom, 7)
                TimeLine(h: 5, faint: 0.24)
            }.at(118, 14, w: 126)
            Trio(s: 44, fill: self.t.ink, sign: pale, gap: 2).at(252, 26)
        }.paint(self.t.ink)}.taped(-0.5, t).rotationEffect(.degrees(0.8)).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        small(c) { colour, _ in Board(w: 340, h: 172) {
            colour
            self.print(c, 265, 172, focus: 0.38).fadesIn(from: 0, to: 0.6).at(75, 0)
            VStack(alignment: .leading, spacing: 4) { FitText(text: c.item.title, size: 58, lines: 2, colour: self.t.white).padding(.leading, -2); self.tag(c.item.artistLine, 19) }.at(18, 0, w: 250, h: 172, .leading)
        }.paint(self.t.white).clipped() }.any()
    }

    override func land(_ c: NowContent) -> AnyView {
        small(c) { colour, pale in Board(w: 640, h: 310) {
            pale
            self.print(c, 290, 310).background(colour)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 74, lines: 2, colour: self.t.ink).padding(.leading, -3)
                self.tag(c.item.artistLine, 22).padding(.top, 4).padding(.bottom, 20)
                TimeLine(h: 7, faint: 0.24)
                Trio(s: 56, fill: self.t.ink, sign: pale, gap: 14).padding(.top, 14).frame(maxWidth: .infinity)
            }.at(322, 0, w: 290, h: 310, .leading)
        }.paint(self.t.ink)}.taped(0.6, t).rotationEffect(.degrees(-0.8)).any()
    }
}

// MARK: - Paper and tape

@MainActor private func flyerPaper(_ t: Tones) -> Color { NSColor(hex: t.dark ? "#2A2427" : "#F8F1E6").color }
@MainActor private func flyerInk(_ t: Tones) -> Color { t.dark ? NSColor(hex: "#E6E1E3").color : .ink }

/// A strip of tape over the top edge of a sheet. `lean` is how far the sheet leans.
private struct Tape: View {
    let lean: Double
    let dark: Bool
    var body: some View {
        GeometryReader { g in
            Rectangle().fill(Color(red: 1, green: 244 / 255, blue: 222 / 255).opacity(dark ? 0.22 : 0.8)).frame(width: g.size.width * 0.3, height: 22)
                .shadow(color: .black.opacity(0.14), radius: 1.5, y: 1).rotationEffect(.degrees(-lean * 2.4)).position(x: g.size.width / 2, y: 1)
        }.allowsHitTesting(false)
    }
}

private extension View {
    func taped(_ lean: Double, _ t: Tones) -> some View { overlay { Tape(lean: lean, dark: t.dark) } }
    /// Clear at `from`, whole at `to`, from left to right.
    func fadesIn(from: CGFloat, to: CGFloat) -> some View {
        mask(LinearGradient(stops: [.init(color: .clear, location: from), .init(color: .black, location: to)], startPoint: .leading, endPoint: .trailing))
    }
}

/// The dots of a cheap print.
private struct Dots: View {
    let cell: CGFloat, strength: Double
    var body: some View { Image(nsImage: Self.dot(cell)).resizable(resizingMode: .tile).opacity(strength).allowsHitTesting(false) }
    private static func dot(_ cell: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: cell, height: cell), flipped: false) { box in
            NSColor.black.setFill(); NSBezierPath(ovalIn: NSRect(x: box.midX - 1.3, y: box.midY - 1.3, width: 2.6, height: 2.6)).fill(); return true
        }
    }
}

// MARK: - Printing in one ink

/// Gives its content the main colour of a cover at full strength, also in dark mode. The theme calms it itself.
private struct FullColour<Content: View>: View {
    let url: URL?
    let content: (NSColor) -> Content
    init(_ url: URL?, @ViewBuilder content: @escaping (NSColor) -> Content) { self.url = url; self.content = content }
    var body: some View { WithCoverColour(url: url) { content(CoverColours.resolved($0, dark: false)) } }
}


/// A cover printed in black ink: put it on a colour and only the dark parts of the picture show.
private struct Ink: View {
    let url: URL?
    var contrast: CGFloat = 1.5, light: CGFloat = 1
    /// Which part shows when the box isn't square: 0 the top, 1 the bottom.
    var focus: CGFloat = 0.5
    /// The plain grey picture instead.
    var grey = false
    /// It lies on the cover's own colour. A nearly black cover is then printed in white ink: black on black shows nothing.
    var onOwn = false
    @State private var picture: CGImage?
    var body: some View {
        GeometryReader { g in
            if let picture {
                let side = max(g.size.width, g.size.height)
                Image(decorative: picture, scale: 1).resizable().interpolation(.high).frame(width: side, height: side)
                    .offset(x: (g.size.width - side) / 2, y: (g.size.height - side) * focus)
            }
        }
        .clipped().allowsHitTesting(false)
        .task(id: "\(url?.absoluteString ?? "")|\(grey)") { if let url { picture = await ImageLoader.shared.inked(url, contrast: contrast, light: light, grey: grey, onOwn: onOwn) } }
    }
}

private extension ImageLoader {
    /// The light and dark of a cover as black ink on nothing (or as a plain grey picture). Made once, then kept.
    func inked(_ url: URL, contrast: CGFloat, light: CGFloat, grey: Bool, onOwn: Bool) async -> CGImage? {
        let key = "ink|\(contrast)|\(light)|\(grey)|\(onOwn)|\(url.absoluteString)" as NSString
        if let hit = Self.sharedCache.object(forKey: key)?.image { return hit }
        guard let img = await cgImage(for: Thumbs.sized(url, px: 900), maxPixel: 900) else { return nil }
        let out = await Task.detached(priority: .utility) { () -> CGImage? in
            let w = img.width, h = img.height
            guard let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            g.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            guard let px = g.data?.bindMemory(to: UInt8.self, capacity: w * h * 4) else { return nil }
            func shade(_ i: Int) -> CGFloat { (0.2126 * CGFloat(px[i]) + 0.7152 * CGFloat(px[i + 1]) + 0.0722 * CGFloat(px[i + 2])) / 255 }
            let some = stride(from: 0, to: w * h * 4, by: 4 * 97), average = some.reduce(0) { $0 + shade($1) } / CGFloat(max(1, w * h / 97))
            let white = onOwn && average < 0.2
            for i in stride(from: 0, to: w * h * 4, by: 4) {
                if white {
                    let v = UInt8(min(1, pow(shade(i), 0.8) * 1.15) * 235)
                    px[i] = v; px[i + 1] = v; px[i + 2] = v; px[i + 3] = v
                    continue
                }
                let v = UInt8(max(0, min(1, ((shade(i) - 0.5) * contrast + 0.5) * light)) * 255)
                px[i] = grey ? v : 0; px[i + 1] = grey ? v : 0; px[i + 2] = grey ? v : 0; px[i + 3] = grey ? 255 : 255 - v
            }
            return g.makeImage().map(ImageLoader.screenReady)
        }.value
        if let out { Self.sharedCache.setObject(CGImageBox(out), forKey: key, cost: out.bytesPerRow * out.height) }
        return out
    }
}

// MARK: - Posters

/// The line under a poster.
private struct Caption: View {
    let text: String
    let t: Tones
    var body: some View { Text(text).letters(13.5, .semibold).lineLimit(1).foregroundStyle(t.dim) }
}

/// A poster on the wall for an album, playlist or artist. Under the pointer it comes forward and can be played.
private struct WallPoster: View {
    let item: MediaItem
    let k: Int, p: CGFloat
    let t: Tones
    var url: URL? = nil
    var caption: String? = nil
    @State private var hover = false
    var body: some View {
        ItemButton(item: item) { _ in
            VStack(alignment: .leading, spacing: 14) {
                PosterArt(title: item.title, url: url ?? item.thumbnail, k: k, p: p, t: t, hover: hover)
                Caption(text: caption ?? words, t: t)
            }
        }
        .overlay(alignment: .topTrailing) { if hover { play } }
        .onHover { h in if !(h && ScrollActivity.isScrolling) { withAnimation(.easeOut(duration: 0.16)) { hover = h } } }
    }
    private var words: String { item.kind == .artist ? "Artist" : [item.kindName, item.maker].filter { !$0.isEmpty }.joined(separator: ", ") }
    private var play: some View {
        let s = 50 * p / 290
        return Button { PlayerController.shared.play(item) } label: {
            Icon("play", s * 0.46).foregroundStyle(Color.ink).frame(width: s, height: s).background(t.whiteFill, in: Circle()).contentShape(Circle()).shadow(color: .black.opacity(0.28), radius: 9, y: 6)
        }.buttonStyle(Lively(grows: 1.06)).accessibilityLabel("Play \(item.title)").padding(.trailing, 14).padding(.top, p - 19 - s)
    }
}

/// The poster itself: one of eight layouts around the cover, with the title at the foot.
private struct PosterArt: View {
    let title: String
    let url: URL?
    let k: Int, p: CGFloat
    let t: Tones
    var hover = false
    /// Long titles take more lines instead of rolling.
    var wraps = false
    @Environment(\.look) private var look

    private var u: CGFloat { p / 290 }
    private var layout: Int { [0, 3, 6, 1, 2, 4, 5, 7, 3, 6, 0, 2][k % 12] }
    private var night: NSColor { NSColor(hex: t.dark ? "#241E21" : "#17131A") }

    var body: some View {
        FullColour(url) { cover in
            let colour = paper(cover), lean = leans[k % 6]
            Board(w: p, h: p) {
                colour.color
                art
                words(t.on(colour), room: p - (hover ? 92 : 30) * u)
                    .at(16 * u, 0, w: p - (hover ? 92 : 30) * u, h: p - 8 * u, .bottomLeading)
            }
            .clipped()
            .background { Rectangle().fill(colour.color).shadow(color: .black.opacity(0.32), radius: hover ? 20 : 10, y: hover ? 20 : 9) }
            .overlay { if !hover { Tape(lean: lean, dark: t.dark) } }
            .rotationEffect(.degrees(hover ? 0 : lean)).scaleEffect(hover ? 1.02 : 1).offset(y: hover ? -5 : 0)
        }
    }

    /// The title: whole on one line where it can be, on two lines on a small poster. Long ones roll.
    private func words(_ colour: Color, room: CGFloat) -> some View {
        let z = [62, 96, 84, 66, 58, 110, 64, 74][layout] * u, font = look.theme.posterNS(100)
        let one = NSAttributedString(string: title, attributes: [.font: font, .kern: -2.5]).size().width / 100
        // Only some layouts leave space for a second line.
        let space = layout == 4 ? p < 300 : p < 230 && [2, 6, 7].contains(layout), small: CGFloat = layout == 4 ? 40 : 46
        let two = one * z > room / 0.88 && space, rolls = one * z > room / 0.88 && title.count > TextFit.setLength
        if wraps { return FitText(text: title, size: z, lines: 2, colour: colour, lyric: true) }
        // Under the six small covers, two lines only fit when they stay small.
        let most = layout == 4 ? max(small, 42 * u) : z
        if two { return FitText(text: title, size: min(z, most, max(small, room / one / 0.88 + 1)), lines: 2, colour: colour) }
        return FitText(text: title, size: rolls ? z * 0.8 : z, colour: colour)
    }

    /// The colour of the paper.
    private func paper(_ cover: NSColor) -> NSColor {
        switch layout {
        case 0: return t.calm(t.dark ? t.bright.mixed(with: cover, 0.7) : t.bright, 0.06)
        case 1: return t.dark ? t.calm(cover, 0.06) : NSColor(hex: "#FFD23F")
        case 3: return night
        case 4: return t.calm(NSColor(hex: "#F3E9EC"))
        case 5: return t.calm(NSColor(hex: "#E4241F"), 0.06)
        case 7: return t.dark ? t.calm(cover, 0.06) : NSColor(hex: "#FF7A3D")
        default: return t.calm(cover, 0.06)
        }
    }

    /// What is printed on it.
    @ViewBuilder private var art: some View {
        switch layout {
        case 0: Cover(url, 225 * u, radius: 112.5 * u).at(p - 191 * u, -56 * u)
        case 1: Cover(url, 215 * u).clipShape(Cut(points: [(0, 0), (1, 0), (1, 1)])).at(p - 215 * u, 0)
        case 2: ForEach(0..<3, id: \.self) { slipped($0) }
        case 3: rings
        case 4: ForEach(0..<6, id: \.self) { i in Cover(url, 82 * u).at((16 + CGFloat(i % 3) * 88) * u, (16 + CGFloat(i / 3) * 88) * u) }
        case 5: Ink(url: url, contrast: 1.3)
        case 6: Cover(url, p, p * 0.56, focus: 0.3)
        default: Cover(url, p).clipShape(Cut(points: [(0, 0), (1, 0), (1, 0.22), (0, 0.58)]))
        }
    }

    /// One of three strips of the cover, moved a little sideways.
    private func slipped(_ i: Int) -> some View {
        let y = CGFloat(i) * 54
        return Cover(url, p).offset(y: -(60 + y) * u).frame(width: p, height: 49 * u, alignment: .top).clipped().at([-12, 18, -6][i] * u, y * u)
    }

    /// The cover as the middle of a target.
    @ViewBuilder private var rings: some View {
        Rings(band: 16 * u).fill(t.bright.color, style: FillStyle(eoFill: true)).at(-35 * u, -70 * u, w: 360 * u, h: 360 * u)
        Cover(url, 120 * u, radius: 60 * u).at(85 * u, 50 * u)
        night.color.at(0, p * 0.64, w: p, h: p * 0.36)
    }
}

/// Rings of the same width, one inside the other.
private struct Rings: Shape {
    let band: CGFloat
    func path(in r: CGRect) -> Path {
        var path = Path()
        for n in 1...11 { let d = band * CGFloat(n); path.addEllipse(in: CGRect(x: r.midX - d, y: r.midY - d, width: 2 * d, height: 2 * d)) }
        return path
    }
}

/// A picture cut along straight lines. The points are parts of its width and height.
private struct Cut: Shape {
    let points: [(CGFloat, CGFloat)]
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: r.minX + $0.0 * r.width, y: r.minY + $0.1 * r.height) })
        path.closeSubpath()
        return path
    }
}

// MARK: - Songs and moods

/// A strip of a cheap poster: the cover in one ink on its own colour, with a song on it.
private struct SongStrip<Lead: View>: View {
    let item: MediaItem
    /// Song k of n: which strip of the cover it shows.
    let k: Int, n: Int, lean: Double
    let list: [MediaItem]
    var playlist: PlaylistContext? = nil
    let h: CGFloat
    /// Big letters at this size, or a plain title.
    var big: CGFloat? = nil
    var sub: String? = nil
    /// The cover of the album, when the song has none of its own.
    var cover: URL? = nil
    let t: Tones
    @ViewBuilder let lead: (Bool) -> Lead

    var body: some View {
        let url = cover ?? item.thumbnail
        ItemButton(item: item, list: list, playlist: playlist) { on in
            FullColour(url) { colour in
                let back = on ? t.bright : t.calm(colour, 0.05), text = t.on(back)
                HStack(spacing: 14) {
                    lead(on)
                    VStack(alignment: .leading, spacing: 1) {
                        if let big { FitText(text: item.title, size: big, colour: text, tracking: -0.015) } else { FitText(text: item.title, size: 15, letters: .plain(.bold), colour: text) }
                        if let sub { Text(sub).letters(13).lineLimit(1) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if on { Bars() }
                    Length(item: item)
                }
                .padding(.trailing, 18).frame(height: h).paint(text)
                .background {
                    Rectangle().fill(back.color).shadow(color: .black.opacity(0.2), radius: 4.5, y: 4)
                    if !on { Ink(url: url, focus: CGFloat(k) / CGFloat(max(1, n - 1))).opacity(0.75).fadesIn(from: 0.2, to: 0.85) }
                }
            }
        }.rotationEffect(.degrees(lean))
    }
}

/// A song of an artist with how often it was played and a like button.
private struct PlayedSong: View {
    let item: MediaItem
    let list: [MediaItem]
    let ruled: Bool
    let t: Tones
    @Environment(\.paint) private var paint
    @ObservedObject private var likes = LikeStore.shared
    var body: some View {
        HStack(spacing: 14) {
            ItemButton(item: item, list: list) { on in
                HStack(spacing: 14) {
                    Cover(item.thumbnail, 48).overlay { if on { Bars().padding(8).background(.black.opacity(0.5), in: Circle()).foregroundStyle(.white) } }
                    VStack(alignment: .leading, spacing: 2) {
                        FitText(text: item.title, size: 16, letters: .plain(.bold), colour: paint)
                        Text(item.artistLine).letters(13).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let id = item.videoId {
                let on = likes.liked.contains(id)
                RoundButton(icon: "like", label: on ? "Remove like" : "Like", fill: on ? t.pill.color : paint.opacity(0.11), size: 38) { PlayerController.shared.setLike(on ? .indifferent : .like, for: id) }
                    .foregroundStyle(on ? Color.ink : paint)
            }
            Length(item: item).frame(minWidth: 34, alignment: .trailing)
        }
        .frame(height: 66).overlay(alignment: .top) { if ruled { Rectangle().fill(paint.opacity(0.18)).frame(height: 1) } }
    }
}

/// A mood as a flyer with tear-off strips along the bottom; one is already gone.
private struct TearOff: View {
    let item: MediaItem
    let k: Int, p: CGFloat
    let t: Tones
    var body: some View {
        let c = Moods.colour(item.title, tile: item.tileColor, t), text = t.on(c), H = p * 0.98
        ItemButton(item: item) { _ in
            VStack(spacing: 0) {
                FitText(text: item.title, size: p * 0.24, colour: text).padding(p * 0.08).frame(width: p, height: H * 0.67, alignment: .bottomLeading)
                    .overlay(alignment: .topLeading) { if let i = Moods.icon(item.title) { Icon(i, p * 0.16).padding(.leading, p * 0.08).padding(.top, p * 0.09) } }
                    .background { MoodPicture(title: item.title, colour: c) }
                HStack(spacing: 0) { ForEach(0..<7, id: \.self) { i in strip(H * 0.33, c, text, gone: i == (k * 3 + 2) % 7) } }
            }
            .paint(text).compositingGroup().shadow(color: .black.opacity(0.24), radius: 5, y: 7)
            .taped(leans[k % 6], t).rotationEffect(.degrees(leans[(k + 2) % 6]))
        }
    }

    private func strip(_ h: CGFloat, _ c: NSColor, _ text: Color, gone: Bool) -> some View {
        let line = StrokeStyle(lineWidth: 1, dash: [3, 2]), faint = t.carriesWhite(c) ? Color.white.opacity(0.5) : Color.ink.opacity(0.45)
        return Rectangle().fill(gone ? .clear : c.color).frame(width: p / 7, height: h).overlay {
            if !gone {
                Text(item.title).letters(max(11, p * 0.062), .semibold).lineLimit(1).minimumScaleFactor(0.5).frame(width: h - 4).rotationEffect(.degrees(90)).fixedSize()
                Edges().stroke(faint, style: line)
            }
        }
    }

    /// The left and the top edge, where the strip tears off.
    private struct Edges: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0.5, y: r.maxY)); $0.addLine(to: CGPoint(x: 0.5, y: 0.5)); $0.addLine(to: CGPoint(x: r.maxX, y: 0.5)) }
        }
    }
}

// MARK: - Lyrics and Up next

/// The line being sung, with a marker over the words already sung.
private struct MarkedLyric: View {
    let size: CGFloat, W: CGFloat
    let t: Tones
    @Environment(\.look) private var look
    @ObservedObject private var feed = LyricFeed.shared

    var body: some View {
        if let line = feed.line(0) {
            let fit = TextFit.make(line.text, size: size, width: W * 0.96, lines: 2, lyric: true, measure: width)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(fit.lines.indices, id: \.self) { n in
                    let before = fit.lines.prefix(n).reduce(0) { $0 + $1.count + 1 }
                    row(fit.lines[n], fit.size, sung: max(0, min(fit.lines[n].count, feed.sung - before)))
                }
            }
            .contentShape(Rectangle()).onTapGesture { feed.jump(0) }.accessibilityElement(children: .ignore).accessibilityLabel(line.text)
        }
    }

    /// One line of text. The marker starts below the top of the letters, so it never covers the tails of the line above.
    private func row(_ text: String, _ z: CGFloat, sung: Int) -> some View {
        let font = look.theme.posterNS(100), up = font.ascender / 100, down = -font.descender / 100, whole = up + down + 0.12
        let top = (1.04 - up - down) / 2 - 0.02 + 0.21 * whole
        return Text(text).font(look.theme.poster(z)).tracking(-0.025 * z).lineLimit(1).fixedSize().frame(height: z * 1.04)
            .background(alignment: .topLeading) {
                if sung > 0 {
                    RoundedRectangle(cornerRadius: z * 0.06).fill(t.bright.color)
                        .frame(width: (width(String(text.prefix(sung))) + 0.28) * z, height: whole * 0.79 * z).offset(x: -0.14 * z, y: top * z)
                }
            }.padding(.leading, 0.14 * z)
    }

    /// The width of a text in letters of size 1.
    private func width(_ s: String) -> CGFloat { NSAttributedString(string: s, attributes: [.font: look.theme.posterNS(100), .kern: -2.5]).size().width / 100 }
}

/// "Tonight", how much there is, and the buttons for the whole list.
private struct TonightHead: View {
    let W: CGFloat
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        let songs = Array(player.upNext), minutes = Int(songs.compactMap(\.duration).reduce(0, +) / 60)
        HStack(spacing: 14) {
            Poster("Tonight", 44)
            Text(W > 564 ? "\(songs.count) songs" + (minutes > 0 ? ", \(minutes >= 60 ? "\(minutes / 60) hr " : "")\(minutes % 60) min" : "") : "").letters(14).opacity(0.85).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                if W > 620 { Pill(title: "Autoplay", icon: "spark", fill: player.autoplay ? t.pill.color : t.soft, text: player.autoplay ? .ink : t.ink, small: true) { player.autoplay.toggle() } }
                if W > 520 { Pill(title: "Save", icon: "plus", fill: t.soft, text: t.ink, small: true) { AppModel.shared.newPlaylistFor = player.queue.map(\.videoId) } }
                Pill(title: "Clear", icon: "x", fill: t.soft, text: t.ink, small: true) { player.clearUpNext() }.disabled(songs.isEmpty)
            }
        }.frame(width: W, height: 46)
    }
}
