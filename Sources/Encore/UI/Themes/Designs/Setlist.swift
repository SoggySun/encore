// Setlist: every title is a line on the stage's running order. The picked line opens into the coloured side.
// The mock-up it follows is branding/themes/Setlist/theme.js.

import SwiftUI

final class SetlistDesign: ThemeDesign {
    override var round: CGFloat { 12 }
    /// Everything on the page being made. A pick counts only on a page that has the picked item.
    private var page: Set<String> = []

    // MARK: Sums

    /// How wide the coloured side is: on lists, on albums and artists, and in Search.
    private func side(_ w: CGFloat) -> CGFloat { clamp(268, w * 0.35, 500).rounded() }
    /// In Search the picture of the best match is wider than the side of the lists.
    private func searchSide(_ w: CGFloat) -> CGFloat { clamp(300, w * 0.52, 860).rounded() }
    override func room(_ w: CGFloat, search: Bool = false) -> CGFloat { w - (search ? searchSide(w) : side(w)) }
    /// What the coloured side of the last list shows, for the rows a page adds to it.
    private var beside = AnyView(EmptyView())
    /// How wide that side is.
    private var besideWidth: CGFloat = 0
    override func extra(_ r: PageRow, _ w: CGFloat, _ h: CGFloat) -> PageRow {
        row(r.id, r.estimate, w, h, side: besideWidth, beside) { r.content.padding(.top, 6).padding(.bottom, r.gap) }
    }
    private func half(_ w: CGFloat) -> CGFloat { clamp(290, w * 0.44, 680).rounded() }
    /// The height of a line when about `n` of them fill the page.
    private func lineHeight(_ h: CGFloat, _ n: CGFloat) -> CGFloat { clamp(68, (h - 178) / (n - 1), 114) }
    /// The colour of line `i`.
    private func inks(_ i: Int) -> Color { SetlistInk.of(i, t) }
    private func fade(_ from: CGFloat, _ to: CGFloat = 1) -> LinearGradient {
        LinearGradient(stops: [.init(color: .black, location: from), .init(color: .clear, location: to)], startPoint: .top, endPoint: .bottom)
    }

    // MARK: Pieces

