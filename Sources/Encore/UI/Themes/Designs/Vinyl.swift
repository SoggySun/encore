// Vinyl: a record player, sleeves with the record slipping out, and crates to dig through.
// The mock-up it follows is branding/themes/Vinyl/theme.js.

import AppKit
import SwiftUI

final class VinylDesign: ThemeDesign {
    override var round: CGFloat { 10 }

    // MARK: Pieces

    private var wood: Color { NSColor(hex: t.dark ? "#3A2A20" : "#B98A5E").color }
    /// The plate the turntable on Home is built on.
    private var plate: Color { NSColor(hex: t.dark ? "#2A2427" : "#FFF4F0").color }

    /// A record with a cover as its label. The label turns while music plays when `spins` is on.
    private func record(_ url: URL?, _ r: CGFloat, spins: Bool = false) -> some View {
        VinylRecord(r: r, hole: t.page.color) {
            if spins { TurningCover(url: url, side: r * 0.84) } else { Cover(url, r * 0.84, radius: r * 0.42) }
        }
    }

    /// A sleeve of `s` points with its record half out: one and a half times as wide. `soft` is the shadow for tiny ones.
    private func half(_ url: URL?, _ s: CGFloat, spins: Bool = false, tiny: Bool = false) -> some View {
        Board(w: s * 1.5, h: s) {
            self.record(url, s * 0.47, spins: spins).at(s * 0.56, s * 0.03)
            Cover(url, s, radius: tiny ? 5 : 8).shadow(color: .black.opacity(0.4), radius: tiny ? 4 : 13, x: tiny ? 2 : 6, y: tiny ? 3 : 10)
        }
    }

    /// A sleeve with its title and maker under it.
    private func sleeve(_ c: MediaItem, _ W: CGFloat, list: [MediaItem]) -> some View {
        let s = W * 0.76, r = s * 0.47
        return ItemButton(item: c, list: list) { playing in
            VStack(alignment: .leading, spacing: 0) {
                Board(w: W, h: s) {
                    self.record(c.thumbnail, r).at(W - 2 * r, s * 0.03)
                    Cover(c.thumbnail, s, radius: 6).shadow(color: .black.opacity(0.35), radius: 9, x: 4, y: 6)
                }
                FitText(text: c.title, size: 14, letters: .plain(.bold), colour: playing ? self.t.accent : self.t.ink).padding(.top, 13)
                Text([c.kindName, c.maker].filter { !$0.isEmpty }.joined(separator: ", ")).letters(13).foregroundStyle(self.t.dim).lineLimit(1)
            }
        }
    }

    private func sleeves(_ s: PageSection, _ W: CGFloat, _ ideal: CGFloat) -> AnyView {
        let n = columns(W, ideal, 2, 6)
        return Columns(items: whole(s, n), n: n, gap: 24, rowGap: 28, W: W) { c, _, p in self.sleeve(c, p, list: s.all ?? s.items) }.any()
    }

    /// Records in a stack, seen from the front: the top edge of each, and the whole of the first one.
    private func stack(_ items: [MediaItem], front: TopContent? = nil, _ W: CGFloat, _ H: CGFloat, tab: CGFloat, step: CGFloat) -> some View {
        let n = items.count + (front == nil ? 0 : 1)
        func edge(_ title: String, _ note: String, _ url: URL?, _ k: Int) -> some View {
            CrateRecord(title: title, note: note, url: url, W: W - CGFloat(n - 1 - k) * step * 2, H: H - CGFloat(k) * tab, tab: tab, front: k == n - 1, t: t)
        }
        return Board(w: W, h: H) {
            ForEach(Array(items.enumerated()), id: \.element.id) { k, c in
                ItemButton(item: c, list: items) { _ in edge(c.title, c.maker, c.thumbnail, k) }.at(CGFloat(n - 1 - k) * step, CGFloat(k) * tab)
            }
            if let front { Button(action: front.actions.play) { edge(front.title, front.sub, front.url, n - 1) }.buttonStyle(Lively()).at(0, CGFloat(n - 1) * tab) }
        }
    }

