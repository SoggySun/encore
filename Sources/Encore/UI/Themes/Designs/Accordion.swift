// Accordion: one card is open, the others stand folded beside it. Click a folded card and it opens.
// The mock-up it follows is branding/themes/Accordion/theme.js.

import SwiftUI

final class AccordionDesign: ThemeDesign {
    override var round: CGFloat { 16 }

    // MARK: Pieces

    /// The first line of a page: its name, a few words, and buttons at the end.
    private func head(_ name: String, _ sub: String, _ w: CGFloat, right: AnyView = AnyView(EmptyView())) -> some View {
        HStack(spacing: 14) {
            Text(name).letters(22, .bold).lineLimit(1).layoutPriority(1)
            Text(sub).letters(14).foregroundStyle(t.dim).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            right
        }.paint(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }

    /// A row of cards over the whole width `w`, `h` high. `lines` is how many lines the open card has for songs.
    private func cards(_ list: [AccordionCard], _ w: CGFloat, _ h: CGFloat, lines: Int = 1) -> some View {
        AccordionFolds(ids: list.map(\.id), W: w - 40, h: h, n: accordionFolds(w)) { j, ow in
            AccordionOpen(card: list[j], w: ow, h: h, lines: lines, t: self.t)
        } fold: { j, c in AccordionFold(card: list[j], w: c, h: h, t: self.t) }.padding(.horizontal, 20)
    }
    /// How many lines for songs a large card has room for.
    private func lines(_ h: CGFloat) -> Int { Int(clamp(1, ((h - 330) / 42).rounded(.down) + 1, 5)) }
    /// How high the rows further down are.
    private func low(_ h: CGFloat) -> CGFloat { clamp(300, h * 0.44, 430) }

    /// A section with its heading.
    private func part(_ s: PageSection, _ w: CGFloat, _ H: CGFloat, _ body: @escaping () -> AnyView) -> [PageRow] {
        [PageRow(s.id + ".title", 28, gap: 14) {
            SectionHead(section: s, t: self.t) { HStack(alignment: .firstTextBaseline, spacing: 12) { self.title(s.title); Text(s.note ?? "").letters(14).foregroundStyle(self.t.dim) } }.frame(width: w - 56).padding(.horizontal, 28)
        }, PageRow(s.id, H, gap: 40) { body() }]
    }
    /// The sections below the large cards: covers and people as cards that fold, songs as a plain list.
    private func rest(_ list: [PageSection?], _ w: CGFloat, _ h: CGFloat, songs most: Int = 10, line: Bool = false) -> [PageRow] {
        list.compactMap { $0 }.filter { !$0.items.isEmpty }.flatMap { s -> [PageRow] in
            switch s.kind {
            case .songs where !s.ranked || s.id != "charts": return part(s, w, 290) { self.plainSongs(s, w - 56, line: line, most: most).padding(.horizontal, 28).any() }
            case .moods: let H = clamp(250, h * 0.34, 340); return part(s, w, H) { self.moodRow(s.items, w - 40, H).padding(.horizontal, 20).any() }
            default: return part(s, w, low(h)) { self.cards(self.made(s), w, self.low(h), lines: s.kind == .people ? 0 : 1).any() }
            }
        }
    }
    /// The items of a section as cards. Songs of a chart get their number.
    private func made(_ s: PageSection) -> [AccordionCard] { s.items.enumerated().map { k, i in AccordionCard(i, list: s.all ?? s.items, rank: s.ranked ? s.start + k + 1 : nil) } }

    private func moodRow(_ items: [MediaItem], _ W: CGFloat, _ h: CGFloat) -> some View {
        AccordionFolds(ids: items.map(\.id), W: W, h: h, n: accordionFolds(W + 40)) { j, ow in AccordionMood(item: items[j], k: j, w: ow, h: h, open: true, t: self.t) }
            fold: { j, c in AccordionMood(item: items[j], k: j, w: c, h: h, open: false, t: self.t) }
    }

    // MARK: The kit

    /// Rows of cards. Every row has one that is open.
    private func rows(_ s: PageSection, _ W: CGFloat, _ h: CGFloat) -> AnyView {
        let n = accordionFolds(W + 56), all = made(s), shown = Array(all.prefix(whole(s, n + 1).count))
        return VStack(spacing: 14) {
            ForEach(Array(stride(from: 0, to: shown.count, by: n + 1)), id: \.self) { i in
                let row = Array(shown[i..<min(i + n + 1, shown.count)])
                AccordionFolds(ids: row.map(\.id), W: W, h: h, n: n) { j, ow in AccordionOpen(card: row[j], w: ow, h: h, lines: 0, t: self.t) }
                    fold: { j, c in AccordionFold(card: row[j], w: c, h: h, t: self.t) }
            }
        }.any()
    }
    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { rows(s, W, 300) }
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView { rows(s, W, 270) }

    /// Songs upright: in every column one strip is open and the others are folded.
    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 820 && s.items.count > 1 ? 2 : 1, half = Int(ceil(Double(s.items.count) / Double(n)))
        return HStack(alignment: .top, spacing: 14) {
            ForEach(0..<n, id: \.self) { c in
                AccordionSongs(section: s, range: c * half..<min(s.items.count, (c + 1) * half), w: columnWidth(W, n, 14), names: W > 560, t: self.t)
            }
        }.any()
    }

    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = accordionFolds(W + 56) + 1, more = Array(s.items.dropFirst(n))
        return VStack(spacing: 14) {
            self.moodRow(Array(s.items.prefix(n)), W + 16, 320).padding(.horizontal, -8)
            if !more.isEmpty { Columns(items: more, n: columns(W, 210, 3, 6), gap: 12, W: W) { m, _, _ in MoodCard(item: m, h: 104, t: self.t) } }
        }.any()
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView { top(c, beside: [], w, h) }
    /// The top of a playlist: it is the open card, and what is in it stands folded beside it.
    private func top(_ c: TopContent, beside items: [MediaItem], _ w: CGFloat, _ h: CGFloat) -> AnyView {
        VStack(spacing: 0) {
            head(c.small, w, right: AccordionTools(c: c, t: t).any())
            cards([AccordionCard(c, head: c.sub)] + items.map { AccordionCard($0, list: items) }, w, clamp(300, h * 0.46, 440), lines: 0)
        }.any()
    }
    private func head(_ name: String, _ w: CGFloat, right: AnyView = AnyView(EmptyView())) -> some View { head(name, "", w, right: right) }