    /// A heading 74 high: the name, a few words beside it, and buttons at the end. The buttons go below when there is no room.
    private func head(_ name: String, _ sub: String = "", _ L: CGFloat, right: AnyView = AnyView(EmptyView())) -> some View {
        let words = Text(name).letters(22, .bold).lineLimit(1)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                words.fixedSize().besidePill()
                Text(sub).letters(14).foregroundStyle(t.dim).lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                right
            }.frame(height: 74)
            HStack(spacing: 14) { words.fixedSize().besidePill(); Spacer(minLength: 0); right }.frame(height: 74)
            VStack(alignment: .leading, spacing: 10) { words.besidePill(); right }.padding(.top, 23).padding(.bottom, 18)
        }
        .paint(t.ink).padding(.horizontal, 28).frame(width: L, alignment: .leading)
    }

    private func playAll(_ items: [MediaItem]) -> AnyView {
        Pill(title: "Play all", icon: "play", fill: t.ink, text: t.page.color, small: true) { PlayerController.shared.play(tracks: items.compactMap(\.track)) }.any()
    }
    private func seeAll(_ s: PageSection) -> AnyView {
        guard let more = s.more else { return AnyView(EmptyView()) }
        return Button("See all", action: more).buttonStyle(Lively()).letters(14, .semibold).foregroundStyle(t.dim).any()
    }
    /// "10 songs, 40 min"
    private func count(_ items: [MediaItem]) -> String {
        let minutes = Int((items.compactMap(\.duration).reduce(0, +) / 60).rounded())
        return "\(items.count) song\(items.count == 1 ? "" : "s")" + (minutes > 0 ? ", \(minutes) min" : "")
    }

    /// Lines of big words, `L` wide and `rh` high each.
    private func lines(_ s: PageSection, _ L: CGFloat, _ rh: CGFloat, most: Int = .max, first: MediaItem? = nil, covers: Bool = true) -> SetlistLines {
        SetlistLines(section: s, items: Array(s.items.prefix(most)), L: L, rh: rh, first: first, page: page, covers: covers, t: t)
    }

    /// Songs as calm blocks, each on its own picture.
    private func blocks(_ items: [MediaItem], _ L: CGFloat, _ rh: CGFloat, first: MediaItem? = nil, numbers: Bool = false, album: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(items.indices, id: \.self) { k in SetlistBlock(item: items[k], list: items, k: k, L: L - 14, h: rh, first: first, page: self.page, number: numbers, album: album, t: self.t) }
        }.padding(.leading, 14)
    }

    /// A row of the page: `left` beside its slice of the coloured side.
    private func row<Left: View, Side: View>(_ id: String, _ estimate: CGFloat, _ w: CGFloat, _ h: CGFloat, side pw: CGFloat, top: Bool = false, _ inner: Side, @ViewBuilder left: () -> Left) -> PageRow {
        let left = left(), t = self.t
        return PageRow(id, estimate, gap: 0) {
            left.frame(width: w - pw, alignment: .topLeading).frame(width: w, alignment: .leading)
                .background { SetlistSlice(pw: pw, h: h, top: top, hidden: !top, colour: t.deep.color) { inner.paint(t.white) } }
        }
    }

    /// The sections below the first list, as rows. Long lists come in parts, so only what you see is drawn.
    private func rest(_ list: [PageSection], _ w: CGFloat, _ h: CGFloat, _ pw: CGFloat, _ inner: AnyView, rh: CGFloat, most: Int = 6) -> [PageRow] {
        let L = w - pw
        return list.filter { !$0.items.isEmpty }.flatMap { s -> [PageRow] in
            if s.kind == .moods { return [row(s.id, 500, w, h, side: pw, inner) { self.moodPart(s, L).padding(.top, 60) }] }
            let few = s.more != nil || s.rows != nil
            let heading = row(s.id + ".title", 130, w, h, side: pw, inner) { self.head(s.title, L, right: few ? self.seeAll(s) : AnyView(EmptyView())).padding(.top, 56) }
            return [heading] + self.parts(s, few ? most : .max).map { p in
                row("\(s.id).\(p.start)", CGFloat(p.items.count) * rh, w, h, side: pw, inner) { self.lines(p, L, rh, covers: !s.ranked) }
            }
        }
    }
    private func head(_ name: String, _ L: CGFloat, right: AnyView) -> some View { head(name, "", L, right: right) }

    /// A long list in parts of 24.
    private func parts(_ s: PageSection, _ most: Int = .max) -> [PageSection] {
        let items = Array(s.items.prefix(most))
        return stride(from: 0, to: items.count, by: 24).map { i in
            var p = s; p.items = Array(items[i..<min(i + 24, items.count)]); p.start = s.start + i; p.all = s.all ?? s.items; return p
        }
    }

    private func moodPart(_ s: PageSection, _ L: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if !s.title.isEmpty { SectionHead(section: s, t: t) { self.title(s.title) } }
            self.body(s, L - 56)
        }.frame(width: L - 56).padding(.horizontal, 28)
    }

    /// The side that shows what is picked.
    private func picked(_ lists: [PageSection?], _ pw: CGFloat, _ h: CGFloat, first: MediaItem?, _ buttons: SetlistSideFace.Buttons, number: Bool = false) -> AnyView {
        let lists = lists.compactMap { $0 }.filter { $0.kind != .moods }
        page = Set(lists.flatMap(\.items).map(\.id))
        return SetlistSideFace(lists: lists, first: first, pw: pw, h: h, buttons: buttons, number: number, t: t).any()
    }
    /// The song that plays if it is in the list, or else the first one.
    private func opening(_ items: [MediaItem]) -> MediaItem? {
        let now = PlayerController.shared.current?.videoId
        return items.first { $0.videoId != nil && $0.videoId == now } ?? items.first
    }

    // MARK: The kit

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView { lines(s, W + 56, s.items.count > 8 ? 70 : 78, covers: !s.ranked).padding(.horizontal, -28).any() }
    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { songs(s, W) }
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView { songs(s, W) }
    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: columns(W, 250, 2, 4), gap: 18, W: W) { m, _, _ in MoodCard(item: m, h: 122, t: self.t) }.any()
    }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        inner.frame(width: W).background(t.deep.color).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 40, y: 30).paint(t.white).environment(\.colorScheme, .dark).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 30, y: 24)
            .background { RoundedRectangle(cornerRadius: 40, style: .continuous).fill(t.deep.color).padding(.horizontal, -60).padding(.vertical, H * 0.12) }.any()
    }

    /// The running order while Encore starts, with its own name as the picked line.
    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let names = ["Library", "Lyrics", "Encore", "Up next", "Search"], z = h * 0.17
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(names.indices, id: \.self) { k in
                HStack(spacing: w * 0.03) {
                    if k == 2 { AppMark(size: z * 0.8) }
                    Poster(names[k], z).foregroundStyle(k == 2 ? self.t.white : self.t.ink)
                }
                .padding(.leading, w * 0.03).frame(width: w * 0.94, height: h * 0.19, alignment: .leading)
                .background { if k == 2 { UnevenRoundedRectangle(topLeadingRadius: 34, bottomLeadingRadius: 34, style: .continuous).fill(self.t.deep.color) } }
                .opacity([0.1, 0.22, 1, 0.22, 0.1][k])
            }
        }.frame(width: w, height: h, alignment: .trailing).any()
    }

    // MARK: Pages

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = side(w), L = w - pw, W = L - 56, rh = lineHeight(h, 7), low = clamp(66, rh * 0.84, 90)
        guard let main = [c.quick, c.first].compactMap({ $0 }).first(where: { !$0.items.isEmpty }) else { return rest([c.again, c.moods].compactMap { $0 } + c.sections, w, h, pw, AnyView(EmptyView()), rh: low) }
        let first = opening(main.items), songs = main.kind == .songs
        let inner = picked([main, c.again, c.first] + c.sections, pw, h, first: first, .like)
        var rows = [row("main", rh * 11, w, h, side: pw, top: true, inner) {
            VStack(alignment: .leading, spacing: 0) {
                self.head(main.title, songs ? self.count(main.items) : "", L, right: songs ? self.playAll(main.items) : self.seeAll(main))
                self.lines(main, L, rh, first: first, covers: !songs)
            }
        }]
        if let again = c.again, !again.items.isEmpty {
            let n = columns(W, 260, 2, 4)
            rows.append(row("again", 220, w, h, side: pw, inner) {
                VStack(alignment: .leading, spacing: 16) {
                    SectionHead(section: again, t: self.t) { self.title(again.title) }
                    Columns(items: Array(again.items.prefix(n * 2)), n: n, gap: 24, W: W) { a, _, cw in
                        ItemButton(item: a) { _ in SetlistChip(item: a, w: cw, dim: self.t.dim) }
                    }.paint(self.t.ink)
                }.frame(width: W).padding(.horizontal, 28).padding(.top, 58)
            })
        }
        if songs, let made = c.first { rows += rest([made], w, h, pw, inner, rh: low, most: 5) }
        return rows + rest([c.moods].compactMap { $0 } + c.sections, w, h, pw, inner, rh: low)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = side(w), L = w - pw, rh = lineHeight(h, 7), low = clamp(66, rh * 0.84, 90)
        let lists = [c.charts, c.new].compactMap { $0 }.filter { !$0.items.isEmpty }
        guard let main = lists.first else { return rest([c.moods].compactMap { $0 } + c.sections, w, h, pw, AnyView(EmptyView()), rh: low) }
        let inner = picked(lists + c.sections, pw, h, first: main.items.first, .pair, number: main.ranked)
        return [row("main", rh * 11, w, h, side: pw, top: true, inner) {
            VStack(alignment: .leading, spacing: 0) {
                self.head(main.title, main.note ?? "", L, right: self.seeAll(main))
                self.lines(main, L, rh, most: 10, first: main.items.first, covers: !main.ranked)
            }
        }] + rest(Array(lists.dropFirst()) + [c.moods].compactMap { $0 } + c.sections, w, h, pw, inner, rh: low)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = side(w), L = w - pw, rh = lineHeight(h, 7)
        // Liked Music is the first line, before the playlists.
        let liked = MediaItem(id: "VLLM", kind: .playlist, title: c.liked.title, subtitle: c.liked.sub, thumbnail: c.liked.url, playlistId: "LM", browseId: "VLLM")
        let main = PageSection(id: "lists", title: "Library", kind: .cards, items: [liked] + (c.playlists?.items ?? []).filter { $0.browseId != "VLLM" })
        let inner = picked([main, c.artists, c.uploads], pw, h, first: liked, .pair)
        let heading = row("head", 74, w, h, side: pw, top: true, inner) { self.head("Library", L, right: LibraryTabs(chosen: nil, w: L, t: self.t).any()) }
        return [heading] + parts(main).map { p in row("lists.\(p.start)", CGFloat(p.items.count) * rh, w, h, side: pw, inner) { self.lines(p, L, rh, first: liked) } }
            + rest([c.uploads, c.artists].compactMap { $0 }, w, h, pw, inner, rh: clamp(66, rh * 0.84, 90))
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = half(w), L = w - pw, s = min(pw - 104, h * 0.5), rh = clamp(58, h * 0.072, 68), y = s * 1.1 + 68, other = c.sections.first { $0.kind != .moods }
        page = Set((c.tracks + c.sections.flatMap(\.items)).map(\.id))
        let inner = Board(w: pw, h: h) {
            DoubledCover(url: c.top.url, side: s, back: self.t.pageLow.color, shift: s * 0.07).at((pw - s) / 2 - s * 0.03, 34 + s * 0.07)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.top.title, size: min(104, pw * 0.17), colour: self.t.white).padding(.bottom, 2).padding(.leading, -2)
                Text(c.top.small).letters(14, .semibold).lineLimit(1).padding(.bottom, 14)
                self.buttons(c.top)
                self.also(other, Int((h - y - 330) / 62), pw - 62)
            }.at(34, y, w: pw - 62)
        }
        beside = inner.any(); besideWidth = pw
        let heading = row("head", 74, w, h, side: pw, top: true, inner) { self.head("Songs", c.top.sub, L, right: self.playAll(c.tracks)) }
        return [heading] + trackRows(c.tracks, w, h, pw, inner.any(), rh, numbers: true, first: nil) + rest(c.sections, w, h, pw, inner.any(), rh: 78)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = half(w), L = w - pw, ih = h * 0.66, rh = clamp(62, h * 0.076, 72), songs = c.songs?.items ?? []
        let others = c.sections.first { $0.kind == .people }
        page = Set((songs + ([c.albums].compactMap { $0 } + c.sections).flatMap(\.items)).map(\.id))
        let inner = Board(w: pw, h: h) {
            Cover(c.top.url, pw, ih, focus: 0.2, symbol: "person.fill").mask(self.fade(0.55))
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.top.title, size: min(150, pw * 0.21), colour: self.t.white).padding(.bottom, 4).padding(.leading, -3)
                Text(c.top.small).letters(14, .semibold).lineLimit(1).padding(.bottom, 14)
                self.buttons(c.top)
                self.also(others, Int((h - ih - 262) / 62), pw - 58)
            }.at(32, ih - min(150, pw * 0.24) * 0.62, w: pw - 58)
        }.any()
        let heading = row("head", 74, w, h, side: pw, top: true, inner) { self.head(c.songs?.title ?? "Artist", L, right: songs.isEmpty ? AnyView(EmptyView()) : self.playAll(songs)) }
        return [heading] + trackRows(songs, w, h, pw, inner, rh, numbers: false, first: opening(songs), album: L > 640)
            + rest([c.albums].compactMap { $0 } + c.sections, w, h, pw, inner, rh: 78)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        guard let top = c.top else {
            // Without a best match the list stands beside what is picked, as on every other page.
            let pw = side(w), main = c.songs ?? c.sections.first, inner = picked([c.songs] + c.sections, pw, h, first: main?.items.first, .mix)
            if main == nil { return [PageRow("field", 78, gap: 20) { c.field }] }
            return [row("field", 78, w, h, side: pw, top: true, inner) { self.field(c) }] + rest([c.songs].compactMap { $0 } + c.sections, w, h, pw, inner, rh: 78, most: .max)
        }
        let pw = searchSide(w), L = w - pw, H = clamp(196, h * 0.31, 320)
        page = Set(([c.songs].compactMap { $0 } + c.sections).flatMap(\.items).map(\.id))
        let inner = Board(w: pw, h: h) { Cover(top.url, pw, h, focus: 0.2, symbol: "person.fill").mask(self.fade(0.72)) }.any()
        var rows = [row("top", H + 86, w, h, side: pw, top: true, inner) {
            VStack(alignment: .leading, spacing: 8) {
                self.field(c)
                VStack(alignment: .leading, spacing: 0) {
                    Text(top.small).letters(14, .semibold)
                    FitText(text: top.title, size: min(160, H * 0.46, L * 0.21), colour: self.t.white).padding(.top, 4).padding(.bottom, 2).padding(.leading, -3)
                    Text(top.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
                    self.buttons(top)
                }
                .paint(self.t.white).padding(.leading, 32).padding(.trailing, 24).frame(width: L - 14, height: H, alignment: .leading)
                .background { SetlistTab(radius: 30).fill(self.t.deep.color) }.padding(.leading, 14)
            }
        }]
        if let songs = c.songs {
            rows.append(row("songs", 640, w, h, side: pw, inner) {
                VStack(alignment: .leading, spacing: 0) { self.head(songs.title, L, right: self.seeAll(songs)).padding(.top, 14); self.blocks(songs.items, L, 60) }
            })
        }
        return rows + rest(c.sections, w, h, pw, inner, rh: 78, most: 4)
    }
    /// The search field. It brings its own background, so it stays readable where it reaches over the picture.
    private func field(_ c: SearchContent) -> some View { c.field.background(t.page.color).fixedSize(horizontal: true, vertical: false) }

    private func trackRows(_ items: [MediaItem], _ w: CGFloat, _ h: CGFloat, _ pw: CGFloat, _ inner: AnyView, _ rh: CGFloat, numbers: Bool, first: MediaItem?, album: Bool = false) -> [PageRow] {
        items.isEmpty ? [] : [row("tracks", CGFloat(items.count) * (rh + 9), w, h, side: pw, inner) { self.blocks(items, w - pw, rh, first: first, numbers: numbers, album: album) }]
    }
    private func buttons(_ c: TopContent) -> ActionRow { ActionRow(c: c, fill: t.whiteFill, text: .ink, fill2: t.veil, text2: t.white) }
    /// A few covers of another section, below the buttons.
    @ViewBuilder private func also(_ s: PageSection?, _ n: Int, _ W: CGFloat) -> some View {
        if let s, n > 0 {
            Text(s.title).letters(14, .bold).padding(.top, 24).padding(.bottom, 12)
            VStack(spacing: 10) { ForEach(s.items.prefix(n)) { i in ItemButton(item: i) { _ in SetlistChip(item: i, w: W, dim: self.t.white.opacity(0.88)) } } }
        }
    }

    /// The parts of Settings as lines; the chosen one opens into the coloured side with its controls.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let pw = (w * 0.6).rounded(), L = w - pw, rh = clamp(54, (h - 150) / 9, 84), glyph = min(30, rh * 0.42)
        // All names get the size at which the longest one fits.
        let font = look.theme.posterNS(100), widest = c.parts.map { ($0.short as NSString).size(withAttributes: [.font: font]).width }.max() ?? 100
        let z = min(48, rh * 0.6, (L - 60 - glyph) / widest * 100).rounded(.down)
        let at = c.parts.firstIndex(of: c.chosen) ?? 0
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                head("Settings", L, right: AnyView(EmptyView()))
                ForEach(c.parts.indices, id: \.self) { i in
                    Button { c.choose(c.parts[i]) } label: {
                        HStack(spacing: 14) { Icon(c.parts[i].rawValue, glyph); Poster(c.parts[i].short, z); Spacer(minLength: 0) }
                            .foregroundStyle(i == at ? self.t.white : self.inks(i)).padding(.leading, 20).padding(.trailing, 14).frame(width: L - 6, height: rh)
                            .background { if i == at { SetlistTab(radius: 24, curl: 0).fill(self.t.deep.color) } }
                            .overlay(alignment: .top) { if i > 0, i != at, i - 1 != at { Rectangle().fill(self.t.line).frame(height: 1).padding(.leading, 20).padding(.trailing, 24) } }
                            .contentShape(Rectangle())
                    }.buttonStyle(Lively()).accessibilityAddTraits(i == at ? .isSelected : []).padding(.leading, 6)
                }
            }
            .frame(width: L, alignment: .topLeading).visualEffect { v, g in v.offset(y: max(0, -g.frame(in: .scrollView(axis: .vertical)).minY)) }
            VStack(alignment: .leading, spacing: 12) {
                Text(c.chosen.rawValue).letters(22, .bold)
                c.controls.frame(width: pw - 56, alignment: .leading)
            }
            .paint(t.white).environment(\.colorScheme, .dark).padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 40)
            .frame(width: pw, alignment: .topLeading).frame(minHeight: h, alignment: .top)
            .background(alignment: .top) { t.deep.color.padding(.vertical, -h) }
        }.any()
    }

    override func listing(_ name: String, sub: String, right: AnyView, top: TopContent?, _ list: [PageSection], _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let pw = side(w), L = w - pw, list = list.filter { !$0.items.isEmpty }, main = list.first { $0.kind != .moods }
        let inner = picked(list, pw, h, first: main?.items.first, .mix)
        beside = inner; besideWidth = pw
        let buttons = top.map { c in SetlistPlay(c: c, t: self.t).any() } ?? right
        var rows = [row("head", 74, w, h, side: pw, top: true, inner) { self.head(name, L > (top == nil ? 760 : 640) ? sub : "", L, right: buttons) }]
        for (k, s) in list.enumerated() {
            let rh: CGFloat = s.items.count > 8 ? 70 : 78, all = s.kind == .moods ? [s] : parts(s)
            for (i, p) in all.enumerated() {
                rows.append(row("\(s.id).\(i)", CGFloat(p.items.count) * rh, w, h, side: pw, inner) {
                    VStack(alignment: .leading, spacing: 12) {
                        if i == 0, !s.title.isEmpty { SectionHead(section: s, t: self.t) { self.title(s.title) }.padding(.horizontal, 28) }
                        if s.kind == .moods { self.body(s, L - 56).padding(.horizontal, 28) } else { self.lines(p, L, rh, first: s.id == main?.id ? main?.items.first : nil, covers: !s.ranked) }
                    }.padding(.top, i > 0 ? 0 : k > 0 ? 52 : s.title.isEmpty ? 0 : 8)
                })
            }
        }
        return rows
    }

    // MARK: The full-screen player

    /// Dark discs under the two buttons at the top right, which stand on the cover.
    private func top(_ w: CGFloat, middle: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 8) { ForEach(0..<2, id: \.self) { _ in Circle().fill(.black.opacity(0.36)).frame(width: 32, height: 32) } }.at(w - 94, 16)
            PlayerTop(w: w, middle: middle, right: self.t.white)
        }
    }
    /// The cover as the coloured side of the window.
    private func wing(_ url: URL?, _ w: CGFloat, _ h: CGFloat, _ pw: CGFloat) -> some View {
        ZStack(alignment: .top) { t.deep.color; Cover(url, pw, h, focus: 0.2).mask(fade(0.72)) }.frame(width: pw, height: h).clipped().at(w - pw, 0)
    }

    /// Four songs of the running order on the left; the one that plays opens into the side, which the cover fills.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let pw = clamp(348, min(w * 0.57, w - 372), 980), L = w - pw, W = min(pw - 64, 680), y = h - BigBoard.height(W) - clamp(22, h * 0.04, 40)
        let ih = min(pw * 1.04, y + BigBoard.height(W) * 0.35), o = clamp(66, (h - 64) * 0.125, 112), H = h - 64 - o * 4 - 18
        func other(_ k: Int, _ words: String, _ ink: Int) -> some View {
            Group { if c.next.count > k { QueueButton(item: c.next[k]) { SetlistSmallLine(item: c.next[k], words: words, h: o, colour: self.t.word(ink)) } } else { Color.clear } }.frame(width: L, height: o)
        }
        return Board(w: w, h: h) {
            Board(w: pw, h: h) {
                self.t.deep.color
                Cover(c.url, pw, ih, focus: 0.3).mask(self.fade((y - 20) / ih * 0.72, min(1, (y + 34) / ih)))
                BigBoard(W: W, fill: self.t.whiteFill, sign: .ink, t: self.t).paint(self.t.white).at((pw - W) / 2, y)
            }.clipped().at(L, 0)
            VStack(alignment: .leading, spacing: 0) {
                SetlistBefore(h: o, colour: self.t.word(0)).frame(width: L, height: o)
                VStack(alignment: .leading, spacing: 8) {
                    FitText(text: c.item.title, size: min(190, H * 0.36, L * 0.3), lines: 2, colour: self.t.white).padding(.leading, -4)
                    Text([c.item.artistLine, c.item.album?.name ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).letters(18, .semibold).lineLimit(1)
                }
                .paint(self.t.white).padding(.leading, 26).padding(.trailing, 10).frame(width: L - 14, height: H, alignment: .leading)
                .background { SetlistTab(radius: 32, curl: 30).fill(self.t.deep.color) }.padding(.leading, 14)
                other(0, "Up next", 3); other(1, "Then", 2); other(2, "After that", 0)
            }.at(0, 64)
            self.top(w, middle: (122 + L - 14) / 2)
        }.paint(t.ink).any()
    }

    /// Every line of the song is a line of the running order; the one being sung opens into the cover.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let pw = clamp(200, w * 0.36, 600), L = w - pw, H = h - 160
        return Board(w: w, h: h) {
            self.wing(c.url, w, h, pw)
            LyricsOr { SetlistLyrics(L: L, H: H, h: h, t: self.t) }.padding(.leading, 14).at(0, 64, w: L, h: H, .leading)
            self.top(w, middle: max(252, L / 2))
        }.paint(t.ink).any()
    }

    /// The running order with the time every song starts.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let pw = clamp(200, w * 0.34, 560), L = w - pw, rh = clamp(50, (h - 214) / 9.4, 74), t = self.t
        // How long after this song each of the others starts; unknown once a length is missing.
        var after: [Double?] = [0]
        for g in c.next { after.append(after.last!.flatMap { a in (g.duration ?? g.videoId.flatMap { DurationCache.shared.duration($0) }).map { a + $0 } }) }
        return Board(w: w, h: h) {
            self.wing(c.url, w, h, pw)
            QueueHead(W: L - 56, t: t).at(28, 68)
            SetlistQueueLine(item: c.item, L: L, rh: rh, colour: t.white, small: t.white) { Text("Now") } end: { HStack(spacing: 0) { NextIn(words: ""); Text(" left") }.fixedSize() }
                .background { SetlistTab(radius: 22, curl: 22).fill(t.deep.color).padding(.leading, 14) }.at(0, 122)
            QueueScroll(x: 0, y: 130 + rh, W: L, h: h) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(c.next.enumerated()), id: \.element.id) { k, g in
                        QueueButton(item: g) {
                            SetlistQueueLine(item: g, L: L, rh: rh, colour: self.inks(k), small: t.ink, grip: L > 480 ? t.dim : nil) { StartTime(after: after[k]) } end: { Length(item: g) }
                                .overlay(alignment: .top) { if k > 0 { Rectangle().fill(t.line).frame(height: 1).padding(.leading, 32).padding(.trailing, 26) } }
                        }
                    }
                }
            }
            self.top(w, middle: max(252, L / 2))
        }.paint(t.ink).any()
    }

    // MARK: The small players

    private func words(_ c: NowContent, _ size: CGFloat, lines: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 0) { FitText(text: c.item.title, size: size, lines: lines, colour: t.white); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }
    }

    override func tall(_ c: NowContent) -> AnyView {
        Board(w: 300, h: 462) {
            Board(w: 300, h: 372) {
                self.t.deep.color
                Cover(c.url, 300, 250, focus: 0.2).mask(self.fade(0.62))
                VStack(alignment: .leading, spacing: 0) {
                    self.words(c, 50).padding(.bottom, 11)
                    TimeLine(h: 6, faint: 0.24)
                    Trio(s: 46, fill: self.t.whiteFill, sign: self.t.deep.color, more: true).padding(.top, 8)
                }.at(20, 222, w: 260)
            }.paint(self.t.white).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            VStack(spacing: 0) {
                ForEach(Array(c.next.prefix(2).enumerated()), id: \.element.id) { k, g in
                    QueueButton(item: g) { HStack(spacing: 12) { Cover(g.thumbnail, 28, radius: 8); FitText(text: g.title, size: 24, colour: self.inks(k)); Spacer(minLength: 0) }.frame(height: 37) }
                }
            }.at(20, 380, w: 260)
        }.background(t.paleBody(c.cover).color).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.ink).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        Board(w: 384, h: 92) {
            self.t.deep.color
            Cover(c.url, 150, 92).mask(LinearGradient(stops: [.init(color: .black, location: 0.45), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 32, colour: self.t.white)
                Text(c.next.first.map { "Then " + $0.title } ?? c.item.artistLine).letters(13, .semibold).lineLimit(1).padding(.bottom, 8)
                TimeLine(h: 5, faint: 0.24)
            }.at(112, 14, w: 136)
            Trio(s: 44, fill: self.t.whiteFill, sign: self.t.deep.color, gap: 2).at(256, 24)
        }.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.white).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        Board(w: 340, h: 158) {
            self.t.deep.color
            Cover(c.url, 210, 158).mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.55)], startPoint: .leading, endPoint: .trailing)).at(130, 0)
            self.words(c, 50, lines: 2).at(18, 0, w: 176, h: 158, .leading)
        }.clipped().paint(t.white).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        Board(w: 660, h: 316) {
            Board(w: 360, h: 316) {
                self.t.deep.color
                Cover(c.url, 360, 316, focus: 0.2).mask(self.fade(0.48))
                VStack(spacing: 12) { TimeLine(h: 7, faint: 0.24); Trio(s: 54, fill: self.t.whiteFill, sign: self.t.deep.color, more: true) }.at(28, 214, w: 304)
            }.paint(self.t.white).clipped().at(300, 0)
            VStack(alignment: .leading, spacing: 0) {
                self.words(c, 58, lines: 2).padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 16).frame(width: 288, alignment: .leading).paint(self.t.white)
                    .background { SetlistTab(radius: 22, curl: 20).fill(self.t.deep.color) }.padding(.leading, 12)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(c.next.prefix(3).enumerated()), id: \.element.id) { k, g in
                        Spacer(minLength: 0); FitText(text: g.title, size: [31, 25, 20][k], colour: self.inks(k + 2))
                    }
                    Spacer(minLength: 0)
                }.padding(.leading, 28).padding(.trailing, 20).padding(.top, 8).frame(maxHeight: .infinity)
            }.padding(.top, 24).padding(.bottom, 20).at(0, 0, w: 300, h: 316)
        }.background(t.paleBody(c.cover).color).clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous)).paint(t.ink).any()
    }
}