    /// The front board of a crate, with a hole to hold it by.
    private var board: some View {
        wood.frame(height: 34).overlay { RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.38)).frame(width: 70, height: 14) }.shadow(color: .black.opacity(0.3), radius: 6, y: -4)
    }

    /// A crate with its name above it.
    private func crate(_ s: PageSection, _ items: [MediaItem], front: TopContent? = nil, _ W: CGFloat, _ H: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: W)
            stack(items, front: front, W, H, tab: 46, step: 5).overlay(alignment: .bottom) { self.board }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 18, bottomTrailingRadius: 18, topTrailingRadius: 14))
        }
    }

    /// A list of songs printed as side A and side B.
    private func sides(_ s: PageSection, _ W: CGFloat, names: Bool = true, rank: Color? = nil, ink: Color? = nil) -> some View {
        let songs = Array(s.items.prefix(10)), two = W > 640, half = (songs.count + 1) / 2
        func side(_ name: String, _ part: Range<Int>) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                if names { Text(name).letters(17, .bold).padding(.bottom, 6) }
                ForEach(part, id: \.self) { k in SongLine(item: songs[k], list: s.all ?? s.items, rank: rank.map { (k + 1, $0) }, ruled: true) }
            }.frame(width: two ? (W - 40) / 2 : W, alignment: .topLeading)
        }
        let layout = two ? AnyLayout(HStackLayout(alignment: .top, spacing: 40)) : AnyLayout(VStackLayout(spacing: 40))
        return layout { side("Side A", 0..<half); if half < songs.count { side("Side B", half..<songs.count) } }.paint(ink ?? t.ink)
    }

    /// The words beside a record: small line, title, one more line, the buttons.
    private func words(_ c: TopContent, _ s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(c.small).letters(14, .bold).lineLimit(1)
            FitText(text: c.title, size: min(120, s * 0.4), colour: t.ink).padding(.top, 6).padding(.bottom, 2).padding(.leading, -2)
            Text(c.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
            ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink)
        }.frame(maxWidth: .infinity, alignment: .leading).paint(t.ink)
    }

    /// A sleeve with the words beside it.
    private func opening(_ c: TopContent, _ h: CGFloat, spins: Bool = false) -> some View {
        let s = clamp(190, h * 0.34, 320)
        return HStack(spacing: 36) { half(c.url, s, spins: spins); words(c, s) }.padding(.horizontal, 28)
    }

    /// The row with the name of the page.
    private func headRow<R: View>(_ name: String, _ w: CGFloat, @ViewBuilder _ right: @escaping () -> R) -> PageRow {
        PageRow("head", 74, gap: 4) { HStack(spacing: 14) { self.title(name); Spacer(minLength: 0); right() }.paint(self.t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74) }
    }
    private func headRow(_ name: String, _ w: CGFloat) -> PageRow { headRow(name, w) { EmptyView() } }

    /// A heading with something of the theme's own under it.
    private func part(_ s: PageSection?, _ w: CGFloat, _ body: @escaping (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        let head = PageRow(s.id + ".title", 27, gap: 16) { SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: w - 56).padding(.horizontal, 28) }
        return (s.title.isEmpty ? [] : [head]) + [PageRow(s.id, 320) { body(s, w - 56).padding(.horizontal, 28) }]
    }

    private func rest(_ list: [PageSection], _ w: CGFloat) -> [PageRow] { list.flatMap { part($0, w) { self.body($0, $1) } } }

    // MARK: The kit

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: songColumns(s, W, 430), gap: 12, W: W) { g, k, _ in
            SongCard(item: g, k: k % 4, n: 4, list: s.all ?? s.items, playlist: s.playlist, h: 66, radius: 10, gap: 14, pad: 9, playing: self.t.bright, sub: g.artistLine, t: self.t) { _, _ in
                if s.ranked { MiniRecord(number: s.start + k + 1, colour: k % 2 == 0 ? self.t.deep : self.t.bright, t: self.t) }
                self.half(g.thumbnail, 48, tiny: true)
            }
        }.any()
    }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { sleeves(s, W, 235) }

    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 190, 4, 7)
        return Columns(items: whole(s, n), n: n, gap: 22, rowGap: 28, W: W) { a, _, p in
            ItemButton(item: a) { _ in
                VStack(spacing: 12) { self.record(a.thumbnail, p / 2); Text(a.title).letters(14, .bold).lineLimit(1).foregroundStyle(self.t.ink) }.frame(width: p)
            }
        }.any()
    }

    /// Moods are singles: the label carries the name.
    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 190, 3, 6)
        return Columns(items: whole(s, n), n: n, gap: 22, W: W) { m, _, p in
            let c = Moods.colour(m.title, tile: m.tileColor, self.t)
            ItemButton(item: m) { _ in
                VinylRecord(r: p / 2, hole: self.t.page.color) { MoodLabel(item: m, colour: c, W: p).paint(self.t.on(c)) }
            }
        }.any()
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView { opening(c, h, spins: true).padding(.top, 28).any() }

    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { half(url, s * 0.7).any() }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        inner.frame(width: W - 18).background(t.panel(cover).color).clipShape(RoundedRectangle(cornerRadius: 12)).padding(9)
            .background { Walnut(dark: t.dark, radius: 20).shadow(color: .black.opacity(0.45), radius: 40, y: 30) }.paint(t.ink).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 12)).padding(14)
            .background { Walnut(dark: t.dark, radius: 24).shadow(color: .black.opacity(0.45), radius: 30, y: 26) }.padding(-14).any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let r = h * 0.36
        return ZStack {
            Disc(r: r, kind: .logo).shadow(color: .black.opacity(0.5), radius: r * 0.1, y: r * 0.06)
            Circle().fill(t.deep.color).frame(width: r * 0.88, height: r * 0.88)
            VStack(spacing: r * 0.03) { AppMark(size: r * 0.36); Poster("Encore", r * 0.17).foregroundStyle(t.white) }
        }.any()
    }

    // MARK: Pages

    /// The first screen: a record on the player, and what comes next in a crate beside it.
    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        var rows: [PageRow] = []
        if let lead = c.lead { rows.append(PageRow("deck", h - 76, gap: 26) { self.player(lead, c.first?.items ?? [], w, h) }) } else { rows += [headRow("Home", w)] + part(c.first, w) { self.sleeves($0, $1, 250) } }
        return rows + part(c.again, w) { self.sleeves($0, $1, 250) } + part(c.quick, w) { self.sides($0, $1).any() }
            + (c.sections.first.map { s in part(s, w) { s.kind == .cards ? self.sleeves($0, $1, 250) : self.body($0, $1) } } ?? [])
            + part(c.moods, w) { self.moods($0, $1) } + rest(Array(c.sections.dropFirst()), w)
    }

    private func player(_ lead: TopContent, _ next: [MediaItem], _ w: CGFloat, _ h: CGFloat) -> some View {
        let dk = max(190, min(h - 274, w * 0.5)), dw = min(dk * 1.12, w * 0.54), x = 28 + dw + 44, W = w - x - 28, end = h - 154
        let items = Array(next.prefix(dk < 430 ? 3 : 5).reversed()), first = items.last
        return Board(w: w, h: h - 76) {
            self.title("Now spinning").besidePill().at(28, 0, h: 74, .leading)
            WhilePlaying(c: lead) { lead in Button(action: lead.actions.play) { HomeDeck(url: lead.url, dw: dw, dk: dk, plate: self.plate, t: self.t) }.buttonStyle(Lively()).accessibilityLabel(lead.playLabel) }.at(28, 74)
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: lead.title, size: min(78, dk * 0.15), colour: self.t.ink).padding(.leading, -2)
                    Text(lead.sub).letters(14, .semibold).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading)
                WhilePlaying(c: lead) { RoundButton(icon: $0.playIcon, label: $0.playLabel, fill: self.t.soft, size: 44, action: $0.actions.play) }
            }.at(28, 90 + dk, w: dw)
            if let first {
                self.title("Next in the crate").at(x, 74, w: W)
                self.stack(items, W, end - 112, tab: dk < 430 ? 46 : 58, step: 7).frame(height: end - 112, alignment: .top).clipped().at(x, 112)
                HStack(spacing: 9) {
                    Pill(title: "Play next", icon: "play", fill: self.t.whiteFill, text: .ink, small: true) { PlayerController.shared.play(first) }
                    if W > 270 { Pill(title: "Shuffle", icon: "shuf", fill: .black.opacity(0.42), text: self.t.white, small: true) { PlayerController.shared.play(first, shuffle: true) } }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).frame(width: W + 12, height: 62)
                .background { UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18).fill(self.wood).shadow(color: .black.opacity(0.3), radius: 6, y: -4) }.at(x - 6, end)
            }
        }.paint(t.ink)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        var rows = [headRow("Explore", w) { if w > 720 { ExploreTabs(t: self.t) } }]
        if let lead = c.lead { rows.append(PageRow("lead", 320) { self.opening(lead, h) }) }
        rows += part(rest(of: c.new, without: c.lead), w) { self.sleeves($0, $1, 250) }
        if let s = c.charts, !s.items.isEmpty {
            rows.append(PageRow(s.id, 460) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(s.title).letters(22, .bold).lineLimit(1); Spacer()
                        if let more = s.more { Button("See all", action: more).buttonStyle(Lively()).letters(14, .semibold).opacity(0.8) }
                    }
                    self.sides(s, w - 112, rank: self.t.white, ink: self.t.white)
                }
                .paint(self.t.white).padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 14).frame(width: w - 56).background(self.t.deep.color, in: RoundedRectangle(cornerRadius: 22)).padding(.horizontal, 28)
            })
        }
        return rows + part(c.moods, w) { self.moods($0, $1) } + rest(c.sections, w)
    }

    /// Three crates to dig through, then everything as sleeves.
    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, H = clamp(330, h - 240, 520), k = Int(clamp(4, ((H - 190) / 46).rounded(.down) + 1, 8)), many = W > 960 ? 3 : 2
        let all = c.playlists?.items ?? [], albums = Array(all.filter { $0.kind == .album }.prefix(k)), people = Array((c.artists?.items ?? []).prefix(k))
        let lists = Array(all.filter { $0.kind != .album && $0.title != c.liked.title }.prefix(k - 1))
        let n = min(many, 1 + (albums.isEmpty ? 0 : 1) + (people.isEmpty ? 0 : 1)), cw = columnWidth(W, max(n, 2), 24)
        func named(_ id: String, _ title: String, _ s: PageSection?) -> PageSection { PageSection(id: id, title: title, kind: .cards, items: [], more: s?.more) }
        var late = c.playlists
        late?.title = "Added lately"
        return [headRow("Library", w) {
            c.tabs.fixedSize()
            if w > 1300 || w < 1090 && w > 860 { Pill(title: "New playlist", icon: "plus", fill: self.t.ink, text: self.t.page.color, small: true, action: c.newPlaylist) } else {
                RoundButton(icon: "plus", label: "New playlist", fill: self.t.soft, action: c.newPlaylist)
            }
        }, PageRow("crates", H + 39) {
            HStack(alignment: .top, spacing: 24) {
                self.crate(named("lists", "Playlists", c.playlists), lists, front: c.liked, cw, H)
                if !albums.isEmpty { self.crate(named("albums", "Albums", nil), albums, cw, H) }
                if !people.isEmpty, albums.isEmpty || many == 3 { self.crate(named("people", c.artists?.title ?? "Artists", c.artists), people, cw, H) }
            }.padding(.horizontal, 28)
        }] + part(late, w) { self.sleeves($0, $1, 230) } + part(c.uploads, w) { self.sleeves($0, $1, 230) }
    }

    /// The parts of Settings are the records of one crate; the chosen one is pulled out.
    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, at = c.parts.firstIndex(of: c.chosen) ?? 0
        let colours = ["#A8401A", "#0B4F5C", "#8A4C2E", "#5C1F4A", "#1C4468", "#7A4A12", "#26343A", "#8A1524", "#4F5440"]
        return VStack(spacing: 0) {
            title("Settings").besidePill().frame(width: W, height: 74, alignment: .leading)
            VStack(spacing: -14) {
                ForEach(Array(c.parts.enumerated()), id: \.element) { i, p in
                    let on = i == at, side = on ? 0 : min(30, 8 + CGFloat(abs(i - at)) * 5), colour = on ? self.t.deep : self.t.calm(NSColor(hex: colours[i % colours.count]), 0.05)
                    VStack(alignment: .leading, spacing: 0) {
                        Button { c.choose(p) } label: {
                            HStack(spacing: 12) { Icon(p.rawValue, 18); Text(p.rawValue).letters(on ? 20 : 16, .bold).lineLimit(1); Spacer(minLength: 0) }.frame(height: 46).contentShape(Rectangle())
                        }.buttonStyle(Lively()).accessibilityAddTraits(on ? .isSelected : [])
                        if on { c.controls.frame(width: W - 52, alignment: .leading) }
                    }
                    .padding(.horizontal, 26).padding(.bottom, on ? 30 : 14).frame(width: W - side * 2, alignment: .leading).paint(self.t.white)
                    .background { UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16).fill(colour.color).shadow(color: .black.opacity(0.24), radius: 8, y: -5) }
                }
                self.board.clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16)).frame(width: W)
            }.padding(.top, 4)
        }.padding(.horizontal, 28).padding(.bottom, 28).any()
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let s = clamp(180, h * 0.3, 290)
        var rows = [PageRow("field", 78, gap: 10) { c.field }]
        if let top = c.top { rows.append(PageRow("top", s, gap: 34) { HStack(spacing: 36) { self.record(top.url, s / 2); self.words(top, s) }.padding(.horizontal, 28) }) }
        return rows + part(c.songs, w) { self.sides($0, $1, names: false).any() } + c.sections.flatMap { s in part(s, w) { s.kind == .cards ? self.sleeves($0, $1, 250) : self.body($0, $1) } }
    }

    /// The sleeve folds open: the record on the left, both sides printed on the right over a pale print of the cover.
    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        // A long playlist goes on under the sleeve, in parts.
        let most = 24, printed = Array(c.tracks.prefix(most)), kind = c.top.small.components(separatedBy: " by ").first ?? c.top.small
        var more = PageSection(id: "tracks", title: "", kind: .songs, items: Array(c.tracks.dropFirst(most)))
        more.start = most; more.all = c.tracks
        return [headRow(kind, w), PageRow("top", 640) { self.openSleeve(c, printed, w, h).padding(.horizontal, 28) }] + (more.items.isEmpty ? [] : section(more, w))
            + (c.sections.first.map { s in part(s, w) { s.kind == .cards ? self.sleeves($0, $1, 250) : self.body($0, $1) } } ?? []) + rest(Array(c.sections.dropFirst()), w)
    }

    private func openSleeve(_ c: AlbumContent, _ tracks: [MediaItem], _ w: CGFloat, _ h: CGFloat) -> some View {
        let W = w - 56, wide = W > 820, lw = wide ? W * (W > 1150 ? 0.42 : 0.38) : W, s = wide ? min(lw * 0.6, h * 0.44) : min(W * 0.4, 220)
        let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        let inside = wide ? AnyLayout(VStackLayout(alignment: .leading, spacing: 22)) : AnyLayout(HStackLayout(spacing: 30))
        let rw = wide ? W - lw : W, left: CGFloat = wide ? 40 : 24
        return layout {
            inside {
                half(c.top.url, s)
                VStack(alignment: .leading, spacing: 0) {
                    FitText(text: c.top.title, size: min(96, lw * (wide ? 0.16 : 0.085)), colour: self.t.white).padding(.leading, -2).padding(.bottom, 2)
                    Text(c.top.small).letters(14, .semibold).lineLimit(1)
                    Text(c.top.sub).letters(14).lineLimit(2).padding(.top, 2).padding(.bottom, 18)
                    ActionRow(c: c.top, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.white)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 32).padding(.vertical, 34).frame(width: lw)
            // Beside one long column of songs the cover stays at the top, where you see it.
            .frame(maxHeight: wide ? .infinity : nil, alignment: rw > 560 ? .center : .top).paint(t.white)
            .background { WithCover(c.top.url) { self.t.calm($0, 0.05).color } }
            trackSides(tracks, c, rw - left - 24, two: rw > 560).padding(.leading, left).padding(.trailing, 24).padding(.top, 26).padding(.bottom, 28).frame(width: rw).frame(maxHeight: wide ? .infinity : nil).paint(t.ink)
                .background {
                    ZStack(alignment: .leading) {
                        NSColor(hex: self.t.dark ? "#241C21" : "#FFF4F6").color
                        Glow(url: c.top.url, dim: 0.7).opacity(self.t.dark ? 0.5 : 0.42)
                        if wide { LinearGradient(colors: [.black.opacity(0.34), .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40) }
                    }
                }
        }
        .fixedSize(horizontal: false, vertical: true).clipShape(RoundedRectangle(cornerRadius: 10))
        .background { RoundedRectangle(cornerRadius: 10).fill(t.page.color).shadow(color: .black.opacity(0.3), radius: 22, y: 18) }
    }

    /// The songs of an album on round strips, side A and side B.
    private func trackSides(_ tracks: [MediaItem], _ c: AlbumContent, _ W: CGFloat, two: Bool) -> some View {
        let half = (tracks.count + 1) / 2, list = tracks.map { g in var g = g; g.thumbnail = g.thumbnail ?? c.top.url; return g }
        func side(_ name: String, _ part: Range<Int>) -> some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) { Poster(name, 27); Rectangle().fill(self.t.ink.opacity(0.24)).frame(height: 2) }.padding(.leading, 4).padding(.bottom, 4)
                ForEach(part, id: \.self) { k in
                    SongCard(item: list[k], k: k % 16, n: 16, list: c.tracks, h: 50, radius: 25, gap: 11, pad: 6, playing: self.t.bright, titleSize: 14.5, t: self.t) { on, _ in
                        MiniRecord(number: k + 1, colour: on ? .white : self.t.pill, t: self.t)
                    }.shadow(color: .black.opacity(0.2), radius: 4, y: 3)
                }
            }.frame(width: max(0, two ? (W - 22) / 2 : W))
        }
        let layout = two ? AnyLayout(HStackLayout(alignment: .top, spacing: 22)) : AnyLayout(VStackLayout(spacing: 22))
        return layout { if half > 0 { side("Side A", 0..<half) }; if half < tracks.count { side("Side B", half..<tracks.count) } }.frame(width: max(0, W), alignment: .leading)
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, H = clamp(330, h - 200, 560), k = Int(clamp(4, ((H - 190) / 46).rounded(.down) + 1, 6)), records = Array((c.albums?.items ?? []).prefix(k).reversed())
        let cw = records.isEmpty ? 0 : clamp(250, W * 0.36, 460), r = clamp(90, min((H - 200) * 0.5, (W - cw) * 0.27), 200)
        return [headRow("Artist", w), PageRow("top", H + 39) {
            HStack(alignment: .top, spacing: 44) {
                VStack(alignment: .leading, spacing: 0) {
                    self.record(c.top.url, r)
                    FitText(text: c.top.title, size: min(150, (W - cw) * 0.17), colour: self.t.ink).padding(.top, 22).padding(.bottom, 2).padding(.leading, -3)
                    Text(c.top.small == "Artist" ? c.top.sub : c.top.small).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
                    ActionRow(c: c.top, fill: self.t.ink, text: self.t.page.color, fill2: self.t.soft, text2: self.t.ink)
                }.frame(maxWidth: .infinity, minHeight: records.isEmpty ? 0 : H + 39, alignment: .leading)
                if !records.isEmpty { self.crate(PageSection(id: "every", title: "Every record", kind: .cards, items: []), records, cw, H) }
            }.paint(self.t.ink).padding(.horizontal, 28)
        }] + part(c.songs, w) { self.sides($0, $1).any() } + part(c.albums, w) { self.sleeves($0, $1, 250) } + rest(c.sections, w)
    }

    // MARK: The full-screen player

    /// Matt metal or dark plastic, lit from above.
    private func slab(_ r: CGFloat, _ colours: [Color]? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous), hex = t.dark ? ["#2C2929", "#1D1B1B", "#171515"] : ["#FFFFFF", "#F4F1EE", "#E6E1DC"], c = colours ?? hex.map { NSColor(hex: $0).color }
        return shape.fill(LinearGradient(stops: [.init(color: c[0], location: 0), .init(color: c[1], location: t.dark || colours != nil ? 0.55 : 0.45), .init(color: c[2], location: 1)], startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.6, y: 1)))
            .overlay { shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(t.dark ? 0.2 : 1), location: 0), .init(color: .clear, location: 0.04), .init(color: .clear, location: 0.97), .init(color: .black.opacity(t.dark ? 0.5 : 0.1), location: 1)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5) }
    }

    /// One low slab with nothing on it that isn't needed: a metal platter, a slender arm, the song and its buttons.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let x = clamp(18, w * 0.032, 52), bw = w - 2 * x, room = h - 64 - clamp(26, h * 0.07, 70), bh = min(room, max(bw * 0.55, 410)), y = 64 + (room - bh) * 0.45
        let r = min(bh * 0.425, bw * (bw < 900 ? 0.205 : 0.232)), pad = clamp(18, bh / 2 - r * 1.09, 60), cx = pad + r * 1.09, cy = bh / 2, ax = cx + r * 1.3, ay = max(r * 0.36, cy - r * 0.8)
        let X = ax + r * 0.13 + clamp(18, bw * 0.045, 70), W = min(560, bw - X - clamp(18, bw * 0.035, 56)), ny = min(bh - r * 0.24, cy + r * 0.86)
        return Board(w: w, h: h) {
            EllipticalGradient(colors: [.white.opacity(self.t.dark ? 0.05 : 0.55), .clear], center: UnitPoint(x: 0.5, y: 0.42), startRadiusFraction: 0, endRadiusFraction: 0.58).allowsHitTesting(false)
            Ellipse().fill(self.t.dark ? .black.opacity(0.8) : NSColor(hex: "#281C18").color.opacity(0.42)).frame(width: bw * 0.92, height: 46).blur(radius: 26).at(x + bw * 0.04, y + bh - 30)
            Board(w: bw, h: bh) {
                self.slab(clamp(26, bh * 0.055, 44)).shadow(color: .black.opacity(0.12), radius: 2, y: 2)
                Spun(dark: self.t.dark).overlay { Circle().strokeBorder(.white.opacity(self.t.dark ? 0.2 : 0.7), lineWidth: 1) }.shadow(color: .black.opacity(self.t.dark ? 0.6 : 0.24), radius: r * 0.05, y: r * 0.035).round(cx, cy, r * 1.09)
                Circle().fill(NSColor(hex: self.t.dark ? "#141212" : "#CFC8C1").color).round(cx, cy, r * 1.035)
                BlackRecord(url: c.url, r: r, dark: self.t.dark).round(cx, cy, r)
                ToneArm(joint: CGPoint(x: ax, y: ay), disc: CGPoint(x: cx, y: cy), r: r, full: true, t: self.t)
                Spun(from: 70, dark: self.t.dark).shadow(color: .black.opacity(0.4), radius: 3, y: 2).round(ax, ay, r * 0.075)
                Spun(from: 20, dark: self.t.dark).overlay(alignment: .top) { Capsule().fill(self.t.deep.color).frame(width: 4, height: r * 0.04).padding(.top, r * 0.02) }
                    .shadow(color: .black.opacity(0.3), radius: 5, y: 4).round(ax, ny, r * 0.075)
                self.song(c, W, bh).at(X, 0, w: W, h: bh, .leading)
            }.at(x, y)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// The words and buttons on the slab.
    private func song(_ c: NowContent, _ W: CGFloat, _ bh: CGFloat) -> some View {
        let next = bh > 690 ? Array(c.next.prefix(4)) : [], s = max(0, (W - 42) / 4)
        return VStack(alignment: .leading, spacing: 0) {
            Text(c.item.album?.name ?? "Now playing").letters(14, .semibold).lineLimit(1)
            FitText(text: c.item.title, size: min(170, W * 0.29, bh * 0.2), lines: bh > 560 ? 2 : 1, colour: t.ink).padding(.top, 5).padding(.bottom, 3).padding(.leading, -3)
            Text(c.item.artistLine).letters(19, .semibold).lineLimit(1).padding(.bottom, clamp(14, bh * 0.045, 36))
            BigBoard(W: W, fill: t.pill.color, sign: .ink, t: t, glass: false)
            if !next.isEmpty {
                Text("Up next").letters(14, .bold).padding(.top, bh * 0.045).padding(.bottom, 12)
                HStack(alignment: .top, spacing: 14) {
                    ForEach(next) { n in
                        QueueButton(item: n) {
                            VStack(alignment: .leading, spacing: 8) {
                                Cover(n.thumbnail, s, radius: 10).shadow(color: .black.opacity(0.2), radius: 7, y: 5)
                                FitText(text: n.title, size: 13, letters: .plain(.semibold), colour: self.t.ink)
                            }.frame(width: s, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    /// The words are printed on the inner sleeve; the record slides out behind it.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, r = min(H * 0.47, w * 0.23), x = 28 + r, W = w - x - 28, left = r * 0.43 + clamp(16, W * 0.04, 44), right = clamp(20, W * 0.04, 48)
        let z = min(210, H * 0.21, (W - left - right) * 0.162), small = clamp(18, h * 0.037, 38), before = H > 520 ? 2 : 1, after = H > 560 ? 3 : H > 400 ? 2 : 1
        func row(_ d: Int) -> some View { LyricText(d: d, size: small, lines: 1, letters: .plain(.bold)).opacity(d < 0 ? 0.64 : 0.88).padding(.vertical, small * 0.38) }
        return Board(w: w, h: h) {
            BlackRecord(url: c.url, r: r, dark: self.t.dark).round(28 + r, 66 + H / 2, r)
            Board(w: W, h: H) {
                NSColor(hex: self.t.dark ? "#1E1B1B" : "#FBF8F4").color
                Glow(url: c.url).mask(LinearGradient(stops: [.init(color: .clear, location: 0.05), .init(color: .black, location: 0.8)], startPoint: .leading, endPoint: .trailing))
                    .opacity(self.t.dark ? 0.62 : 0.44).at(W * 0.27, -H * 0.2, w: W * 0.85, h: H * 1.4)
                LyricsOr {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach((-before)..<0, id: \.self) { row($0) }
                        LyricText(d: 0, size: z, lines: 2).padding(.leading, -2).padding(.vertical, small * 0.5)
                        ForEach(1..<(after + 1), id: \.self) { row($0) }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }.at(left, 0, w: W - left - right, h: H)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12)).mask { CutOut(r: r * 0.43).fill(style: FillStyle(eoFill: true)) }
            .shadow(color: .black.opacity(0.3), radius: 15, x: -10).at(x, 66)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    /// What plays is on the deck, what follows stands in the crate: the next record is in front.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 174, lw = w > 760 ? clamp(230, w * 0.32, 470) : 0, x = 28 + (lw > 0 ? lw + 34 : 0), W = w - 28 - x
        let tab = clamp(40, H * 0.075, 52), n = clamp(3, ((H - 54 - clamp(130, H * 0.34, 270)) / tab).rounded(.down) + 1, 10), front = H - 54 - (n - 0.5) * tab, r = min(lw * 0.385, (H - 170) * 0.46)
        return Board(w: w, h: h) {
            if lw > 0 {
                Board(w: lw, h: H) {
                    self.slab(30).shadow(color: .black.opacity(0.36), radius: 30, y: 26)
                    SmallDeck(url: c.url, centre: CGPoint(x: lw * 0.45, y: max(r * 1.08 + 24, (H - 128) / 2)), r: r, t: self.t)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Playing now").letters(14, .semibold); FitText(text: c.item.title, size: 58, colour: self.t.ink); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1)
                    }.at(26, H - 134, w: lw - 52)
                }.at(28, 70)
            }
            QueueHead(W: W, t: self.t).at(x, 70)
            ScrollView(showsIndicators: false) {
                // Every record stands behind the one before it, so the list is built from the back.
                LazyVStack(spacing: -16) {
                    ForEach(Array(c.next.enumerated().reversed()), id: \.element.id) { k, g in
                        let side = min(n - 1, CGFloat(k)) * 4
                        QueueButton(item: g) { QueueRecord(item: g, number: k + 1, W: W - 2 * side, tab: tab, t: self.t, front: k == 0 ? front : nil) }
                            .overlay(alignment: .bottomLeading) { if k == 0 { NextButtons(item: g, fill: self.t.whiteFill, text: .ink, fill2: self.t.veil, text2: self.t.white).padding(.leading, 18).padding(.bottom, 16) } }
                    }
                }.frame(width: W).frame(minHeight: H - 54, alignment: .bottom)
            }
            .defaultScrollAnchor(.bottom).clipShape(RoundedRectangle(cornerRadius: 16))
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: tab * 0.5 / max(1, H - 54))], startPoint: .top, endPoint: .bottom)).at(x, 124, w: W, h: H - 54)
            PlayerTop(w: w)
        }.paint(t.ink).any()
    }

    // MARK: The small players

    /// A small player in the colour of the cover. The menu bar window has that colour already, so it goes without the slab.
    /// On the lock screen it floats: there is room for a long shadow. The mini player has its own, short one.
    private func small<V: View>(_ c: NowContent, _ W: CGFloat, _ H: CGFloat, _ r: CGFloat, slab: Bool = true, floats: Bool = false, @ViewBuilder _ inner: @escaping () -> V) -> AnyView {
        FullColour(c.item.thumbnail) { cover in
            let tone = self.t.paleBody(cover), colours = [tone.mixed(with: .white, self.t.dark ? 0.1 : 0.5).color, tone.color, tone.mixed(with: .black, 0.1).color]
            Board(w: W, h: H) {
                if slab { self.slab(r, colours).shadow(color: .black.opacity(floats ? 0.36 : 0), radius: 30, y: 26) }
                inner()
            }
        }.paint(t.ink).any()
    }

    override func tall(_ c: NowContent) -> AnyView {
        small(c, 300, 452, 34) {
            SmallDeck(url: c.url, centre: CGPoint(x: 150, y: 158), r: 112, arm: CGPoint(x: 1.1, y: -0.95), printed: true, t: self.t)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 46, colour: self.t.ink); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1).padding(.bottom, 12)
                TimeLine(h: 6, faint: 0.24); Trio(s: 50, fill: self.t.pill.color, sign: .ink, more: true).padding(.top, 11)
            }.at(24, 294, w: 252)
        }
    }

    override func strip(_ c: NowContent) -> AnyView {
        small(c, 384, 96, 28) {
            PictureRecord(url: c.url, r: 42, dark: self.t.dark).round(53, 48, 42)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 31, colour: self.t.ink); Text(c.item.artistLine).letters(13, .semibold).lineLimit(1).padding(.top, 1).padding(.bottom, 8); TimeLine(h: 5, faint: 0.24)
            }.at(108, 16, w: 128)
            Trio(s: 44, fill: self.t.pill.color, sign: .ink, gap: 4).at(250, 26)
        }
    }

    override func menu(_ c: NowContent) -> AnyView {
        small(c, 340, 164, 0, slab: false) {
            Spun(dark: self.t.dark).shadow(color: .black.opacity(0.34), radius: 9, y: 5).round(246, 88, 75)
            PictureRecord(url: c.url, r: 70, dark: self.t.dark).round(246, 88, 70)
            VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 48, lines: 2, colour: self.t.ink); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }.at(20, 0, w: 138, h: 172, .leading)
        }
    }

    /// The record slides out of its sleeve.
    override func land(_ c: NowContent) -> AnyView {
        small(c, 700, 316, 40, floats: true) {
            BlackRecord(url: c.url, r: 126, dark: self.t.dark).round(296, 158, 126)
            Cover(c.url, 268, radius: 14).shadow(color: .black.opacity(0.4), radius: 11, x: 8).at(24, 24)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 72, lines: 2, colour: self.t.ink).padding(.leading, -2)
                Text(c.item.artistLine).letters(17, .semibold).lineLimit(1).padding(.top, 2).padding(.bottom, 18)
                TimeLine(h: 7, faint: 0.24)
                HStack { SongTime(); Spacer(); SongTime(left: true) }.font(.system(size: 12, weight: .semibold)).padding(.top, 7)
                Trio(s: 58, fill: self.t.pill.color, sign: .ink, gap: 14).padding(.top, 8).frame(maxWidth: .infinity)
            }.at(448, 0, w: 224, h: 316, .leading)
        }
    }
}