    /// A folded card on its own, behind the sign-in window.
    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView {
        AccordionFold(card: AccordionCard(item, list: [item]), w: s, h: s * 2.1, loose: true, t: t).any()
    }

    /// Two sheets that look out behind a window, like the folds of a paper screen.
    private func sheets(_ cover: NSColor, _ out: CGFloat, _ down: CGFloat, _ part: CGFloat, _ radius: CGFloat) -> some View {
        ZStack {
            ForEach([2, 1], id: \.self) { k in
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(self.t.calm(cover, 0.05).mixed(with: self.t.dark ? .black : .white, part * CGFloat(k)).color)
                    .padding(.horizontal, -out * CGFloat(k)).padding(.vertical, down * CGFloat(k))
            }
        }
    }
    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        inner.frame(width: W).background(t.panel(cover).color).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).shadow(color: .black.opacity(0.42), radius: 40, y: 30)
            .background { sheets(cover, 11, 14, 0.2, 18) }.paint(t.ink).any()
    }
    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 30, y: 24)
            .background { WithCover(PlayerController.shared.current?.asItem.thumbnail) { c in self.sheets(c, 26, 22, 0.16, 20) } }.any()
    }

    /// Encore's own card is open between the folded covers of your music.
    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let c = w / 9.2, covers = accordionCovers()
        return HStack(spacing: 10) {
            ForEach(0..<7, id: \.self) { k in
                let far = CGFloat(abs(k - 3))
                if k == 3 {
                    VStack(spacing: h * 0.04) { AppMark(size: c * 1.2); Poster("Encore", c * 0.72).foregroundStyle(self.t.white) }
                        .frame(width: c * 2.6, height: h * 0.7).background(self.t.deep.color).clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous)).shadow(color: .black.opacity(0.36), radius: 30, y: 26)
                } else {
                    Group { if covers.isEmpty { self.t.word(k).opacity(0.8) } else { Cover(covers[k % covers.count], c * 0.72, h * (0.7 - 0.09 * far)) } }
                        .frame(width: c * 0.72, height: h * (0.7 - 0.09 * far)).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).opacity(1 - 0.18 * far)
                }
            }
        }.frame(width: w, height: h).any()
    }

    // MARK: Pages

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let H = h - 172, list = opening(c.lead, c.first)
        let top = list.isEmpty ? [] : [PageRow("head", 72, gap: 0) { self.head(c.first?.title ?? "Home", c.first?.note ?? "", w).frame(height: 72) }, PageRow("cards", H, gap: 40) { self.cards(list, w, H, lines: self.lines(H)) }]
        return top + rest([c.again, c.quick, c.moods] + c.sections, w, h)
    }

    /// The page's own opening, then the covers that follow it. Nothing is shown twice.
    private func opening(_ lead: TopContent?, _ s: PageSection?) -> [AccordionCard] {
        let items = s?.items ?? [], own = items.first { $0.title == lead?.title } ?? lead?.item
        return (lead.map { [AccordionCard($0, head: $0.sub.isEmpty ? $0.small : $0.sub, item: own)] } ?? []) + items.filter { $0.id != own?.id }.map { AccordionCard($0, list: items) }
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let H = h - 172, new = opening(c.lead, c.new)
        let top = new.isEmpty ? [] : [PageRow("head", 74, gap: 0) { self.head(c.new?.title ?? "Explore", c.new?.note ?? "", w, right: self.seeAll(c.new)) },
                                      PageRow("cards", H, gap: 40) { self.cards(new, w, H, lines: self.lines(H)) }]
        var charts = c.charts; charts?.ranked = true; charts?.kind = .cards
        return top + rest([charts, c.moods] + c.sections, w, h)
    }
    private func seeAll(_ s: PageSection?) -> AnyView {
        guard let more = s?.more else { return AnyView(EmptyView()) }
        return Button("See all", action: more).buttonStyle(Lively()).letters(14, .semibold).foregroundStyle(t.dim).any()
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let H = h - 172, all = (c.playlists?.items ?? []).filter { $0.browseId != "VLLM" }
        let liked = AccordionCard(c.liked, head: c.liked.sub, item: MediaItem(id: "VLLM", kind: .playlist, title: c.liked.title, subtitle: c.liked.sub, thumbnail: c.liked.url, playlistId: "LM", browseId: "VLLM"))
        let albums = PageSection(id: "albums", title: "Albums", kind: .cards, items: all.filter { $0.kind == .album })
        var uploads = c.uploads; uploads?.kind = .cards
        return [PageRow("head", 74, gap: 0) { self.head("Library", w, right: self.tools(c, w)) },
                PageRow("cards", H, gap: 40) { self.cards([liked] + all.filter { $0.kind != .album }.map { AccordionCard($0, list: []) }, w, H, lines: self.lines(H)) }]
            + rest([albums, c.artists, uploads], w, h)
    }
    /// The tabs of the library, with New playlist as far as there is room for it.
    private func tools(_ c: LibraryContent, _ w: CGFloat) -> AnyView {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { c.tabs; Pill(title: "New playlist", icon: "plus", fill: t.ink, text: t.page.color, small: true, action: c.newPlaylist) }.fixedSize()
            HStack(spacing: 12) { c.tabs; RoundButton(icon: "plus", label: "New playlist", fill: t.soft, action: c.newPlaylist) }.fixedSize()
            c.tabs
        }.layoutPriority(2).any()
    }

    /// The album is open and shows all its songs. More music stands folded beside it.
    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let beside = c.sections.filter { $0.kind == .cards }.flatMap(\.items), n = min(accordionFolds(w), beside.count), ow = accordionOpenWidth(w - 40, n), H = max(420, h - 176)
        let need = CGFloat(c.tracks.count) * 36 + 24, high = ow > 640 ? max(H, need) : 330 + need, roomy = (ow > 640 ? ow * 0.44 : ow) > 470
        return [PageRow("head", 74, gap: 0) { self.head("Album", w, right: roomy ? AnyView(EmptyView()) : AccordionTools(c: c.top, shuffles: false, t: self.t).any()) }, PageRow("cards", high, gap: 40) {
            AccordionFolds(ids: ["album"] + beside.map(\.id), W: w - 40, h: high, n: n) { j, ow in
                if j == 0 { AccordionAlbum(c: c, w: ow, h: high, screen: H, t: self.t) } else { AccordionOpen(card: AccordionCard(beside[j - 1], list: beside), w: ow, h: min(high, H), lines: 1, t: self.t) }
            } fold: { j, cw in
                AccordionFold(card: j == 0 ? AccordionCard(c.top, head: "", foot: "Album") : AccordionCard(beside[j - 1], list: beside), w: cw, h: high, seen: min(high, h - 190), t: self.t)
            }.padding(.horizontal, 20)
        }] + rest(c.sections, w, h)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let H = h - 172, albums = c.albums?.items ?? []
        let own = AccordionCard(c.top, head: c.top.small.isEmpty ? c.top.sub : c.top.small, songs: c.songs?.items ?? [], all: c.songs?.more)
        var songs = c.songs; songs?.ranked = true; songs?.more = c.songs?.more
        return [PageRow("head", 74, gap: 0) { self.head("Artist", w, right: AccordionTools(c: c.top, t: self.t).any()) },
                PageRow("cards", H, gap: 40) { self.cards([own] + albums.map { AccordionCard($0, list: albums) }, w, H, lines: self.lines(H)) }]
            + rest([songs, c.albums] + c.sections, w, h)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let H = h - 176, beside = c.sections.filter { $0.kind == .cards }.flatMap(\.items)
        let field = PageRow("field", 78, gap: 0) { c.field }
        guard let top = c.top else { return [field] + rest([c.songs] + c.sections, w, h, songs: 20, line: true) }
        let own = AccordionCard(top, head: top.sub, songs: top.round || c.topItem?.kind == .artist ? c.songs?.items ?? [] : [], all: c.songs?.more, item: c.topItem)
        return [field, PageRow("cards", H, gap: 40) { self.cards([own] + beside.map { AccordionCard($0, list: beside) }, w, H, lines: self.lines(H)) }]
            + rest([c.songs] + c.sections, w, h, songs: 8, line: true)
    }

    /// A card for every part. The one you click folds out right below its row.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, n = W > 1100 ? 5 : 3, cw = columnWidth(W, n, 12), at = c.parts.firstIndex(of: c.chosen) ?? 0
        return VStack(spacing: 0) {
            head("Settings", w).padding(.bottom, 4)
            VStack(spacing: 12) {
                ForEach(Array(stride(from: 0, to: c.parts.count, by: n)), id: \.self) { r in
                    HStack(spacing: 12) { ForEach(c.parts[r..<min(r + n, c.parts.count)]) { p in self.settingsCard(p, c, cw) } }.frame(width: W, alignment: .leading)
                    if at / n == r / n {
                        VStack(alignment: .leading, spacing: 8) { FitText(text: c.chosen.rawValue, size: 54, colour: self.t.white); c.controls.frame(width: W - 56, alignment: .leading) }
                            .padding(.top, 22).padding(.horizontal, 28).padding(.bottom, 14).frame(width: W, alignment: .leading).paint(self.t.white).environment(\.colorScheme, .dark)
                            .background {
                                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(self.t.deep.color).overlay(alignment: .topLeading) {
                                    // The corner that points at the chosen card.
                                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(self.t.deep.color).frame(width: 24, height: 24).rotationEffect(.degrees(45)).offset(x: CGFloat(at % n) * (cw + 12) + cw / 2 - 12, y: -10)
                                }
                            }.padding(.top, 8).padding(.bottom, 8)
                    }
                }
            }
        }.frame(width: w).any()
    }
    private func settingsCard(_ p: SettingsView.Section, _ c: SettingsContent, _ w: CGFloat) -> some View {
        let on = p == c.chosen
        return Button { withAnimation(Motion.panel) { c.choose(p) } } label: {
            HStack(spacing: 12) {
                Icon(p.rawValue).frame(width: 42, height: 42).foregroundStyle(on ? .ink : self.t.white).background(on ? self.t.whiteFill : self.t.deep.color, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.short).letters(16, .bold).lineLimit(1)
                    if w > 215 { Text(about(p)).letters(13).opacity(0.85).lineLimit(1) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(on ? self.t.white : self.t.ink).padding(.horizontal, 14).frame(width: w, height: 78)
            .background(on ? self.t.deep.color : self.t.soft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }.buttonStyle(Lively()).accessibilityAddTraits(on ? .isSelected : [])
    }
    /// What is in a part of Settings, in a few words.
    private func about(_ p: SettingsView.Section) -> String {
        switch p {
        case .appearance: return "Theme, colour, sidebar"
        case .lyrics: return "Source, size, effects"
        case .playback: return "Autoplay, crossfade"
        case .extensions: return "Your add-ons"
        case .home: return "Speed Dial, moods"
        case .general: return "Menu bar, start screen"
        case .shortcuts: return "Keys for everything"
        case .account: return "Sign out, history"
        case .about: return "Version, updates"
        }
    }

    override func listing(_ name: String, sub: String, right: AnyView, top: TopContent?, _ parts: [PageSection], _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        guard let top else { return super.listing(name, sub: sub, right: right, top: nil, parts, w, h) }
        // Each cover once, so a playlist full of one album doesn't show the same picture six times.
        var seen: Set<URL?> = [top.url]
        let beside = Array((parts.first?.items ?? []).filter { $0.title != top.title && seen.insert($0.thumbnail).inserted }.prefix(6))
        return [PageRow("head", 74 + clamp(300, h * 0.46, 440), gap: 30) { self.top(top, beside: beside, w, h) }] + parts.flatMap { section($0, w) }
    }

    // MARK: The full-screen player

    /// The song that plays is the open card. The next ones stand folded beside it; a click plays them.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 86, n = min(accordionFolds(w), c.next.count), cw = accordionFoldWidth(w - 40), ow = accordionOpenWidth(w - 40, n), W = ow - 64, bh = BigBoard.height(W), back = t.calm(c.cover, 0.05).color
        return Board(w: w, h: h) {
            HStack(spacing: 12) {
                Board(w: ow, h: H) {
                    back
                    Cover(c.url, ow, H - bh - 40, focus: 0.32).mask(accordionFade(0.45, 0.98))
                    VStack(alignment: .leading, spacing: 0) {
                        FitText(text: c.item.title, size: min(150, H * 0.16), colour: self.t.white).padding(.leading, -4)
                        Text(c.item.artistLine).letters(18, .semibold).lineLimit(1).padding(.bottom, 20)
                        BigBoard(W: W, fill: self.t.whiteFill, sign: .ink, t: self.t)
                    }.at(32, 0, w: W, h: H - 28, .bottomLeading)
                }.paint(self.t.white).background(back).clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous)).shadow(color: .black.opacity(0.34), radius: 25, y: 18)
                ForEach(c.next.prefix(n)) { g in QueueButton(item: g) { AccordionFold(card: AccordionCard(g, list: [], foot: ""), w: cw, h: H, t: self.t) } }
            }.at(20, 64)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// Three calm lines beside the cover, which is folded like a paper screen.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, beside = w > 860, s = beside ? min(w * 0.3, H * 0.7) : 0, left = clamp(40, w * 0.045, 90)
        let x = beside ? left + s + clamp(40, w * 0.05, 100) : 40, W = w - x - 40, z = clamp(30, min(H * 0.15, W * 0.118), 100)
        return Board(w: w, h: h) {
            if beside { AccordionScreen(url: c.url, s: s).at(left, 66 + (H - s) / 2) }
            CalmLyrics(size: z, gap: z * 0.56).at(x, 66 - z * 0.05, w: W, h: H, .leading)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// The next song is open, the ones after it are folded in the order they play. They scroll sideways.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 40, H = h - 226, cw = clamp(64, W * 0.055, 84), ow = clamp(250, W * 0.36, 520)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            QueueHead(W: w - 56, t: self.t).at(28, 68)
            if let first = c.next.first {
                HStack(spacing: 8) {
                    WithCover(first.thumbnail) { cover in
                        Board(w: ow, h: H) {
                            self.t.calm(cover, 0.05).color
                            Cover(first.thumbnail.map { Thumbs.upscale($0, size: 900) }, ow, max(0, H - 120), focus: 0.4).mask(accordionFade(0.45, 0.98))
                            VStack(alignment: .leading, spacing: 0) {
                                NextIn().letters(14, .semibold)
                                FitText(text: first.title, size: min(84, H * 0.19), colour: self.t.white).padding(.top, 2).padding(.leading, -2)
                                Text(first.artistLine).letters(14, .semibold).lineLimit(1).padding(.bottom, 14)
                                ViewThatFits(in: .horizontal) {
                                    NextButtons(item: first, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.white)
                                    NextButtons(item: first, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.white, small: true)
                                }
                            }.at(26, 0, w: ow - 52, h: H - 22, .bottomLeading)
                        }.paint(self.t.white).clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous)).shadow(color: .black.opacity(0.28), radius: 20, y: 14)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 8) {
                            ForEach(Array(c.next.dropFirst().enumerated()), id: \.element.id) { k, g in
                                QueueButton(item: g) { AccordionFold(card: AccordionCard(g, list: [], foot: accordionLength(g)), w: cw, h: H, number: "\(k + 2)", numberSize: 30, word: 0.42, t: self.t) }
                            }
                        }.padding(.trailing, 40)
                    }
                    .frame(width: max(0, W - ow - 8), height: H)
                    .mask(HStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 60) })
                }.at(20, 122)
            }
        }.paint(t.ink).any()
    }

    // MARK: The small players

    /// A few of the next songs as narrow folds.
    private func slats(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(c.next.prefix(3)) { g in
            QueueButton(item: g) {
                WithCover(g.thumbnail) { cover in
                    Cover(g.thumbnail, w, h * 0.55).mask(accordionFade(0.4, 0.94)).frame(width: w, height: h, alignment: .top).background(self.t.calm(cover, 0.05).color)
                }.clipShape(RoundedRectangle(cornerRadius: min(18, w * 0.34), style: .continuous))
            }
        }
    }

    override func tall(_ c: NowContent) -> AnyView {
        Board(w: 300, h: 466) {
            self.t.calm(c.cover, 0.05).color
            ZStack {
                Cover(c.url, 300)
                HStack(spacing: 0) { ForEach(0..<4, id: \.self) { k in LinearGradient(colors: k % 2 == 1 ? [.black.opacity(0.3), .black.opacity(0.04)] : [.white.opacity(0.12), .black.opacity(0.08)], startPoint: .leading, endPoint: .trailing) } }
            }.frame(width: 300, height: 300).mask(accordionFade(0.62, 1))
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 50, colour: self.t.white).padding(.leading, -2)
                Text(c.item.artistLine).letters(14, .semibold).lineLimit(1).padding(.bottom, 14)
                TimeLine(h: 6, faint: 0.24)
                HStack { SongTime(); Spacer(); SongTime(left: true) }.letters(12, .semibold).padding(.top, 7)
                Trio(s: 52, fill: self.t.whiteFill, sign: .ink, gap: 0, more: true).padding(.top, 8)
            }.at(22, 274, w: 256)
        }.clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)).paint(t.white).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        HStack(spacing: 6) {
            Board(w: 288, h: 92) {
                self.t.calm(c.cover, 0.05).color
                Cover(c.url, 128, 92).mask(LinearGradient(stops: [.init(color: .black, location: 0.45), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.item.title, size: 25, colour: self.t.white)
                    Text(c.item.artistLine).letters(13).lineLimit(1).padding(.top, 2).padding(.bottom, 9)
                    TimeLine(h: 5, faint: 0.24)
                }.at(92, 14, w: 76)
                Trio(s: 42, fill: self.t.whiteFill, sign: .ink, gap: 0).at(172, 25)
            }.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            slats(c, 26, 92)
        }.frame(width: 384).paint(t.white).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        HStack(spacing: 6) {
            Board(w: 214, h: 142) {
                self.t.calm(c.cover, 0.05).color
                Cover(c.url, 214, 142, focus: 0.36).mask(accordionFade(0.35, 0.95))
                VStack(alignment: .leading, spacing: 0) { FitText(text: c.item.title, size: 38, colour: self.t.white); Text(c.item.artistLine).letters(13, .semibold).lineLimit(1) }.at(14, 76, w: 188)
            }.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            slats(c, 28, 142)
        }.padding(.top, 12).frame(width: 340).paint(t.white).any()
    }

    /// The whole player is one sheet, folded six times.
    override func land(_ c: NowContent) -> AnyView {
        let p: CGFloat = 120, back = t.calm(c.cover, 0.05).color
        return Board(w: 720, h: 316) {
            ForEach(0..<6, id: \.self) { k in
                Board(w: p + 0.5, h: 316) {
                    back
                    Cover(c.url, p * 3.4, 356, focus: 0.45).mask(LinearGradient(stops: [.init(color: .black, location: 0.66), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)).at(-CGFloat(k) * p, -20)
                    LinearGradient(colors: k % 2 == 1 ? [.black.opacity(0.3), .black.opacity(0.06)] : [.white.opacity(0.1), .black.opacity(0.12)], startPoint: .leading, endPoint: .trailing).frame(width: p + 0.5)
                }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: k == 0 ? 16 : 0, bottomLeadingRadius: k == 0 ? 16 : 0, bottomTrailingRadius: k == 5 ? 16 : 0, topTrailingRadius: k == 5 ? 16 : 0))
                .transformEffect(accordionLean(k % 2 == 1 ? -4 : 4, p)).at(CGFloat(k) * p, 0)
            }
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 70, colour: self.t.white).padding(.leading, -2)
                Text(c.item.artistLine).letters(17, .semibold).lineLimit(1).padding(.bottom, 18)
                TimeLine(h: 7, faint: 0.24)
                Trio(s: 62, fill: self.t.whiteFill, sign: .ink, gap: 18).frame(maxWidth: .infinity).padding(.top, 18)
            }.at(392, 0, w: 290, h: 316, .leading)
        }.paint(t.white).any()
    }
}