// MARK: - The shapes

/// A block that grows into the coloured side: round at the left, and curling out above and below at the right.
private struct SetlistTab: Shape {
    var radius: CGFloat = 24, curl: CGFloat = 26
    func path(in r: CGRect) -> Path {
        // One point wider, so no thin line shows where it meets the side.
        let right = r.maxX + 1
        return Path { p in
            p.move(to: CGPoint(x: right, y: r.minY - curl))
            p.addArc(tangent1End: CGPoint(x: right, y: r.minY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: curl)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: radius)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: right, y: r.maxY), radius: radius)
            p.addArc(tangent1End: CGPoint(x: right, y: r.maxY), tangent2End: CGPoint(x: right, y: r.maxY + curl), radius: curl)
            p.addLine(to: CGPoint(x: right, y: r.maxY + curl))
            p.closeSubpath()
        }
    }
}

/// The part of the coloured side that lies beside one row of the page. Every row shows its own part of the same picture,
/// which stays where it is on the screen: together they look like one side that stands still while the list scrolls.
private struct SetlistSlice<Inner: View>: View {
    let pw: CGFloat, h: CGFloat
    /// The first row also colours what a pull at the top of the page uncovers.
    let top: Bool
    /// VoiceOver reads the side once, not in every row.
    let hidden: Bool
    let colour: Color
    @ViewBuilder let inner: () -> Inner
    var body: some View {
        GeometryReader { g in
            // It runs on below the row. The next row covers that again; after the last one it fills the page.
            ZStack(alignment: .top) {
                colour
                inner().frame(width: pw, height: h, alignment: .topLeading)
                    .visualEffect { v, g in v.offset(y: -g.frame(in: .scrollView(axis: .vertical)).minY) }
            }
            .frame(width: pw, height: g.size.height + h, alignment: .top).clipShape(Rectangle()).contentShape(Rectangle())
            .background(alignment: .top) { if top { colour.frame(height: h).offset(y: -h) } }
            .offset(x: g.size.width - pw)
        }
        .accessibilityHidden(hidden)
    }
}