// MARK: - Records

private extension View {
    /// A round thing of radius `r` around a point of a `Board`.
    func round(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> some View { at(x - r, y - r, w: 2 * r, h: 2 * r) }
}

/// The black disc of a record, drawn once for each size and then kept as a picture.
private struct Disc: View {
    /// The simple one of the sleeves, the fine one of the players, the one with the logo.
    enum Kind: String { case sleeve, fine, logo }
    let r: CGFloat
    var kind = Kind.sleeve
    private static let kept: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 40; return c }()

    var body: some View { if let picture { Image(decorative: picture, scale: 2).resizable().interpolation(.high).frame(width: 2 * r, height: 2 * r) } }

    private var picture: CGImage? {
        let key = "\(kind.rawValue)|\(Int(r))" as NSString
        if let hit = Self.kept.object(forKey: key) { return hit }
        let renderer = ImageRenderer(content: ZStack { drawing }.frame(width: 2 * r, height: 2 * r).clipShape(Circle()))
        renderer.scale = 2
        guard r >= 1, let made = renderer.cgImage else { return nil }
        Self.kept.setObject(made, forKey: key)
        return made
    }

    @ViewBuilder private var drawing: some View {
        switch kind {
        case .sleeve:
            grooves("#0F0C11", "#1C171F", width: 3, step: 6)
            light(30, [(0, 0), (0.06, 0.17), (0.13, 0), (0.5, 0), (0.56, 0.17), (0.63, 0)])
        case .logo:
            grooves("#0B090B", "#191619", width: 0.8, step: 2.4).overlay { Circle().strokeBorder(rim, lineWidth: 1.5) }
            light(20, [(0, 0), (0.08, 0), (0.13, 0.12), (0.19, 0), (0.57, 0), (0.63, 0.1), (0.69, 0)])
        case .fine:
            grooves("#0B090B", "#191619", width: 0.8, step: 2.4)
                .overlay { Circle().strokeBorder(NSColor(hex: "#0B090B").color, lineWidth: r * 0.02) }.overlay { Circle().strokeBorder(rim, lineWidth: 1.5) }
            // The quiet bands between the songs.
            ForEach([0.9, 0.77, 0.645, 0.53], id: \.self) { f in Circle().strokeBorder(NSColor(hex: "#060506").color, lineWidth: max(1.5, r * 0.008)).frame(width: 2 * r * f, height: 2 * r * f) }
            light(20, [(0, 0), (0.05, 0.24), (0.09, 0.07), (0.15, 0), (0.47, 0), (0.54, 0.18), (0.59, 0.05), (0.66, 0)])
                .mask(RadialGradient(stops: [.init(color: .clear, location: 0.41), .init(color: .black, location: 0.43)], center: .center, startRadius: 0, endRadius: r * 1.393)).padding(r * 0.015).blur(radius: 3)
        }
    }