// MARK: - Sums

/// How many folded cards fit beside the open one.
private func accordionFolds(_ w: CGFloat) -> Int { w > 1220 ? 5 : w > 900 ? 4 : w > 700 ? 3 : 2 }
/// How wide a folded card is in a row `W` wide, and what is left for the open one beside `n` of them.
private func accordionFoldWidth(_ W: CGFloat) -> CGFloat { clamp(82, W * 0.085, 116) }
private func accordionOpenWidth(_ W: CGFloat, _ n: Int) -> CGFloat { W - CGFloat(n) * (accordionFoldWidth(W) + 12) }
/// A picture that runs out downwards.
private func accordionFade(_ from: CGFloat, _ to: CGFloat) -> LinearGradient {
    LinearGradient(stops: [.init(color: .black, location: from), .init(color: .clear, location: to)], startPoint: .top, endPoint: .bottom)
}
/// Leans a slice `w` wide, so that its right edge stands lower than its left one.
private func accordionLean(_ degrees: CGFloat, _ w: CGFloat) -> CGAffineTransform {
    let lean = tan(degrees * .pi / 180)
    return CGAffineTransform(a: 1, b: lean, c: 0, d: 1, tx: 0, ty: -lean * w / 2)
}
@MainActor private func accordionLength(_ i: MediaItem) -> String { (i.duration ?? i.videoId.flatMap { DurationCache.shared.duration($0) }).map { formatTime($0) } ?? "" }