@MainActor private enum SetlistInk {
    static func of(_ i: Int, _ t: Tones) -> Color { t.word([0, 3, 2, 1][i % 4]) }
}

// MARK: - Lines and blocks

/// One click picks an item, so the side shows it. A double click plays or opens it.
private struct PickButton<Label: View>: View {
    let item: MediaItem
    let list: [MediaItem]
    var playlist: PlaylistContext? = nil
    @ViewBuilder let label: () -> Label
    @Environment(\.playSong) private var playSong
    var body: some View {
        Button { withAnimation(Motion.snappy) { SetlistPick.shared.item = item } } label: { label().contentShape(Rectangle()) }
            .buttonStyle(Lively())
            .simultaneousGesture(TapGesture(count: 2).onEnded { start() })
            .contextMenu { ItemMenu(item: item, playlistContext: playlist.map { ($0.id, $0.editable) }) { playlist?.removed(item) } }
            .accessibilityLabel("\(item.title), \(item.artistLine)").accessibilityAction(named: item.kind.isPlayable ? "Play" : "Open") { start() }
    }
    private func start() { SetlistPlayer.start(item, list, playSong) }
}

@MainActor private enum SetlistPlayer {
    /// Plays a song with the ones after it, or opens an album, playlist or artist.
    static func start(_ item: MediaItem, _ list: [MediaItem], _ playSong: ((MediaItem) -> Bool)?) {
        let player = PlayerController.shared, tracks = list.compactMap(\.track)
        guard item.videoId != nil else { AppModel.shared.open(item); return }
        if playSong?(item) == true { return }
        if let i = tracks.firstIndex(where: { $0.videoId == item.videoId }), tracks.count > 1 { player.play(tracks: tracks, startAt: i) } else { player.play(item) }
    }
}