    private var rim: Color { NSColor(hex: "#2E2A2E").color }

    private func grooves(_ base: String, _ line: String, width: CGFloat, step: CGFloat) -> some View {
        Canvas { g, size in
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .color(NSColor(hex: base).color))
            for q in stride(from: width / 2, to: size.width / 2, by: step) {
                g.stroke(Path(ellipseIn: CGRect(x: mid.x - q, y: mid.y - q, width: 2 * q, height: 2 * q)), with: .color(NSColor(hex: line).color), lineWidth: width)
            }
        }
    }

    /// Light over the disc: how white it is (0 to 1) at parts of a full turn that starts `from` degrees after the top.
    private func light(_ from: Double, _ stops: [(CGFloat, Double)]) -> some View {
        AngularGradient(stops: stops.map { .init(color: .white.opacity($0.1), location: $0.0) }, center: .center, startAngle: .degrees(from - 90), endAngle: .degrees(from + 270))
    }
}

/// A record with something on its label and a hole in the middle.
private struct VinylRecord<Label: View>: View {
    let r: CGFloat
    let hole: Color
    @ViewBuilder let label: () -> Label
    var body: some View {
        ZStack { Disc(r: r).shadow(color: .black.opacity(0.35), radius: 13, y: 10); label(); Circle().fill(hole).frame(width: 8, height: 8) }.frame(width: 2 * r, height: 2 * r)
    }
}