/// Covers of your own music: from Home, or from what you played last while Home isn't there yet.
@MainActor private func accordionCovers() -> [URL] {
    let model = AppModel.shared, played = PlayStats.shared.recent(8).compactMap(\.asItem.thumbnail)
    return !model.moodArt.isEmpty ? model.moodArt : !played.isEmpty ? played : model.moodCovers.sorted { $0.key < $1.key }.map(\.value)
}

// MARK: - Cards

/// What stands on a card.
@MainActor private struct AccordionCard: Identifiable {
    let id: String
    let title: String
    /// The small words over the title, and the ones at the foot of the folded card.
    let head: String, foot: String
    let url: URL?
    /// Songs to list on the open card.
    var songs: [MediaItem] = []
    /// What the last line opens, and its words.
    var all: (words: String, open: () -> Void)?
    /// Its number in a chart.
    var rank: Int?
    /// What it is, for the menu and to see whether it plays.
    var item: MediaItem?
    let play: () -> Void

    init(_ i: MediaItem, list: [MediaItem], rank: Int? = nil, foot: String? = nil) {
        id = i.id; title = i.title; url = i.thumbnail; item = i; self.rank = rank
        let song = i.videoId != nil, maker = song ? i.artistLine : i.maker
        // "Album by Lorde", but "Album, 2020" and "Playlist, Your playlist".
        let named = maker.isEmpty || i.kindName.isEmpty || maker == i.kindName ? (maker.isEmpty ? i.kindName : maker) : i.kindName + (maker.first!.isNumber || maker.hasPrefix("You") ? ", " : " by ") + maker
        head = rank.map { "Number \($0), \(maker)" } ?? (i.kind == .artist ? "Artist" : song ? maker : named)
        self.foot = foot ?? (rank != nil || i.kind == .artist ? "" : song ? accordionLength(i) : i.kindName)
        if !song { all = ("Open " + (i.kindName.isEmpty ? "" : i.kindName.lowercased()), { AppModel.shared.open(i) }) }
        play = {
            let player = PlayerController.shared, tracks = list.compactMap(\.track)
            if let at = tracks.firstIndex(where: { $0.videoId == i.videoId }), song, tracks.count > 1 { player.play(tracks: tracks, startAt: at) } else { player.play(i) }
        }
    }