/// A list of big words. The picked line joins the coloured side.
private struct SetlistLines: View {
    let section: PageSection
    let items: [MediaItem]
    let L: CGFloat, rh: CGFloat
    /// What is picked until you click something.
    let first: MediaItem?
    let page: Set<String>
    let covers: Bool
    let t: Tones
    @ObservedObject private var pick = SetlistPick.shared
    @ObservedObject private var now = PlayerController.shared.now

    var body: some View {
        // A pick from another page doesn't count here.
        let chosen = pick.item.flatMap { page.contains($0.id) ? $0 : nil } ?? first
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                let on = items[i].id == chosen?.id, afterOn = i > 0 && items[i - 1].id == chosen?.id
                PickButton(item: items[i], list: section.all ?? section.items, playlist: section.playlist) { line(items[i], section.start + i, on) }
                    .overlay(alignment: .top) { if section.start + i > 0, !on, !afterOn { Rectangle().fill(t.line).frame(height: 1).padding(.leading, 20).padding(.trailing, 24) } }
                    .padding(.leading, 6).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.frame(width: L, alignment: .leading)
    }

    private func line(_ g: MediaItem, _ i: Int, _ on: Bool) -> some View {
        let playing = g.videoId != nil && g.videoId == now.videoId, colour = on ? t.white : SetlistInk.of(i, t), words = L > 420
        return HStack(spacing: 18) {
            FitText(text: section.ranked ? "\(i + 1) \u{a0}\(g.title)" : g.title, size: min(80, rh * 0.7), colour: colour).frame(maxWidth: .infinity, alignment: .leading)
            if words {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(g.kind == .artist ? "Artist" : g.kind.isPlayable ? g.artistLine : g.maker).letters(14, .semibold).lineLimit(1)
                    if g.kind.isPlayable { Length(item: g).opacity(0.86) } else if g.kind != .artist { Text(g.kindName).letters(13).opacity(0.86).lineLimit(1) }
                }.frame(width: L > 700 ? 150 : 104, alignment: .trailing)
            }
            if playing { Bars() }
            if covers, words, g.browseId != "VLLM" { Cover(g.thumbnail, rh * 0.66, radius: g.kind == .artist ? rh * 0.33 : 10, symbol: g.kind == .artist ? "person.fill" : "music.note") }
        }
        .paint(on ? t.white : t.ink).padding(.leading, 20).padding(.trailing, 24).frame(width: L - 6, height: rh)
        .background { if on { SetlistTab().fill(t.deep.color) } }
    }
}