/// The label of a mood's single: its name, its icon and a picture that fades out in the middle.
private struct MoodLabel: View {
    let item: MediaItem
    let colour: NSColor
    let W: CGFloat
    @Environment(\.paint) private var paint
    var body: some View {
        MoodPicture(title: item.title, colour: colour, clear: UnitPoint(x: -1, y: 0.5), full: UnitPoint(x: -0.5, y: 0.5))
            .overlay { RadialGradient(stops: [.init(color: colour.color.opacity(0.67), location: 0.35), .init(color: colour.color.opacity(0), location: 0.78)], center: .center, startRadius: 0, endRadius: W * 0.467) }
            .overlay { FitText(text: item.title, size: W * 0.15, colour: paint, centred: true).padding(.horizontal, W * 0.08).padding(.bottom, W * 0.22) }
            .overlay(alignment: .bottom) { if let i = Moods.icon(item.title) { Icon(i, W * 0.13).padding(.bottom, W * 0.092) } }
            .frame(width: W * 0.66, height: W * 0.66).clipShape(Circle())
    }
}

/// A tiny record with the number of the song on its label.
private struct MiniRecord: View {
    let number: Int
    let colour: NSColor
    let t: Tones
    var body: some View {
        Text("\(number)").font(.system(size: number > 99 ? 10 : 12, weight: .bold)).foregroundStyle(t.on(colour)).frame(width: 24, height: 24).background(colour.color, in: Circle())
            .frame(width: 38, height: 38).background { Disc(r: 19, kind: .logo).shadow(color: .black.opacity(0.4), radius: 2.5, y: 2) }
    }
}