    init(_ c: TopContent, head: String, foot: String? = nil, songs: [MediaItem] = [], all more: (() -> Void)? = nil, item: MediaItem? = nil) {
        id = "top"; title = c.title; self.head = head; self.foot = foot ?? item?.kindName ?? ""; url = c.url; self.songs = songs; self.item = item; play = c.actions.play
        if let more { all = ("All songs", more) } else if let item, item.videoId == nil { all = (item.kind == .artist ? "Open artist" : "All songs", { AppModel.shared.open(item) }) }
        else if let named = c.actions.named, named.title == "Open" { all = ("Open", named.action) }
    }

    /// A click on the open card opens it; a song plays.
    func press() { if let all { all.open() } else { play() } }
}

/// One open card and `n` folded ones. A click on a folded card opens it, and the ones after it follow.
private struct AccordionFolds<Open: View, Fold: View>: View {
    let ids: [String]
    let W: CGFloat, h: CGFloat
    let n: Int
    @ViewBuilder let open: (Int, CGFloat) -> Open
    @ViewBuilder let fold: (Int, CGFloat) -> Fold
    @State private var chosen: String?
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let count = ids.count, at = chosen.flatMap { ids.firstIndex(of: $0) } ?? 0, n = min(self.n, count - 1)
        let order = count == 0 ? [] : (0...max(0, n)).map { (at + $0) % count }, c = accordionFoldWidth(W), ow = accordionOpenWidth(W, max(0, n))
        HStack(alignment: .top, spacing: 12) {
            ForEach(order.map { Place(id: ids[$0], j: $0) }) { p in
                ZStack(alignment: .topLeading) {
                    if p.j == at { open(p.j, ow).transition(.opacity) } else {
                        Button { withAnimation(still ? nil : Motion.panel) { chosen = p.id } } label: { fold(p.j, c).contentShape(Rectangle()) }.buttonStyle(Lively()).transition(.opacity)
                    }
                }.frame(width: p.j == at ? ow : c, height: h, alignment: .topLeading)
            }
        }.frame(width: W, height: h, alignment: .topLeading)
    }
    private struct Place: Identifiable { let id: String; let j: Int }
}