/// A song on a strip of its own cover. The one that plays, or is picked, grows into the side.
private struct SetlistBlock: View {
    let item: MediaItem
    let list: [MediaItem]
    let k: Int
    let L: CGFloat, h: CGFloat
    let first: MediaItem?
    let page: Set<String>
    /// Its number in front, or else its cover.
    let number: Bool
    /// Also names the album.
    let album: Bool
    let t: Tones
    @ObservedObject private var pick = SetlistPick.shared
    @ObservedObject private var now = PlayerController.shared.now

    var body: some View {
        let playing = item.videoId != nil && item.videoId == now.videoId
        let chosen = pick.item.flatMap { page.contains($0.id) ? $0.id : nil } ?? first?.id ?? list.first { $0.videoId != nil && $0.videoId == now.videoId }?.id
        let on = item.id == chosen
        PickButton(item: item, list: list) {
            WithCover(item.thumbnail) { cover in
                HStack(spacing: 16) {
                    if number { Poster("\(k + 1)", h * 0.4).opacity(0.86).frame(width: 30, alignment: .leading) } else { Cover(item.thumbnail, h - 20, radius: 11) }
                    FitText(text: item.title, size: h * 0.52, colour: t.white, tracking: -0.02).frame(maxWidth: .infinity, alignment: .leading)
                    if album { Text(item.album?.name ?? item.artistLine).letters(13).lineLimit(1).frame(maxWidth: L * 0.3, alignment: .trailing).fixedSize(horizontal: true, vertical: false) }
                    if playing { Bars() }
                    Length(item: item)
                }
                .paint(t.white).padding(.leading, number ? 20 : 11).padding(.trailing, on ? 30 : 18).frame(width: on ? L : L - 26, height: h)
                .background {
                    if on { SetlistTab(radius: 18).fill(t.deep.color) } else {
                        ZStack { t.calm(cover, 0.05).color; Frost(url: item.thumbnail, k: number ? k : k % 4, n: number ? list.count : 4) }.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        }.accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A small cover with title and artist.
private struct SetlistChip: View {
    let item: MediaItem
    let w: CGFloat
    let dim: Color
    /// Shows how long the song is.
    var timed = false
    @Environment(\.paint) private var paint
    var body: some View {
        HStack(spacing: 11) {
            Cover(item.thumbnail, 52, radius: 11, symbol: item.kind == .artist ? "person.fill" : "music.note")
            VStack(alignment: .leading, spacing: 2) {
                FitText(text: item.title, size: 14, letters: .plain(.semibold), colour: paint)
                Text(item.kind.isPlayable ? item.artistLine : item.maker.isEmpty ? item.kindName : item.maker).letters(13).foregroundStyle(dim).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if timed, let d = item.duration { Text(formatTime(d)).font(.system(size: 13).monospacedDigit()).foregroundStyle(dim) }
        }.frame(width: w, height: 52)
    }
}

/// Play, Shuffle and the menu of a playlist, small enough for the heading.
private struct SetlistPlay: View {
    let c: TopContent
    let t: Tones
    var body: some View {
        HStack(spacing: 8) {
            WhilePlaying(c: c) { c in Pill(title: c.playLabel, icon: c.playIcon, fill: t.ink, text: t.page.color, small: true, action: c.actions.play) }
            if let shuffle = c.actions.shuffle { Pill(title: c.shuffleLabel, icon: "shuf", fill: t.soft, text: t.ink, small: true, action: shuffle) }
            if let like = c.actions.like { RoundButton(icon: like.on ? "ok" : "plus", label: like.on ? "Remove from your library" : "Add to your library", fill: t.soft, action: like.action) }
            if let more = c.actions.more {
                Menu { if let n = c.actions.named { Button(n.title, action: n.action) }; more } label: { Icon("more").frame(width: 36, height: 36).background(t.soft, in: Circle()).contentShape(Circle()) }
                    .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().help("More").accessibilityLabel("More")
            }
        }.paint(t.ink)
    }
}

// MARK: - The coloured side

/// The picked cover, its buttons and what plays after it.
private struct SetlistSideFace: View {
    /// Which buttons stand beside Play: like and add, Shuffle with its name, or Shuffle and add.
    enum Buttons { case like, pair, mix }
    let lists: [PageSection]
    let first: MediaItem?
    let pw: CGFloat, h: CGFloat
    let buttons: Buttons
    /// Says which place of the chart it has.
    let number: Bool
    let t: Tones
    @ObservedObject private var pick = SetlistPick.shared
    @ObservedObject private var likes = LikeStore.shared
    @ObservedObject private var opened = OpenSongs.shared
    @EnvironmentObject private var player: PlayerController
    @Environment(\.playSong) private var playSong

    var body: some View {
        let home = lists.first { s in s.items.contains { $0.id == pick.item?.id } }
        let shown = (home == nil ? nil : pick.item) ?? first ?? player.current?.asItem
        let list = home ?? lists.first { s in s.items.contains { $0.id == shown?.id } }
        let s = min(pw - 110, h * 0.36), y = s * 1.13 + 56, place = number ? lists.first?.items.firstIndex { $0.id == shown?.id } : nil
        Board(w: pw, h: h) {
            if let shown {
                Button { SetlistPlayer.start(shown, list?.items ?? [], playSong) } label: { DoubledCover(url: shown.thumbnail.map { Thumbs.upscale($0, size: 700) }, side: s, back: t.pageLow.color, shift: s * 0.1) }
                    .buttonStyle(Lively()).help(shown.kind.isPlayable ? "Play" : "Open").accessibilityLabel((shown.kind.isPlayable ? "Play " : "Open ") + shown.title).at((pw - s) / 2 - s * 0.05, s * 0.12 + 30)
                VStack(alignment: .leading, spacing: 0) {
                    if let place { Text("Number \(place + 1) this week").letters(14, .semibold).opacity(0.9).padding(.bottom, 4) }
                    FitText(text: shown.title, size: 46, colour: t.white).padding(.bottom, 2)
                    Text(note(shown)).letters(14, .semibold).lineLimit(1).padding(.bottom, 14)
                    row(shown, list?.items ?? [])
                    next(shown, list, Int((h - y - (number ? 288 : 284)) / 62))
                }.at(30, y, w: pw - 54)
            }
        }.paint(t.white).task(id: shown?.id) { await opened.load(shown) }
    }

    private func note(_ i: MediaItem) -> String {
        i.kind.isPlayable ? [i.artistLine, i.album?.name ?? ""].filter { !$0.isEmpty }.joined(separator: ", ") : i.maker.isEmpty ? i.kindName : i.maker
    }

    private func row(_ i: MediaItem, _ list: [MediaItem]) -> some View {
        let current = i.videoId != nil && player.current?.videoId == i.videoId, songs = list.compactMap(\.track)
        let shuffle = { i.videoId == nil ? player.play(i, shuffle: true) : player.play(tracks: songs, shuffle: true) }
        return HStack(spacing: 9) {
            Pill(title: current && player.isPlaying ? "Pause" : "Play", icon: current && player.isPlaying ? "pause" : "play", fill: t.whiteFill, text: .ink) {
                if current { player.togglePlayPause() } else if i.videoId == nil { player.play(i) } else { SetlistPlayer.start(i, list, playSong) }
            }
            if buttons == .pair { Pill(title: "Shuffle", icon: "shuf", fill: t.veil, text: t.white, action: shuffle) }
            if buttons == .mix || buttons == .like && i.videoId == nil { RoundButton(icon: "shuf", label: "Shuffle", fill: t.veil, size: 42, action: shuffle) }
            if buttons == .like, let v = i.videoId {
                let on = likes.liked.contains(v)
                RoundButton(icon: "like", label: on ? "Remove like" : "Like", fill: t.veil, size: 42) { player.setLike(on ? .indifferent : .like, for: v) }.foregroundStyle(on ? t.pill.color : t.white)
            }
            if buttons != .pair {
                Menu { if i.videoId != nil { AddToPlaylist(item: i) } else { ItemMenu(item: i) } } label: { Icon("plus").frame(width: 42, height: 42).background(t.veil, in: Circle()).contentShape(Circle()) }
                    .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().help("Add to playlist").accessibilityLabel("Add to playlist")
            }
        }
    }

    /// What plays after it: the rest of its list, or your queue when it plays already.
    @ViewBuilder private func next(_ i: MediaItem, _ list: PageSection?, _ n: Int) -> some View {
        let songs = list.map { $0.all ?? $0.items } ?? [], at = songs.firstIndex { $0.id == i.id }
        let own = i.videoId != nil && player.current?.videoId != i.videoId && at != nil, inside = opened.songs(of: i)
        if !inside.isEmpty, n > 0 {
            // An album or playlist shows its own songs.
            VStack(spacing: 10) {
                ForEach(inside.prefix(n + 1)) { g in ItemButton(item: g, list: inside) { _ in SetlistChip(item: g, w: pw - 54, dim: t.white.opacity(0.88), timed: true) } }
            }.padding(.top, 24)
        } else {
        let after = own ? Array(songs[(at! + 1)...]) : player.upNext.map { n in var x = n.asItem; x.id = n.id.uuidString; return x }
        if !after.isEmpty, n > 0 {
            HStack(alignment: .firstTextBaseline) {
                Text("Up next").letters(14, .bold)
                Spacer(minLength: 8)
                if pw > 330 { Text("\(after.count) song\(after.count == 1 ? "" : "s")").letters(13).opacity(0.88) }
            }.padding(.top, 22).padding(.bottom, 10)
            VStack(spacing: 10) {
                ForEach(after.prefix(n)) { g in
                    let chip = SetlistChip(item: g, w: pw - 54, dim: t.white.opacity(0.88))
                    if own { ItemButton(item: g, list: songs) { _ in chip } } else { QueueButton(item: g) { chip } }
                }
            }
        } else if let g = after.first {
            HStack(spacing: 10) { Text("Up next").letters(14, .bold).fixedSize(); Text(g.title).letters(14).opacity(0.88).lineLimit(1) }.padding(.top, 16)
        }
        }
    }
}

// MARK: - Parts of the player

/// A song before or after the one that plays: small words over its title.
private struct SetlistSmallLine: View {
    let item: MediaItem
    let words: String
    let h: CGFloat
    let colour: Color
    var body: some View {
        HStack(spacing: 16) {
            Cover(item.thumbnail, h * 0.58, radius: 12)
            VStack(alignment: .leading, spacing: 1) { Text(words).letters(13, .semibold).foregroundStyle(colour); FitText(text: item.title, size: min(50, h * 0.44), colour: colour) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.leading, 34).padding(.trailing, 26).frame(height: h)
    }
}

/// The song that played before this one.
private struct SetlistBefore: View {
    let h: CGFloat
    let colour: Color
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        if let i = player.index, i > 0, player.queue.indices.contains(i - 1) {
            Button { player.jump(to: player.queue[i - 1]) } label: { SetlistSmallLine(item: player.queue[i - 1].asItem, words: "Just played", h: h, colour: colour).contentShape(Rectangle()) }.buttonStyle(Lively())
        } else { Color.clear }
    }
}

/// The lines of the song in the colours of the running order. The one being sung stands on the block.
private struct SetlistLyrics: View {
    let L: CGFloat, H: CGFloat, h: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if H > 480 { soft(-2) }
            soft(-1)
            LyricText(d: 0, size: min(118, H * 0.17, L * 0.12), lines: 3).paint(t.white)
                .padding(.horizontal, 24).padding(.top, H * 0.035).padding(.bottom, H * 0.03).frame(width: L - 14, alignment: .leading)
                .background { SetlistTab(radius: 26).fill(t.deep.color) }.padding(.top, 6).padding(.bottom, clamp(14, h * 0.026, 24))
            ForEach(1...(H > 560 ? 3 : H > 400 ? 2 : 1), id: \.self) { soft($0) }
        }.frame(width: L - 14, height: H, alignment: .leading)
    }
    @ViewBuilder private func soft(_ d: Int) -> some View {
        if feed.line(d) != nil {
            LyricText(d: d, size: clamp(20, h * 0.047, 46), lines: 1).paint(SetlistInk.of(max(0, (feed.at ?? 0) + d), t)).opacity(d < 0 ? 0.78 : 1)
                .padding(.leading, 20).padding(.trailing, 26).padding(.bottom, clamp(6, h * 0.014, 14))
        }
    }
}

/// A line of Up next: when it starts, cover, title, artist and length.
private struct SetlistQueueLine<Start: View, End: View>: View {
    let item: MediaItem
    let L: CGFloat, rh: CGFloat
    let colour: Color, small: Color
    /// The colour of the handle at the end.
    var grip: Color? = nil
    @ViewBuilder let start: () -> Start
    @ViewBuilder let end: () -> End
    var body: some View {
        HStack(spacing: L > 620 ? 22 : 14) {
            start().font(.system(size: 16, weight: .bold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7).frame(width: 52, alignment: .leading)
            Cover(item.thumbnail, (rh * 0.74).rounded(), radius: 11)
            FitText(text: item.title, size: rh * 0.62, colour: colour).frame(maxWidth: .infinity, alignment: .leading)
            if L > 560 { Text(item.artistLine).letters(14, .semibold).lineLimit(1).frame(maxWidth: 130, alignment: .trailing).fixedSize(horizontal: true, vertical: false) }
            end().font(.system(size: 13, weight: .semibold).monospacedDigit()).lineLimit(1).frame(minWidth: 34, alignment: .trailing)
            if let grip { Icon("grip", 17).foregroundStyle(grip) }
        }.paint(small).padding(.leading, 32).padding(.trailing, grip == nil ? 30 : 26).frame(width: L, height: rh)
    }
}

/// The clock time a song of the queue starts, looked at again every minute.
private struct StartTime: View {
    /// Seconds between the end of this song and the start of that one.
    let after: Double?
    var body: some View {
        TimelineView(.everyMinute) { now in
            let clock = PlayerController.shared.clock
            Text(after.map { (max(now.date, Date()) + max(0, clock.duration - clock.now()) + $0).formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()) } ?? "")
        }
    }
}

/// The title you picked on a page. It opens in the coloured side of the window.
@MainActor
final class SetlistPick: ObservableObject {
    static let shared = SetlistPick()
    @Published var item: MediaItem?
}