/// A round cover that turns while music plays. Core Animation turns it, so it costs the app nothing.
private struct TurningCover: View {
    let url: URL?
    let side: CGFloat
    @ObservedObject private var now = PlayerController.shared.now
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Turning(url: url, side: side, spins: now.isPlaying && !calm).overlay { Circle().fill(.black.opacity(scheme == .dark ? 0.26 : 0)) }.frame(width: side, height: side).allowsHitTesting(false)
    }

    private struct Turning: NSViewRepresentable {
        let url: URL?
        let side: CGFloat
        let spins: Bool
        func makeNSView(context: Context) -> Plate { Plate() }
        func updateNSView(_ v: Plate, context: Context) { v.show(url, side); v.spin(spins) }
    }

    private final class Plate: NSView {
        private let picture = CALayer()
        private var url: URL?, turning = false

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            picture.masksToBounds = true; picture.contentsGravity = .resizeAspectFill
            picture.backgroundColor = NSColor(white: 0.5, alpha: 0.3).cgColor
            layer?.addSublayer(picture)
        }
        required init?(coder: NSCoder) { fatalError() }

        func show(_ new: URL?, _ side: CGFloat) {
            guard new != url else { return }
            url = new; picture.contents = nil
            guard let new else { return }
            let px = max(100, side * 2)
            Task { [weak self] in
                let image = await ImageLoader.shared.cgImage(for: Thumbs.sized(new, px: Int(px)), maxPixel: Int(px))
                if self?.url == new { self?.picture.contents = image }
            }
        }

        /// Stops where it is and carries on from there.
        func spin(_ on: Bool) {
            guard on != turning else { return }
            turning = on
            if on { start(); return }
            let at = picture.presentation()?.value(forKeyPath: "transform.rotation.z") as? CGFloat ?? 0
            CATransaction.begin(); CATransaction.setDisableActions(true)
            picture.removeAnimation(forKey: "spin"); picture.setValue(at, forKeyPath: "transform.rotation.z")
            CATransaction.commit()
        }

        private func start() {
            let from = picture.value(forKeyPath: "transform.rotation.z") as? CGFloat ?? 0, a = CABasicAnimation(keyPath: "transform.rotation.z")
            a.fromValue = from; a.toValue = from - 2 * .pi; a.duration = 7; a.repeatCount = .infinity
            picture.add(a, forKey: "spin")
        }

        override func layout() {
            super.layout()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            picture.bounds = bounds; picture.position = CGPoint(x: bounds.midX, y: bounds.midY); picture.cornerRadius = bounds.width / 2
            CATransaction.commit()
        }

        // The turning is dropped while the page is out of its window.
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window != nil, turning { start() } }
    }
}