/// A folded card: the cover at the top, the title from the bottom up.
private struct AccordionFold: View {
    let card: AccordionCard
    let w: CGFloat, h: CGFloat
    /// How much of a very tall card the window shows: the picture and the title stay within that.
    var seen: CGFloat? = nil
    var number: String? = nil, numberSize: CGFloat? = nil
    var word: CGFloat = 0.45
    /// On its own: always the same corners, and no small line below.
    var loose = false
    let t: Tones
    var body: some View {
        let number = number ?? card.rank.map(String.init), large = numberSize == nil, seen = seen ?? h
        WithCover(card.url) { cover in
            let back = t.calm(cover, 0.05).color
            Board(w: w, h: h) {
                back
                Cover(card.url, w, seen * (number != nil && large ? 0.62 : 0.55), symbol: card.item?.kind == .artist ? "person.fill" : "music.note").mask(accordionFade(number != nil && large ? 0.3 : 0.4, 0.94))
                if let number {
                    // Dark behind the number, so it can be read on every cover.
                    LinearGradient(stops: [.init(color: .black.opacity(large ? 0.8 : 0.6), location: large ? 0.45 : 0), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: large ? w * 1.15 : 90)
                    Poster(number, numberSize ?? w * 0.6).shadow(color: .black.opacity(0.65), radius: 6, y: 1).at(0, large ? 10 : 12, w: w)
                }
                AccordionWord(text: card.title, size: w * (number != nil && large ? 0.4 : word), w: w, h: seen, shade: back, colour: t.white)
                Text(loose ? "" : card.foot).font(.system(size: 13, weight: .semibold).monospacedDigit()).lineLimit(1).at(4, 0, w: w - 8, h: h - (numberSize == nil ? 18 : 16), .bottom)
            }.paint(t.white).clipShape(RoundedRectangle(cornerRadius: loose ? 26 : w * 0.25, style: .continuous))
        }
        .accessibilityElement().accessibilityLabel(card.title)
    }
}

/// A title that is read from the bottom up.
private struct AccordionWord: View {
    let text: String
    let size: CGFloat, w: CGFloat, h: CGFloat
    /// The colour of the card, as a soft edge around the letters.
    let shade: Color
    let colour: Color
    var body: some View {
        let long = h * 0.62
        FitText(text: text, size: size, colour: colour).shadow(color: shade, radius: 3).shadow(color: shade, radius: 7).padding(.leading, 4).frame(width: long, height: w, alignment: .leading)
            .rotationEffect(.degrees(-90)).frame(width: w, height: long).at(0, h - 48 - long)
    }
}

/// The open card: the cover, its title large, a play button, and lines for its songs.
private struct AccordionOpen: View {
    let card: AccordionCard
    let w: CGFloat, h: CGFloat
    /// How many lines there is room for. The last one opens the whole list.
    let lines: Int
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    @ObservedObject private var opened = OpenSongs.shared

    /// The songs of this card: its own, or the album's as soon as they are here.
    private var list: [MediaItem] { card.songs.isEmpty ? opened.songs(of: card.item) : card.songs }

    var body: some View {
        let songs = Array(list.prefix(max(0, card.all == nil ? lines : lines - 1))), last = card.all != nil && lines > 0
        let low = CGFloat(songs.count + (last ? 1 : 0)) * 42
        WithCover(card.url) { cover in
            let back = t.calm(cover, 0.05).color
            Board(w: w, h: h) {
                back
                Cover(card.url.map { Thumbs.upscale($0, size: 1200) }, w, h - low + 4, focus: 0.3, symbol: card.item?.kind == .artist ? "person.fill" : "music.note").mask(accordionFade(0.25, 0.8))
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(card.head).letters(14, .semibold).lineLimit(1).shadow(color: back, radius: 5).shadow(color: back, radius: 2)
                            FitText(text: card.title, size: min(92, w * 0.15, h * 0.2), colour: t.white).padding(.top, 4).padding(.bottom, 6).padding(.leading, -2)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        disc(clamp(46, h * 0.09, 58)).padding(.bottom, 12)
                    }
                    ForEach(songs) { g in song(g) }
                    if last, let all = card.all { line { HStack { Text(card.songs.isEmpty && !songs.isEmpty ? opened.words(for: card.item) : all.words).letters(14, .semibold); Spacer(); Icon("fwd") } } action: { all.open() } }
                }.at(26, 0, w: w - 52, h: h - 12, .bottomLeading)
            }
            .paint(t.white).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)).shadow(color: .black.opacity(0.28), radius: 20, y: 14)
        }
        .animation(Motion.panel, value: songs.count)
        .task(id: card.item?.id) { if lines > 1, card.songs.isEmpty { await opened.load(card.item) } }
        .contentShape(Rectangle()).onTapGesture { card.press() }
        .contextMenu { if let item = card.item { ItemMenu(item: item) } }
        .accessibilityElement(children: .contain).accessibilityLabel(card.title).accessibilityAction(named: "Open") { card.press() }
    }

    /// Whether this card's song, or one of its album, plays.
    private var current: Bool {
        guard let now = player.current, let item = card.item else { return false }
        return item.videoId != nil ? item.videoId == now.videoId : item.kind == .album && now.album?.name == item.title
    }
    private func disc(_ s: CGFloat) -> some View {
        let on = current && player.isPlaying
        return Button { if current { player.togglePlayPause() } else { card.play() } } label: { Icon(on ? "pause" : "play", s * 0.42).foregroundStyle(Color.ink).frame(width: s, height: s).background(t.whiteFill, in: Circle()).shadow(color: .black.opacity(0.2), radius: 6, y: 4).contentShape(Circle()) }
            .buttonStyle(Lively()).help(on ? "Pause" : "Play").accessibilityLabel((on ? "Pause " : "Play ") + card.title)
    }
    private func song(_ g: MediaItem) -> some View {
        ItemButton(item: g, list: list) { on in
            HStack(spacing: 10) {
                if on { Bars() }
                FitText(text: g.title, size: 14, letters: .plain(on ? .heavy : .bold), colour: t.white).frame(maxWidth: .infinity, alignment: .leading)
                Text(accordionLength(g)).font(.system(size: 14, weight: .semibold).monospacedDigit())
            }.frame(height: 42).overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.26)).frame(height: 1) }
        }
    }
    private func line<L: View>(@ViewBuilder _ label: () -> L, action: @escaping () -> Void) -> some View {
        Button(action: action) { label().frame(height: 42).overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.26)).frame(height: 1) }.contentShape(Rectangle()) }.buttonStyle(Lively())
    }
}