/// A record in deep black with the cover on its label, for the players.
private struct BlackRecord: View {
    let url: URL?
    let r: CGFloat
    let dark: Bool
    var body: some View {
        ZStack {
            Disc(r: r, kind: .fine).shadow(color: .black.opacity(0.45), radius: r * 0.045, y: r * 0.03)
            Circle().fill(NSColor(hex: "#0A080A").color).overlay { Circle().stroke(NSColor(hex: "#2A262A").color, lineWidth: 1) }.frame(width: r * 0.8, height: r * 0.8)
            TurningCover(url: url, side: r * 0.73)
            Spun(from: 40, dark: dark).frame(width: max(8, r * 0.04), height: max(8, r * 0.04)).shadow(color: .black.opacity(0.6), radius: 1.5, y: 1)
        }.frame(width: 2 * r, height: 2 * r)
    }
}

/// A picture disc: the cover printed over the whole record, with fine grooves on top.
private struct PictureRecord: View {
    let url: URL?
    let r: CGFloat
    let dark: Bool
    var body: some View {
        let hub = max(4, r * 0.045), ring = max(2, r * 0.025), side = r * 1.91
        ZStack {
            Circle().fill(NSColor(hex: "#0B090B").color).shadow(color: .black.opacity(0.4), radius: r * 0.06, y: r * 0.04)
            TurningCover(url: url, side: side)
            Canvas { g, size in
                for q in stride(from: 5, to: size.width / 2, by: 5.6) { g.stroke(Path(ellipseIn: CGRect(x: size.width / 2 - q, y: size.width / 2 - q, width: 2 * q, height: 2 * q)), with: .color(.black.opacity(0.12)), lineWidth: 0.6) }
            }.frame(width: side, height: side).allowsHitTesting(false)
            AngularGradient(stops: [.init(color: .white.opacity(0), location: 0), .init(color: .white.opacity(0.25), location: 0.05), .init(color: .white.opacity(0), location: 0.14), .init(color: .white.opacity(0), location: 0.48), .init(color: .white.opacity(0.2), location: 0.54), .init(color: .white.opacity(0), location: 0.64)], center: .center, startAngle: .degrees(-70), endAngle: .degrees(290))
                .clipShape(Circle()).overlay { Circle().strokeBorder(.white.opacity(0.2), lineWidth: 1) }.frame(width: side, height: side).allowsHitTesting(false)
            Circle().fill(NSColor(hex: "#0A080A").color.opacity(0.8)).frame(width: 2 * (hub + ring), height: 2 * (hub + ring))
            Spun(from: 40, dark: dark).frame(width: 2 * hub, height: 2 * hub)
        }.frame(width: 2 * r, height: 2 * r)
    }
}

// MARK: - The record player

/// Metal turned on a lathe, seen from above: soft light and dark turns.
private struct Spun: View {
    var from: Double = 0
    let dark: Bool
    var body: some View {
        let c = (dark ? ["#8C8886", "#3B3837", "#6D6967", "#2F2C2B"] : ["#FFFFFF", "#B9B3AC", "#F3EFEA", "#A7A099"]).map { NSColor(hex: $0).color }
        let places: [CGFloat] = [0, 0.09, 0.17, 0.27, 0.38, 0.5, 0.59, 0.7, 0.82, 0.92, 1]
        Circle().fill(AngularGradient(stops: places.enumerated().map { .init(color: $0.offset == 10 ? c[0] : c[$0.offset % 4], location: $0.element) }, center: .center, startAngle: .degrees(from - 90), endAngle: .degrees(from + 270)))
    }
}

/// The arm with its needle on the record. `full` is the long one of the big player, with its joint.
private struct ToneArm: View {
    let joint: CGPoint, disc: CGPoint, r: CGFloat
    var full = false
    let t: Tones
    var body: some View {
        let k = full ? r / 300 : max(r / 300, 0.42), end = CGPoint(x: disc.x + r * 0.6 * cos(0.72), y: disc.y + r * 0.6 * sin(0.72))
        let length = hypot(end.x - joint.x, end.y - joint.y), turn = atan2(joint.x - end.x, end.y - joint.y)
        let metal = Gradient(colors: (t.dark ? ["#4A4645", "#A9A4A1", "#55504E"] : ["#A39C95", "#FFFFFF", "#8F8882"]).map { NSColor(hex: $0).color })
        let back: CGFloat = full ? 70 : 46, weight: CGFloat = full ? 17 : 15, high: CGFloat = full ? 92 : 66, tall: CGFloat = full ? 46 : 38, head: CGFloat = full ? 11 : 10, grip: CGFloat = full ? 30 : 28
        ZStack(alignment: .topLeading) {
            Circle().fill(NSColor(hex: t.dark ? "#211E1E" : "#EFEBE7").color).shadow(color: .black.opacity(0.28), radius: full ? 4.5 : 3.5, y: full ? 3 : 2).round(joint.x, joint.y, r * (full ? 0.135 : 0.13))
            Canvas { g, _ in
                g.translateBy(x: joint.x, y: joint.y); g.rotate(by: .radians(turn))
                // A box around the arm's own middle line.
                func bar(_ half: CGFloat, _ y: CGFloat, _ h: CGFloat, _ round: CGFloat, _ fill: GraphicsContext.Shading) { g.fill(Path(roundedRect: CGRect(x: -half, y: y, width: 2 * half, height: h), cornerRadius: round), with: fill) }
                func shine(_ half: CGFloat) -> GraphicsContext.Shading { .linearGradient(metal, startPoint: CGPoint(x: -half, y: 0), endPoint: CGPoint(x: half, y: 0)) }
                bar(4.5 * k, -back * k, length + (back - 12) * k, 4.5 * k, shine(4.5 * k))
                bar(weight * k, -high * k, tall * k, 7 * k, shine(weight * k))
                if full { bar(weight * k, -62 * k, 2.5 * k, 0, .color(.black.opacity(0.28))) }
                bar(head * k, length - grip * k, (full ? 50 : 46) * k, 5.5 * k, .color(NSColor(hex: t.dark ? "#0E0C0D" : "#1C181A").color))
                bar(head * k, length + (full ? 10 : 8) * k, 4 * k, 0, .color(t.pill.color))
            }
            .shadow(color: .black.opacity(0.34), radius: (full ? 4 : 3) * k, y: (full ? 9 : 6) * k)
        }.allowsHitTesting(false)
    }
}

/// Platter, record and arm as one picture. `arm`: where its joint is, seen from the middle of the record.
private struct SmallDeck: View {
    let url: URL?, centre: CGPoint, r: CGFloat
    var arm = CGPoint(x: 1.24, y: -0.78)
    /// The cover over the whole record.
    var printed = false
    let t: Tones
    var body: some View {
        ZStack(alignment: .topLeading) {
            Spun(dark: t.dark).shadow(color: .black.opacity(t.dark ? 0.6 : 0.26), radius: r * 0.05, y: r * 0.03).round(centre.x, centre.y, r * 1.08)
            if printed { PictureRecord(url: url, r: r, dark: t.dark).round(centre.x, centre.y, r) } else { BlackRecord(url: url, r: r, dark: t.dark).round(centre.x, centre.y, r) }
            ToneArm(joint: CGPoint(x: centre.x + r * arm.x, y: centre.y + r * arm.y), disc: centre, r: r, t: t)
        }
    }
}

/// The record player on Home.
private struct HomeDeck: View {
    let url: URL?, dw: CGFloat, dk: CGFloat
    let plate: Color
    let t: Tones
    var body: some View {
        let r = dk * 0.415, x = dk * 0.45, y = dk * 0.5
        Board(w: dw, h: dk) {
            RoundedRectangle(cornerRadius: dk * 0.07, style: .continuous).fill(plate).shadow(color: .black.opacity(0.28), radius: 25, y: 20)
            VinylRecord(r: r, hole: .clear) { TurningCover(url: url, side: r * 0.84); Circle().fill(plate).frame(width: 14, height: 14) }.at(x - r, y - r)
            arm(CGPoint(x: x, y: y), r)
        }
    }