/// An open album: the cover on the left, all its songs on the right. In a narrow window one below the other.
private struct AccordionAlbum: View {
    let c: AlbumContent
    let w: CGFloat, h: CGFloat
    /// How much of it the window shows at once: the words stay within that.
    let screen: CGFloat
    let t: Tones
    var body: some View {
        let wide = w > 640, cw = wide ? w * 0.44 : w, ih = wide ? min(h, screen) : 330, list = wide ? w - cw - 26 : w - 32
        let rh = wide ? clamp(34, (h - 24) / CGFloat(max(1, c.tracks.count)) - 2, 46) : 34, high = CGFloat(c.tracks.count) * (rh + 2) - 2
        WithCover(c.top.url) { cover in
            Board(w: w, h: h) {
                t.calm(cover, 0.05).color
                Cover(c.top.url, cw, wide ? ih * 0.72 : ih, focus: 0.3).mask(accordionFade(0.45, 1))
                VStack(alignment: .leading, spacing: 0) {
                    Text(c.top.small).letters(14, .semibold).lineLimit(1)
                    FitText(text: c.top.title, size: min(96, cw * 0.2), colour: t.white).padding(.top, 4).padding(.bottom, 2).padding(.leading, -2)
                    Text(c.top.sub).letters(14).lineLimit(1).padding(.bottom, 16)
                    // Without room for all the buttons, the others stand in the first line of the page.
                    if cw > 470 { ActionRow(c: c.top, fill: t.whiteFill, text: .ink, fill2: t.veil, text2: t.white) } else { ViewThatFits(in: .horizontal) { pair(false); pair(true) } }
                }.at(26, 0, w: cw - 46, h: ih - (wide ? 26 : 8), .bottomLeading)
                VStack(spacing: 2) { ForEach(c.tracks.indices, id: \.self) { k in track(k, rh) } }.at(w - list - (wide ? 18 : 16), wide ? 13 : h - 12 - high, w: list)
            }.paint(t.white).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)).shadow(color: .black.opacity(0.28), radius: 20, y: 14)
        }
    }
    private func pair(_ small: Bool) -> some View {
        HStack(spacing: 9) {
            WhilePlaying(c: c.top) { c in Pill(title: c.playLabel, icon: c.playIcon, fill: t.whiteFill, text: .ink, small: small, action: c.actions.play) }
            if let shuffle = c.top.actions.shuffle { Pill(title: c.top.shuffleLabel, icon: "shuf", fill: t.veil, text: t.white, small: small, action: shuffle) }
        }.fixedSize()
    }
    private func track(_ k: Int, _ rh: CGFloat) -> some View {
        let g = c.tracks[k]
        return ItemButton(item: g, list: c.tracks) { on in
            HStack(spacing: 14) {
                Group { if on { Bars() } else { Text("\(k + 1)").font(.system(size: 14).monospacedDigit()) } }.frame(width: 24)
                FitText(text: g.title, size: 14, letters: .plain(on ? .heavy : .bold), colour: t.white).frame(maxWidth: .infinity, alignment: .leading)
                Length(item: g).opacity(on ? 1 : 0.85)
            }
            .padding(.leading, 8).padding(.trailing, 12).frame(height: rh)
            .background { if on { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.13)) } }
            .overlay(alignment: .top) { if k > 0 { Rectangle().fill(.white.opacity(0.16)).frame(height: 1) } }
        }
    }
}

/// A mood as an open or a folded card.
private struct AccordionMood: View {
    let item: MediaItem
    let k: Int
    let w: CGFloat, h: CGFloat
    let open: Bool
    let t: Tones
    @ObservedObject private var model = AppModel.shared
    var body: some View {
        let c = Moods.colour(item.title, tile: item.tileColor, t), text = t.on(c), icon = Moods.icon(item.title)
        if open {
            let s = h * 0.38, art = accordionCovers(), n = min(4, art.count, max(0, Int((w - 40) / (s + 12))))
            ItemButton(item: item, grows: 1) { _ in
                Board(w: w, h: h) {
                    MoodPicture(title: item.title, colour: c, clear: UnitPoint(x: -0.22, y: 0.5), full: UnitPoint(x: 0.6, y: 0.5))
                    FitText(text: item.title, size: min(110, h * 0.32), colour: text).at(26, 24, w: w - 118)
                    if let icon { Icon(icon, 46).at(w - 72, 24) }
                    // A few covers of your music, others for every mood.
                    HStack(spacing: 12) { ForEach(0..<n, id: \.self) { i in Cover(art[(k * 4 + i) % art.count], s, radius: 16) } }.at(26, h - 24 - s)
                }.paint(text).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        } else {
            Board(w: w, h: h) {
                MoodPicture(title: item.title, colour: c, clear: UnitPoint(x: 0.5, y: 0.92), full: UnitPoint(x: 0.5, y: 0.35))
                if let icon { Icon(icon, w * 0.4).at(w * 0.3, w * 0.24) }
                AccordionWord(text: item.title, size: w * 0.37, w: w, h: h, shade: .clear, colour: text)
            }.paint(text).clipShape(RoundedRectangle(cornerRadius: w * 0.25, style: .continuous)).accessibilityElement().accessibilityLabel(item.title)
        }
    }
}

// MARK: - Songs

/// A column of songs. One strip is open with its cover and buttons; a click on another opens that one.
private struct AccordionSongs: View {
    let section: PageSection
    let range: Range<Int>
    let w: CGFloat
    /// Whether there is room for the artist beside the title.
    let names: Bool
    let t: Tones
    @State private var chosen: String?
    @ObservedObject private var now = PlayerController.shared.now
    @ObservedObject private var likes = LikeStore.shared
    @Environment(\.playSong) private var playSong
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        // In a long list only the first part starts with an open strip.
        let open = chosen ?? (section.start == 0 ? section.items[range].first?.id : nil)
        VStack(spacing: 7) {
            ForEach(range, id: \.self) { k in
                let g = section.items[k]
                WithCover(g.thumbnail) { cover in
                    let back = t.calm(cover, 0.05)
                    if g.id == open { wide(g, k, back.color) } else { low(g, k, back.color) }
                }
                .contextMenu { ItemMenu(item: g, playlistContext: section.playlist.map { ($0.id, $0.editable) }) { section.playlist?.removed(g) } }
            }
        }.frame(width: w)
    }

    @ViewBuilder private func number(_ k: Int) -> some View { if section.ranked { Poster("\(section.start + k + 1)", 30).fixedSize().frame(width: 38) } }
    private func playing(_ g: MediaItem) -> Bool { g.videoId != nil && g.videoId == now.videoId }

    private func play(_ g: MediaItem) {
        let player = PlayerController.shared, tracks = (section.all ?? section.items).compactMap(\.track)
        if playing(g) { player.togglePlayPause(); return }
        guard g.videoId != nil else { AppModel.shared.open(g); return }
        if playSong?(g) == true { return }
        if let at = tracks.firstIndex(where: { $0.videoId == g.videoId }), tracks.count > 1 { player.play(tracks: tracks, startAt: at) } else { player.play(g) }
    }

    private func wide(_ g: MediaItem, _ k: Int, _ back: Color) -> some View {
        let on = playing(g) && now.isPlaying, length = accordionLength(g)
        return Board(w: w, h: 148) {
            back
            Cover(g.thumbnail.map { Thumbs.upscale($0, size: 700) }, w * 0.62, 148, focus: 0.38).mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.6)], startPoint: .leading, endPoint: .trailing)).at(w * 0.38, 0)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) { number(k); FitText(text: g.title, size: 38, colour: t.white) }
                Text(g.artistLine + (length.isEmpty ? "" : ", " + length)).letters(14, .semibold).lineLimit(1).padding(.bottom, 10)
                HStack(spacing: 8) {
                    Pill(title: on ? "Pause" : "Play", icon: on ? "pause" : "play", fill: t.whiteFill, text: .ink, small: true) { play(g) }
                    if let v = g.videoId {
                        let liked = likes.liked.contains(v)
                        RoundButton(icon: "like", label: liked ? "Remove like" : "Like", fill: .white.opacity(0.22)) { PlayerController.shared.setLike(liked ? .indifferent : .like, for: v) }.foregroundStyle(liked ? t.pill.color : t.white)
                    }
                }
            }.at(20, 0, w: w * 0.66 - 20, h: 148, .leading)
        }
        .paint(t.white).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.26), radius: 15, y: 12)
        .contentShape(Rectangle()).onTapGesture { play(g) }
    }

    private func low(_ g: MediaItem, _ k: Int, _ back: Color) -> some View {
        Button { withAnimation(still ? nil : Motion.panel) { chosen = g.id } } label: {
            HStack(spacing: 13) {
                number(k)
                FitText(text: g.title, size: 15, letters: .plain(.bold), colour: t.white).frame(maxWidth: .infinity, alignment: .leading)
                if names { Text(g.artistLine).letters(13).lineLimit(1).frame(maxWidth: w * 0.34, alignment: .trailing).fixedSize(horizontal: true, vertical: false) }
                if playing(g) { Bars() }
                Length(item: g)
            }
            .paint(t.white).padding(.leading, section.ranked ? 6 : 16).padding(.trailing, 18).frame(width: w, height: 50)
            .background { ZStack { back; Frost(url: g.thumbnail, k: k - range.lowerBound, n: range.count) } }
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(Lively()).accessibilityLabel("\(g.title), \(g.artistLine)").accessibilityAction(named: "Play") { play(g) }
    }
}

// MARK: - Small parts

/// The buttons of a playlist or an artist, small enough for the first line of the page. Play is on the card.
private struct AccordionTools: View {
    let c: TopContent
    var shuffles = true
    let t: Tones
    var body: some View {
        HStack(spacing: 8) {
            if shuffles, let shuffle = c.actions.shuffle { Pill(title: c.shuffleLabel, icon: "shuf", fill: t.soft, text: t.ink, small: true, action: shuffle) }
            if let n = c.actions.named { Pill(title: n.title, fill: t.soft, text: t.ink, small: true, action: n.action) }
            if let like = c.actions.like { RoundButton(icon: like.on ? "ok" : "plus", label: like.on ? "Remove from your library" : "Add to your library", fill: t.soft, action: like.action) }
            if let more = c.actions.more {
                Menu { more } label: { Icon("more").frame(width: 36, height: 36).background(t.soft, in: Circle()).contentShape(Circle()) }
                    .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().help("More").accessibilityLabel("More")
            }
        }.fixedSize()
    }
}

/// The cover folded like a paper screen: four slices that lean to and fro and meet at their edges.
private struct AccordionScreen: View {
    let url: URL?
    let s: CGFloat
    var body: some View {
        let p = s / 4
        Board(w: s, h: s) {
            ForEach(0..<4, id: \.self) { k in
                Board(w: p + 0.5, h: s) {
                    Cover(url, s).at(-CGFloat(k) * p, 0)
                    LinearGradient(colors: k % 2 == 1 ? [Color.black.opacity(0.38), Color.black.opacity(0.1)] : [Color.white.opacity(0.12), Color.black.opacity(0.14)], startPoint: .leading, endPoint: .trailing).frame(width: p + 0.5)
                }
                .clipped().transformEffect(accordionLean(k % 2 == 1 ? -5 : 5, p)).at(CGFloat(k) * p, 0)
            }
        }.compositingGroup().shadow(color: .black.opacity(0.34), radius: s * 0.08, y: s * 0.05)
    }
}