    private func arm(_ mid: CGPoint, _ r: CGFloat) -> some View {
        let metal = t.dark ? NSColor(hex: "#8C8488").color : .ink, x = dw - dk * 0.11, y = dk * 0.13
        return Canvas { g, _ in
            var tube = Path(), needle = Path()
            tube.move(to: CGPoint(x: x, y: y))
            tube.addCurve(to: CGPoint(x: mid.x + r * 0.74, y: mid.y + r * 0.41), control1: CGPoint(x: x + dk * 0.01, y: y + dk * 0.3), control2: CGPoint(x: x - dk * 0.01, y: y + dk * 0.47))
            tube.move(to: CGPoint(x: x, y: y)); tube.addLine(to: CGPoint(x: x - dk * 0.004, y: y - dk * 0.085))
            needle.move(to: CGPoint(x: mid.x + r * 0.76, y: mid.y + r * 0.39)); needle.addLine(to: CGPoint(x: mid.x + r * 0.65, y: mid.y + r * 0.485))
            func dot(_ q: CGFloat, _ c: Color) { g.fill(Path(ellipseIn: CGRect(x: x - q, y: y - q, width: 2 * q, height: 2 * q)), with: .color(c)) }
            dot(dk * 0.062, metal)
            g.stroke(tube, with: .color(metal), style: StrokeStyle(lineWidth: dk * 0.02, lineCap: .round, lineJoin: .round))
            dot(dk * 0.026, t.pill.color)
            g.stroke(needle, with: .color(t.pill.color), style: StrokeStyle(lineWidth: dk * 0.045, lineCap: .round))
        }.allowsHitTesting(false)
    }
}

// MARK: - Crates and wood

/// A record standing in a crate: its top edge with the name, or the whole front when it's the first one.
private struct CrateRecord: View {
    let title: String, note: String, url: URL?
    let W: CGFloat, H: CGFloat, tab: CGFloat, front: Bool
    let t: Tones
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14)
        WithCover(url) { colour in
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    FitText(text: title, size: tab > 50 ? 16 : 15, letters: .plain(.bold), colour: t.white).frame(minWidth: W * 0.4, alignment: .leading)
                    Spacer(minLength: 0)
                    Text(note).letters(13).lineLimit(1).layoutPriority(1)
                }.padding(.horizontal, 16).frame(height: tab)
                if front { Cover(url, W) }
            }
            .frame(width: max(0, W), height: max(0, H), alignment: .top).background(t.calm(colour, 0.05).color)
            .overlay(alignment: .top) { if !front { LinearGradient(colors: [.clear, .black.opacity(t.dark ? 0.42 : 0.26)], startPoint: .top, endPoint: .bottom).frame(height: tab * 0.55).padding(.top, tab * 0.45) } }
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.18)).frame(height: 1) }
            .paint(t.white).clipShape(shape).contentShape(shape)
            .background { shape.fill(.black).shadow(color: .black.opacity(0.3), radius: 7, y: -5) }
        }
    }
}

/// A song of the queue as a record in the crate. The next one shows its cover and has the buttons.
private struct QueueRecord: View {
    let item: MediaItem
    let number: Int
    let W: CGFloat, tab: CGFloat
    let t: Tones
    /// How high the front record is; nil for the ones behind it.
    let front: CGFloat?
    var body: some View {
        let H = front ?? tab + 16, low: CGFloat = front == nil ? 0 : 16, shape = UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: low, bottomTrailingRadius: low, topTrailingRadius: 14)
        WithCover(item.thumbnail) { cover in
            let colour = t.calm(cover, 0.05), cw = min(W * 0.6, H * 1.5)
            Board(w: W, h: H) {
                LinearGradient(stops: [.init(color: colour.mixed(with: .white, 0.12).color, location: 0), .init(color: colour.color, location: 14 / max(H, 15))], startPoint: .top, endPoint: .bottom)
                if front != nil { Cover(item.thumbnail, cw, H, focus: 0.4).mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.6)], startPoint: .leading, endPoint: .trailing)).at(W - cw, 0) }
                HStack(spacing: 14) {
                    Text("\(number)").font(.system(size: 15, weight: .bold).monospacedDigit()).fixedSize().frame(minWidth: 20, alignment: .leading)
                    FitText(text: item.title, size: 16, letters: .plain(.bold), colour: t.white).frame(maxWidth: front == nil ? .infinity : W * 0.44, alignment: .leading)
                    if front == nil {
                        if W > 480 { Text(item.artistLine).letters(13).lineLimit(1).frame(maxWidth: W * 0.34, alignment: .trailing).fixedSize(horizontal: item.artistLine.count < 24, vertical: false) }
                        Length(item: item)
                    }
                }.padding(.horizontal, 18).at(0, 0, w: W, h: tab, .leading)
                if front != nil { words(H).at(18, tab, w: W * 0.5, h: H - tab - 70, .bottomLeading) }
            }.paint(t.white).clipShape(shape).background { shape.fill(.black).shadow(color: .black.opacity(0.28), radius: 7, y: -5) }
        }
    }

    private func words(_ H: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if H > 190 { FitText(text: item.title, size: min(74, H * 0.26), colour: t.white).padding(.leading, -2) }
            NextIn(words: item.artistLine + ", in ").letters(14, .semibold)
        }
    }
}

/// A board of walnut.
private struct Walnut: View {
    let dark: Bool, radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius), light = dark ? 0.02 : 0.07, grain = dark ? Color.black.opacity(0.16) : NSColor(hex: "#3C1905").color.opacity(0.16)
        shape.fill(LinearGradient(colors: (dark ? ["#4A3324", "#2C1D14"] : ["#A8683C", "#7C4524"]).map { NSColor(hex: $0).color }, startPoint: .top, endPoint: .bottom))
            .overlay {
                Canvas { g, size in
                    // Thin lines that lean by one degree.
                    let lean = size.height * 0.0175
                    for x in stride(from: 0, to: size.width + lean, by: 13) {
                        var dark = Path(), pale = Path()
                        dark.move(to: CGPoint(x: x + 0.5, y: 0)); dark.addLine(to: CGPoint(x: x + 0.5 - lean, y: size.height))
                        pale.move(to: CGPoint(x: x + 5.5, y: 0)); pale.addLine(to: CGPoint(x: x + 5.5 - lean, y: size.height))
                        g.stroke(dark, with: .color(grain), lineWidth: 1); g.stroke(pale, with: .color(.white.opacity(light)), lineWidth: 1)
                    }
                }.clipShape(shape)
            }
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.24)).frame(height: 1).padding(.horizontal, radius * 0.6) }
    }
}

/// A sheet with a half circle cut out of its left edge.
private struct CutOut: Shape {
    let r: CGFloat
    func path(in box: CGRect) -> Path {
        var p = Path(box)
        p.addEllipse(in: CGRect(x: box.minX - r, y: box.midY - r, width: 2 * r, height: 2 * r))
        return p
    }
}

/// Gives its content the main colour of a cover at full strength, also in dark mode. The theme calms it itself.
private struct FullColour<Content: View>: View {
    let url: URL?
    let content: (NSColor) -> Content
    init(_ url: URL?, @ViewBuilder content: @escaping (NSColor) -> Content) { self.url = url; self.content = content }
    var body: some View { WithCoverColour(url: url) { content(CoverColours.resolved($0, dark: false)) } }
}
