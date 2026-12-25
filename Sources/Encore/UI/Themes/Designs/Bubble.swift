// Bubble: circles that push each other aside. Bigger means you play it more.
// The mock-up it follows is branding/themes/Bubble/theme.js.

import SwiftUI

final class BubbleDesign: ThemeDesign {
    override var round: CGFloat { 99 }

    // MARK: Pieces

    /// The buttons of a page: Play in the text colour, the rest see-through.
    private func buttons(_ c: TopContent) -> ActionRow { ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink) }

    /// The biggest size at which all these names are no wider than `room`.
    private func sameSize(_ names: [String], room: CGFloat, most: CGFloat, font: NSFont) -> CGFloat {
        let widest = names.map { ($0 as NSString).size(withAttributes: [.font: font]).width / font.pointSize }.max() ?? 1
        return min(most, room / max(widest, 0.1)).rounded(.down)
    }

    /// Round covers in rows, the name and a few words centred under each.
    private func rounds(_ s: PageSection, _ W: CGFloat, ideal: CGFloat = 170, sub: @escaping (MediaItem) -> String = { $0.maker }) -> AnyView {
        let n = columns(W, ideal, 4, 8)
        return Columns(items: whole(s, n), n: n, gap: 20, rowGap: 26, W: W) { c, _, w in
            ItemButton(item: c, list: s.all ?? s.items) { _ in
                VStack(spacing: 0) {
                    Ball(url: c.thumbnail, d: w, person: c.kind == .artist)
                    FitText(text: c.title, size: 14, letters: .plain(.semibold), colour: self.t.ink, centred: true).padding(.top, 12)
                    if !sub(c).isEmpty { Text(sub(c)).letters(13).foregroundStyle(self.t.dim).lineLimit(1) }
                }.frame(width: w)
            }
        }.any()
    }

    /// The first ones of a section. Everything when there is no "See all" that leads to the rest.
    private func shown(_ s: PageSection, _ most: Int) -> [MediaItem] { s.more == nil ? s.items : Array(s.items.prefix(most)) }

    /// Songs in quiet pills.
    private func drops(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let wide = W > 1000
        return Columns(items: shown(s, wide ? 9 : 8), n: wide ? 3 : 2, W: W) { g, _, _ in
            ItemButton(item: g, list: s.all ?? s.items) { playing in
                HStack(spacing: 13) {
                    Ball(url: g.thumbnail, d: 58)
                    VStack(alignment: .leading, spacing: 0) {
                        FitText(text: g.title, size: 14, letters: .plain(.semibold), colour: self.t.ink)
                        Text(g.artistLine).letters(13).foregroundStyle(self.t.dim).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    if playing { Bars() }
                    Length(item: g).foregroundStyle(self.t.dim)
                }
                .padding(.leading, 6).padding(.trailing, 22).frame(height: 70).background(self.t.soft, in: Capsule())
            }
        }.any()
    }

    /// A section with content of its own under the usual heading.
    private func part(_ s: PageSection?, _ w: CGFloat, _ body: (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        return [PageRow(s.id + ".title", 27, gap: 16) { SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: w - 56).padding(.horizontal, 28) },
                PageRow(s.id, 300) { body(s, w - 56).padding(.horizontal, 28) }]
    }
    /// The other sections of a page. People have no words under their name here.
    private func rest(_ list: [PageSection], _ w: CGFloat) -> [PageRow] {
        list.flatMap { s in s.kind == .people ? part(s, w) { self.rounds($0, $1, sub: { _ in "" }) } : section(s, w) }
    }

    /// The first row of a page: its name, a few quiet words, and buttons at the right.
    private func heading(_ name: String, _ sub: String = "", _ w: CGFloat, right: AnyView = AnyView(EmptyView())) -> some View {
        HStack(spacing: 14) {
            title(name).fixedSize()
            Text(sub).letters(14).foregroundStyle(t.dim).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            right
        }.besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
    }

    // MARK: The kit

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView { longDrops(s, W, n: songColumns(s, W, 390), h: 68, pad: 7, cover: 54) }

    /// Songs in long bubbles, each with the colours of its own cover.
    private func longDrops(_ s: PageSection, _ W: CGFloat, n: Int, h: CGFloat, pad: CGFloat, cover: CGFloat) -> AnyView {
        Columns(items: s.items, n: n, gap: 12, W: W) { g, k, _ in
            SongCard(item: g, k: k % 3, n: 3, list: s.all ?? s.items, playlist: s.playlist, h: h, radius: h / 2, pad: pad, playing: self.t.bright, sub: g.artistLine, t: self.t) { _, _ in
                Ball(url: g.thumbnail, d: cover)
                if s.ranked { Text("\(s.start + k + 1)").font(self.look.theme.poster(32)).fixedSize().frame(width: 34) }
            }
        }.any()
    }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView { rounds(s, W, ideal: 235) }

    /// Many people lie in each other's gaps; a few stand in a row.
    override func people(_ s: PageSection, _ W: CGFloat) -> AnyView {
        guard s.items.count > 11 else { return rounds(s, W, sub: { _ in "Artist" }) }
        let n = W > 1200 ? 6 : W > 900 ? 5 : W > 640 ? 4 : 3, p = W / (CGFloat(n) + 0.5), d = p - 12, list = s.rows == nil ? s.items : whole(s, n)
        return offsetRows(list, W, n: n, p: p, d: d, row: p * 0.88, edge: 6) { a in
            ZStack {
                Ball(url: a.thumbnail, d: d, person: true)
                Shade(d: d)
                FitText(text: a.title, size: d * 0.17, lines: 2, colour: self.t.white, centred: true).frame(width: d * 0.8)
            }.clipShape(Circle())
        }
    }

    /// Circles in rows; every second row lies in the gaps of the one above.
    private func offsetRows<V: View>(_ list: [MediaItem], _ W: CGFloat, n: Int, p: CGFloat, d: CGFloat, row: CGFloat, edge: CGFloat, @ViewBuilder _ circle: @escaping (MediaItem) -> V) -> AnyView {
        let rows = (list.count + n - 1) / n
        return Board(w: W, h: CGFloat(max(0, rows - 1)) * row + d) {
            ForEach(Array(list.enumerated()), id: \.element.id) { k, item in
                ItemButton(item: item) { _ in circle(item) }
                    .at((CGFloat(k % n) + (k / n % 2 == 1 ? 0.5 : 0)) * p + edge, CGFloat(k / n) * row, w: d, h: d)
            }
        }.any()
    }

    override func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 1050 ? 6 : W > 640 ? 4 : 3, p = W / (CGFloat(n) + 0.5), d = p - 10
        let z = max(d * 0.1, sameSize(s.items.map(\.title), room: d * 0.72, most: d * 0.2, font: look.theme.posterNS(100)))
        return offsetRows(s.items, W, n: n, p: p, d: d, row: p * 0.866, edge: 5) { m in
            let c = Moods.colour(m.title, tile: m.tileColor, self.t)
            ZStack {
                MoodPicture(title: m.title, colour: c, clear: UnitPoint(x: -1, y: 0), full: .topLeading)
                // Lets the picture show at the rim only, as a ring.
                RadialGradient(stops: [.init(color: c.color.opacity(0.67), location: 0.35), .init(color: c.color.opacity(0), location: 0.78)], center: .center, startRadius: 0, endRadius: d * 0.707)
                VStack(spacing: d * 0.05) {
                    if let icon = Moods.icon(m.title) { Icon(icon, d * 0.25) }
                    FitText(text: m.title, size: z, colour: self.t.on(c), centred: true, tracking: -0.025).frame(width: d * 0.8).padding(.bottom, -0.16 * z)
                }
            }.paint(self.t.on(c)).frame(width: d, height: d).clipShape(Circle())
        }
    }

    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let s = clamp(200, h * 0.38, 340)
        return HStack(spacing: 40) {
            Ball(url: c.url, d: s).shadow(color: .black.opacity(0.3), radius: 22, y: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(c.small).letters(14, .semibold).lineLimit(1)
                FitText(text: c.title, size: min(130, s * 0.4), colour: self.t.ink).padding(.top, 4).padding(.bottom, 2).padding(.leading, -2)
                Text(c.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
                self.buttons(c)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 28).padding(.top, 28).frame(width: w).paint(t.ink).any()
    }

    override func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { Ball(url: url, d: s).any() }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        let shape = RoundedRectangle(cornerRadius: 34, style: .circular)
        return inner.frame(width: W - 8).padding(4).background(t.panel(cover).color).clipShape(shape).overlay(shape.strokeBorder(t.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.42), radius: 40, y: 30).paint(t.ink).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 54, style: .circular)).shadow(color: .black.opacity(0.38), radius: 32, y: 26).any()
    }

    /// Covers for the start screen: what you played last, or those of your moods.
    private var startCovers: [URL] {
        var seen = Set<URL>()
        return (PlayStats.shared.recent(40).compactMap(\.thumbnail) + AppModel.shared.moodCovers.sorted { $0.key < $1.key }.map(\.value)).filter { seen.insert($0).inserted }
    }

    /// One big circle with the name, eight covers around it.
    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        let r = min(h * 0.27, w * 0.175), covers = startCovers
        // Where each cover stands, and how big it is, in parts of the big circle.
        let spots: [(x: CGFloat, y: CGFloat, s: CGFloat)] = [(-1.5, -0.42, 0.42), (1.46, -0.5, 0.36), (-1.36, 0.62, 0.34), (1.52, 0.42, 0.46), (-2.35, 0.2, 0.26), (2.3, -0.12, 0.28), (-0.55, -1.28, 0.24), (0.72, 1.3, 0.24)]
        return ZStack {
            Circle().fill(t.deep.color).frame(width: 2 * r, height: 2 * r).shadow(color: .black.opacity(0.34), radius: 30, y: 26)
            VStack(spacing: r * 0.06) { AppMark(size: r * 0.8); Poster("Encore", r * 0.42).foregroundStyle(t.white) }
            ForEach(Array(spots.enumerated()), id: \.offset) { k, p in
                Group {
                    if covers.indices.contains(k) { Ball(url: covers[k], d: 2 * p.s * r) } else { Circle().fill(self.t.word(k)).opacity(0.5) }
                }.frame(width: 2 * p.s * r, height: 2 * p.s * r).offset(x: p.x * r, y: p.y * r)
            }
        }.frame(width: w, height: h).any()
    }

    // MARK: Home

    /// The artists you play most, taken from what you listened to in Encore.
    private func mostPlayed() -> [MediaItem] {
        var plays: [String: (artist: ArtistRef, count: Int, cover: URL?)] = [:]
        for e in PlayStats.shared.entries.values.sorted(by: { ($0.count, $0.track.videoId) > ($1.count, $1.track.videoId) }) {
            guard let a = e.track.artists.first, let id = a.browseId else { continue }
            plays[id] = (a, (plays[id]?.count ?? 0) + e.count, plays[id]?.cover ?? e.track.thumbnail)
        }
        return plays.sorted { ($0.value.count, $0.key) > ($1.value.count, $1.key) }.prefix(16).map { id, p in
            MediaItem(id: id, kind: .artist, title: p.artist.name, subtitle: "\(p.count) plays", thumbnail: p.cover, browseId: id)
        }
    }

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let artists = mostPlayed()
        // New listeners have no favourites yet: the first shelf and the songs picked for them take the circles.
        let known = artists.count > 8, head = known ? PageSection(id: "most", title: "Who you play most", kind: .people, items: artists) : c.first
        var seen = Set<String>()
        let items = known ? artists : ((c.first?.items ?? []) + (c.quick?.items ?? [])).filter { seen.insert($0.title).inserted }
        var rows: [PageRow] = []
        if let head, !items.isEmpty {
            rows.append(PageRow("circles", h - 76, gap: 26) {
                Board(w: w, h: h - 76) {
                    SectionHead(section: head, t: self.t) { self.title(head.title) }.besidePill().at(28, 18, w: w - 56, h: 38, .leading)
                    ForEach(Array(zip(BubblePacking.spots(items.count, w, h), items).enumerated()), id: \.element.1.id) { k, pair in
                        self.homeBall(pair.1, r: pair.0.r, first: k == 0, list: items).at(pair.0.x - pair.0.r, pair.0.y - pair.0.r)
                    }
                }
            })
        }
        rows += part(c.again, w) { self.rounds($0, $1) } + part(c.quick, w) { self.drops($0, $1) } + part(c.moods, w) { self.moods($0, $1) }
        if known { rows += part(c.first, w) { self.rounds($0, $1) } }
        return rows + c.sections.flatMap { s in s.kind == .cards ? part(s, w) { self.rounds($0, $1) } : rest([s], w) }
    }

    /// One circle on Home. The first has a ring, a play button and a few words.
    private func homeBall(_ item: MediaItem, r: CGFloat, first: Bool, list: [MediaItem]) -> some View {
        ItemButton(item: item, list: list) { _ in
            ZStack {
                Ball(url: item.thumbnail.map { Thumbs.upscale($0, size: r > 90 ? 700 : 400) }, d: 2 * r, person: item.kind == .artist)
                Shade(d: 2 * r)
                RoundName(text: item.title, size: r * (first ? 0.4 : 0.42), w: 2 * r * (first ? 0.78 : 0.9), lineHeight: 0.96, colour: self.t.white).offset(y: first ? -0.26 * r : 0)
                if first {
                    VStack(spacing: r * 0.05) {
                        Icon("play", r * 0.156).offset(x: r * 0.01).foregroundStyle(Color.ink).frame(width: r * 0.34, height: r * 0.34).background(self.t.whiteFill, in: Circle()).shadow(color: .black.opacity(0.28), radius: 9, y: 6)
                        Text(item.kind == .artist ? item.subtitle : item.kind.isPlayable ? item.artistLine : item.maker).letters(14, .bold).lineLimit(1).frame(width: r * 1.3)
                    }.frame(width: 2 * r, height: r * 0.76, alignment: .top).offset(y: r * 0.62)
                }
            }
            .paint(self.t.white).frame(width: 2 * r, height: 2 * r).clipShape(Circle())
            .background { if first { Circle().fill(self.t.pill.color).padding(self.t.dark ? -4 : -6).shadow(color: .black.opacity(0.35), radius: 22, y: 18) } }
        }
    }

    // MARK: Explore and Library

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let charts = c.charts?.items ?? []
        var bubbles = charts.enumerated().map { k, g in CombBubble(item: g, words: "Number \(k + 1)") }
        bubbles += (c.sections.flatMap(\.items) + (c.new?.items ?? [])).filter { $0.kind != .mood }.map { CombBubble(item: $0, words: $0.kind.isPlayable ? "Song" : $0.kindName) }
        let name = c.charts?.title ?? "Explore"
        return [PageRow("head", 74, gap: 0) { self.heading(name, "Swipe or drag, any way you like", w, right: c.charts?.more.map { Button("See all", action: $0).buttonStyle(Lively()).letters(14, .semibold).foregroundStyle(self.t.dim).any() } ?? AnyView(EmptyView())) },
                PageRow("comb", max(504, h - 176)) { Comb(bubbles: bubbles, list: charts, W: w, H: max(504, h - 176), t: self.t) }]
            + part(c.new, w) { self.rounds($0, $1) } + part(c.moods, w) { self.moods($0, $1) } + c.sections.flatMap { s in s.kind == .cards ? part(s, w) { self.rounds($0, $1) } : rest([s], w) }
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let lists = c.playlists?.items ?? [], H = max(504, h - 176)
        let liked = MediaItem(id: "liked", kind: .playlist, title: c.liked.title, subtitle: c.liked.sub, thumbnail: c.liked.url, browseId: "VLLM")
        func last(_ s: String) -> String { s.components(separatedBy: ", ").last ?? s }
        let songs = c.uploads?.items ?? []
        let bubbles = [CombBubble(item: liked, words: c.liked.sub.components(separatedBy: ", ").first ?? "")] + lists.map { CombBubble(item: $0, words: last($0.maker)) }
            + (c.artists?.items ?? []).map { CombBubble(item: $0, words: "Artist") } + songs.map { CombBubble(item: $0, words: "Song") }
        // When there are more playlists than circles, they all follow below.
        let shown = Comb.shape(bubbles.count, w, H), all = shown.rows > 3 && lists.count + 1 > Comb.count(shown.rows, shown.columns)
        return [PageRow("head", 74, gap: 0) { HStack(spacing: 14) { self.title("Library"); Spacer(minLength: 0); self.tabs(c) }.besidePill().padding(.horizontal, 28).frame(width: w, height: 74) },
                PageRow("comb", H) { Comb(bubbles: bubbles, list: songs, W: w, H: H, t: self.t) }]
            + part(c.uploads, w) { self.drops($0, $1) } + (all ? part(c.playlists, w) { self.rounds($0, $1) } : [])
    }

    /// Playlists, Songs, Albums … and New playlist.
    private func tabs(_ c: LibraryContent) -> some View {
        HStack(spacing: 14) { c.tabs; Pill(title: "New playlist", icon: "plus", fill: t.ink, text: t.page.color, small: true, action: c.newPlaylist) }
    }

    // MARK: Album, artist, search, settings

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, d = clamp(210, min(h * 0.46, W * 0.4), 430), n = W > 1200 ? 4 : W > 560 ? 2 : 1
        return [PageRow("head", 74, gap: 8) { self.heading("Album", "", w) },
                PageRow("top", d + 14, gap: 36) {
                    HStack(spacing: 44) {
                        RingedBall(url: c.top.url, d: d, ring: self.t.dark ? 4 : 7, t: self.t).padding(7)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(c.top.small).letters(14, .semibold).lineLimit(1)
                            FitText(text: c.top.title, size: min(150, (W - d) * 0.2), colour: self.t.ink).padding(.top, 4).padding(.bottom, 2).padding(.leading, -3)
                            Text(c.top.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 18)
                            self.buttons(c.top)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.horizontal, 28).frame(width: w)
                },
                PageRow("tracks", CGFloat((c.tracks.count + n - 1) / n) * 69) {
                    Columns(items: c.tracks, n: n, gap: 17.6, rowGap: 11, down: true, W: W) { g, k, _ in
                        SongCard(item: g, k: k, n: c.tracks.count, list: c.tracks, h: 58, radius: 29, pad: 7, playing: self.t.bright, t: self.t) { on, _ in
                            Text("\(k + 1)").letters(14, .bold).foregroundStyle(on ? self.t.white : .ink).frame(width: 44, height: 44).background(on ? Color.ink : .white.opacity(0.9), in: Circle())
                        }
                    }.padding(.horizontal, 28)
                }] + c.sections.flatMap { s in s.kind == .cards ? part(s, w) { self.rounds($0, $1) } : rest([s], w) }
    }

    /// The artist is one huge circle, cut off by the corner of the page.
    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let D = min(w * 0.54, h * 0.86), hh = D * 0.72, tw = w - D * 0.9 - 28
        return [PageRow("top", hh, gap: 26) {
            Board(w: w, h: hh) {
                Circle().fill(self.t.pill.color).padding(self.t.dark ? -5 : -9).at(w - D * 0.88, -D * 0.3, w: D, h: D)
                Cover(c.top.url, D, symbol: "person.fill").scaleEffect(1.02).offset(y: D * 0.2).frame(width: D, height: D).background(.black).clipShape(Circle()).at(w - D * 0.88, -D * 0.3)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Artist").letters(14, .semibold)
                    FitText(text: c.top.title, size: min(170, (w - D * 0.9) * 0.3, hh * 0.28), lines: 2, colour: self.t.ink).padding(.vertical, 6).padding(.leading, -3)
                    Text([c.top.small, c.top.sub].filter { !$0.isEmpty && $0 != "Artist" }.joined(separator: ", ")).letters(14, .semibold).lineLimit(1).padding(.bottom, 18)
                    self.buttons(c.top)
                }.at(28, 0, w: tw, h: hh, .leading)
            }.clipped()
        }] + part(c.songs, w) { self.ringed($0, $1) } + part(c.albums, w) { self.rounds($0, $1, ideal: 210) }
            + c.sections.flatMap { s in s.kind == .cards ? part(s, w) { self.rounds($0, $1) } : rest([s], w) }
    }

    /// The best known songs; the ring around each says how much it is played compared with the first.
    private func ringed(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = W > 1000 ? 7 : W > 760 ? 6 : 5, much = [1, 0.86, 0.8, 0.71, 0.62, 0.55, 0.48]
        return Columns(items: shown(s, n), n: n, gap: W > 1000 ? 26 : 18, rowGap: 26, W: W) { g, k, d in
            ItemButton(item: g, list: s.all ?? s.items) { _ in
                VStack(spacing: 0) {
                    ZStack {
                        Circle().inset(by: 4).stroke(self.t.line, lineWidth: 7)
                        Circle().inset(by: 4).trim(from: 0, to: much[min(k, 6)]).stroke(self.t.pill.color, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                        Ball(url: g.thumbnail, d: d - 28)
                    }.frame(width: d, height: d)
                    FitText(text: g.title, size: 15, letters: .plain(.bold), colour: self.t.ink, centred: true).padding(.top, 12)
                    Text(g.artistLine).letters(13).foregroundStyle(self.t.dim).lineLimit(1).padding(.top, 1)
                }.frame(width: d)
            }
        }.any()
    }

    /// The best match is the one big bubble; the songs stand apart on the right.
    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let W = w - 56, two = W > 760, lw = c.top == nil ? 0 : two ? W * 0.4 : W, d = two ? min(lw * 0.86, h * 0.46) : min(220, W * 0.36)
        let n = Int(clamp(4, ((h - 220) / 78).rounded(.down), 8))
        var songs = c.songs
        songs?.items = c.songs.map { shown($0, n) } ?? []
        let words = c.top.map { top in
            VStack(alignment: two ? .center : .leading, spacing: 0) {
                Text(top.small).letters(14, .semibold).lineLimit(1)
                FitText(text: top.title, size: min(104, lw * (two ? 0.2 : 0.13)), colour: self.t.ink, centred: two).padding(.top, 4).padding(.bottom, 2)
                Text(top.sub).letters(14, .semibold).lineLimit(1).padding(.bottom, 16)
                self.buttons(top)
            }
        }
        let list = songs.map { s in
            VStack(alignment: .leading, spacing: 16) {
                SectionHead(section: s, t: self.t) { self.title(s.title) }
                self.longDrops(s, two ? W - lw - (c.top == nil ? 0 : 36) : W, n: 1, h: 66, pad: 6, cover: 54)
            }
        }
        let ball = c.top.map { RingedBall(url: $0.url, d: d, ring: self.t.dark ? 5 : 8, t: self.t) }
        return [PageRow("field", 78, gap: 14) { c.field }, PageRow("top", 620, gap: 54) {
            Group {
                if two { HStack(spacing: 36) { if let ball { VStack(spacing: 24) { ball; words }.frame(width: lw) }; list } }
                else { VStack(alignment: .leading, spacing: 34) { if let ball { HStack(spacing: 30) { ball; words } }; list } }
            }.padding(.horizontal, 28).frame(width: w, alignment: .leading).paint(self.t.ink)
        }] + c.sections.flatMap { s in s.kind == .cards ? part(s, w) { self.rounds($0, $1) } : rest([s], w) }
    }

    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, d = min(112, columnWidth(W, W > 900 ? c.parts.count : 5, 10)), n = max(1, Int((W + 10) / (d + 10)))
        let z = sameSize(c.parts.map(\.short), room: d * 0.8, most: 15, font: .systemFont(ofSize: 100, weight: .bold))
        return VStack(spacing: 0) {
            heading("Settings", "", w)
            VStack(spacing: 12) {
                ForEach(Array(stride(from: 0, to: c.parts.count, by: n)), id: \.self) { from in
                    HStack(spacing: n < c.parts.count ? 10 : (W - d * CGFloat(c.parts.count)) / CGFloat(max(1, c.parts.count - 1))) {
                        ForEach(c.parts[from..<min(from + n, c.parts.count)]) { self.settingsBall($0, c, d, z) }
                    }
                }
            }.padding(.top, 4).padding(.bottom, 24)
            VStack(alignment: .leading, spacing: 8) { title(c.chosen.rawValue); c.controls.frame(width: W - 76, alignment: .leading) }
                .padding(EdgeInsets(top: 26, leading: 38, bottom: 18, trailing: 38)).background(t.soft, in: RoundedRectangle(cornerRadius: 44, style: .circular))
        }.frame(width: w).any()
    }

    /// One part of Settings as a circle.
    private func settingsBall(_ p: SettingsView.Section, _ c: SettingsContent, _ d: CGFloat, _ z: CGFloat) -> some View {
        let fill = p == c.chosen ? t.bright : t.deep
        return Button { c.choose(p) } label: {
            VStack(spacing: 4) { Icon(p.rawValue, d * 0.27); Text(p.short).letters(z, .bold).lineLimit(1).fixedSize() }
                .frame(width: d, height: d).foregroundStyle(self.t.on(fill)).background(fill.color, in: Circle()).contentShape(Circle())
        }.buttonStyle(Lively(grows: 1.03)).accessibilityAddTraits(p == c.chosen ? .isSelected : [])
    }

    // MARK: The full-screen player

    /// The time runs around the cover; the buttons are bubbles that lean against each other.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let R = min((h - 124) / 2, w * 0.25), cx = 70 + R, cy = 64 + (h - 64) / 2 - 4, x = cx + R + clamp(28, w * 0.04, 70), W = w - x - 44
        let u = clamp(18, min((W - 26) / 9.8, h * 0.052), 58)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            CoverRing(url: c.url, r: R - 5, line: 9, knob: 11, cover: 2 * (R - 18), t: self.t).shadow(color: .black.opacity(0.35), radius: 25, y: 20).at(cx - R + 5, cy - R + 5)
            VStack(alignment: .leading, spacing: 0) {
                Text(c.item.album.map { "From " + $0.name } ?? "Now playing").letters(14, .semibold).lineLimit(1)
                FitText(text: c.item.title, size: min(190, W * 0.25), lines: 2, colour: self.t.ink).padding(.top, 6).padding(.bottom, 4).padding(.leading, -4)
                Text(c.item.artistLine).letters(19, .semibold).lineLimit(1)
                HStack(spacing: 0) { SongTime(); SongLength() }.font(.system(size: 14, weight: .semibold)).padding(.top, 10).padding(.bottom, h * 0.03)
                self.bubbleKeys(u)
                self.underKeys(u).padding(.top, 16)
                if h > 680, !c.next.isEmpty { self.nextBalls(c.next, min(W, h * 0.5)).padding(.top, h * 0.045) }
            }.at(x, 64, w: W, h: h - 64, .leading)
        }.paint(t.ink).any()
    }

    /// Shuffle, previous, play, next, repeat, by size.
    private func bubbleKeys(_ u: CGFloat) -> some View {
        HStack(spacing: 6) {
            PlayerButton(job: .shuffle, size: u * 1.44, glyph: u * 0.56, fill: t.soft)
            PlayerButton(job: .previous, size: u * 2, glyph: u * 0.78, fill: t.soft)
            PlayDisc(size: u * 2.84, fill: t.ink, sign: t.page.color)
            PlayerButton(job: .next, size: u * 2, glyph: u * 0.78, fill: t.soft)
            PlayerButton(job: .repeats, size: u * 1.44, glyph: u * 0.56, fill: t.soft)
        }
    }

    /// Like stands under Shuffle, plus under Previous, the volume from Pause to Repeat.
    private func underKeys(_ u: CGFloat) -> some View {
        let z = max(36, u * 1.44)
        return Board(w: 9.72 * u + 24, h: z) {
            PlayerButton(job: .like, size: z, glyph: z * 0.42, fill: self.t.soft).at(0.72 * u - z / 2, 0)
            PlayerButton(job: .add, size: z, glyph: z * 0.42, fill: self.t.soft).at(2.44 * u + 6 - z / 2, 0)
            Loudness(h: 9, glyph: 23, gap: 13, faint: 0.12).at(3.5 * u + 14, 0, w: 6.22 * u + 10, h: z, .leading)
        }
    }

    /// The next five songs: the sooner one plays, the bigger its circle.
    private func nextBalls(_ next: [MediaItem], _ room: CGFloat) -> some View {
        let q = 0.8, first = (room - 32) / ((1 - pow(q, 5)) / (1 - q))
        return VStack(alignment: .leading, spacing: 12) {
            Text("Up next").letters(14, .bold)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(next.prefix(5).enumerated()), id: \.element.id) { k, n in QueueButton(item: n) { Ball(url: n.thumbnail, d: first * pow(q, CGFloat(k))) }.help(n.title) }
            }
        }
    }

    /// The line being sung fills the big bubble; the others get smaller the further away they are.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 166, side = w > 820, r = side ? min(H * 0.42, w * 0.18) : 0, x = side ? 28 + 2 * r + clamp(30, w * 0.04, 70) : 28, W = w - x - 34
        let z = min(92, H * 0.135, W * 0.105), after = H > 620 ? 3 : H > 420 ? 2 : 1, s = clamp(17, h * 0.033, 30)
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            if side { CoverRing(url: c.url, r: r, line: 9, t: self.t).at(32, 66 + H / 2 - r) }
            LyricsOr {
                VStack(alignment: .leading, spacing: clamp(8, H * 0.018, 14)) {
                    if H > 520 { LyricBubble(d: -2, s: s, W: W, t: self.t) }
                    LyricBubble(d: -1, s: s, W: W, t: self.t)
                    LyricText(d: 0, size: z, lines: 1).paint(.ink).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(EdgeInsets(top: z * 0.34, leading: z * 0.62, bottom: z * 0.28, trailing: z * 0.62))
                        .background(self.t.pill.color, in: RoundedRectangle(cornerRadius: z * 0.95, style: .circular)).shadow(color: .black.opacity(0.2), radius: 20, y: 16)
                    ForEach(1...after, id: \.self) { LyricBubble(d: $0, s: s, W: W, t: self.t) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }.at(x, 66, w: W, h: H, .leading)
        }.paint(t.ink).any()
    }

    /// The sooner a song plays, the bigger its circle.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = h - 222, R = min(H / 2 - 4, w * 0.17), x = 28 + 2 * R + clamp(18, w * 0.03, 46), W = w - x - 28
        let n = Int(clamp(2, (W / 235).rounded(), 6)), rows = H > 420 ? 2 : 1, ch = H / CGFloat(rows), cw = W / CGFloat(n), y = 122 + H / 2
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            QueueHead(W: w - 56, t: self.t).at(28, 68)
            CoverRing(url: c.url, r: R - 6, line: 9, t: self.t).at(34, y - R + 6)
            LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: BubbleShade.colour.opacity(0.86), location: 0.82)], startPoint: .top, endPoint: .bottom)
                .clipShape(Circle()).allowsHitTesting(false).at(40, y - R + 12, w: 2 * R - 24, h: 2 * R - 24)
            VStack(spacing: 0) { Text("Playing now").letters(14, .semibold); FitText(text: c.item.title, size: R * 0.27, colour: self.t.white, centred: true) }
                .paint(self.t.white).shadow(color: .black.opacity(0.75), radius: 7, y: 2).at(28 + R * 0.36, y + R * 0.2, w: R * 1.28)
            QueueScroll(x: x, y: 122, W: W, h: h) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(stride(from: 0, to: c.next.count, by: n)), id: \.self) { from in
                        Board(w: W, h: ch) {
                            ForEach(from..<min(from + n, c.next.count), id: \.self) { k in
                                let d = max(30, min(cw - 14, ch - 56)) * (1 - 0.36 * min(1, CGFloat(k) / CGFloat(max(1, n * rows - 1))))
                                self.queueBall(c.next[k], k, d, cw, ch).at(cw * CGFloat(k - from), 0)
                            }
                        }
                    }
                }
            }
        }.paint(t.ink).any()
    }

    /// One song of the queue: its circle, its number, and the words under it.
    private func queueBall(_ g: MediaItem, _ k: Int, _ d: CGFloat, _ cw: CGFloat, _ ch: CGFloat) -> some View {
        let cy = (ch - 46) / 2, badge = max(28, d * 0.22)
        return QueueButton(item: g) {
            Board(w: cw, h: ch) {
                Ball(url: g.thumbnail.map { Thumbs.upscale($0, size: 500) }, d: d).shadow(color: .black.opacity(0.26), radius: 13, y: 12).at(cw / 2 - d / 2, cy - d / 2)
                Text("\(k + 1)").letters(max(13, d * 0.09), .bold).foregroundStyle(k == 0 ? .ink : self.t.page.color).frame(width: badge, height: badge)
                    .background(k == 0 ? self.t.pill.color : self.t.ink, in: Circle()).at(cw / 2 - d * 0.44, cy - d * 0.46)
                VStack(spacing: 0) {
                    FitText(text: g.title, size: 14, letters: .plain(.semibold), colour: self.t.ink, centred: true)
                    Group { if k == 0 { NextIn(words: "in ") } else { Text(g.artistLine).lineLimit(1) } }.letters(13).foregroundStyle(self.t.dim)
                }.at(6, cy + d / 2 + 9, w: cw - 12)
            }
        }
    }

    // MARK: The small players

    override var miniLights: CGPoint { CGPoint(x: 120, y: 28) }
    override func tall(_ c: NowContent) -> AnyView {
        let back = t.paleBody(c.cover).color
        return Board(w: 308, h: 398) {
            Circle().fill(back).frame(width: 308, height: 308)
            CoverRing(url: c.url, r: 143, line: 8, t: self.t).at(11, 11)
            LinearGradient(stops: [.init(color: .clear, location: 0.36), .init(color: BubbleShade.colour.opacity(0.86), location: 0.8)], startPoint: .top, endPoint: .bottom)
                .clipShape(Circle()).allowsHitTesting(false).at(23, 23, w: 262, h: 262)
            VStack(spacing: 1) { FitText(text: c.item.title, size: 46, colour: self.t.white, centred: true); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1).padding(.horizontal, 22) }
                .paint(self.t.white).at(54, 172, w: 200)
            Trio(s: 54, fill: self.t.pill.color, sign: .ink, more: true).padding(.horizontal, 14).frame(width: 288, height: 76).background(back, in: Capsule()).at(10, 322)
        }.paint(t.ink).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        Board(w: 384, h: 96) {
            CoverRing(url: c.url, r: 41, line: 5, t: self.t).at(7, 7)
            VStack(alignment: .leading, spacing: 0) { FitText(text: c.item.title, size: 32, colour: self.t.ink); Text(c.item.artistLine).letters(13, .semibold).lineLimit(1) }.at(108, 20, w: 128)
            Trio(s: 48, fill: self.t.pill.color, sign: .ink, gap: 2).at(242, 24)
        }.background(t.paleBody(c.cover).color, in: Capsule()).paint(t.ink).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        Board(w: 340, h: 162) {
            CoverRing(url: c.url, r: 64, line: 7, t: self.t).at(20, 20)
            VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 46, lines: 2, colour: self.t.ink); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }.at(164, 0, w: 158, h: 166, .leading)
        }.paint(t.ink).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        Board(w: 780, h: 256) {
            CoverRing(url: c.url, r: 108, line: 11, t: self.t).at(20, 20)
            VStack(alignment: .leading, spacing: 4) { FitText(text: c.item.title, size: 68, colour: self.t.ink); Text(c.item.artistLine).letters(20, .semibold).lineLimit(1) }.at(268, 0, w: 234, h: 256, .leading)
            Trio(s: 88, fill: self.t.pill.color, sign: .ink, gap: 6).at(514, 84, w: 236, .center)
        }.background(t.paleBody(c.cover).color, in: Capsule()).paint(t.ink).any()
    }
}

// MARK: - Circles

/// A cover cut to a circle, `d` wide.
private struct Ball: View {
    let url: URL?
    let d: CGFloat
    var person = false
    var body: some View { Cover(url, d, symbol: person ? "person.fill" : "music.note").clipShape(Circle()) }
}

/// A round cover with a coloured edge around it.
private struct RingedBall: View {
    let url: URL?
    let d: CGFloat, ring: CGFloat
    let t: Tones
    var body: some View {
        Ball(url: url, d: d).background { Circle().fill(t.pill.color).padding(-ring).shadow(color: .black.opacity(0.3), radius: 24, y: 20) }
    }
}

private enum BubbleShade { static let colour = Color(hex: "#0A060C")! }

/// Darkens the middle of a cover, where the name stands.
private struct Shade: View {
    let d: CGFloat
    var body: some View {
        RadialGradient(stops: [.init(color: BubbleShade.colour.opacity(0.74), location: 0.35), .init(color: BubbleShade.colour.opacity(0.3), location: 1)], center: .center, startRadius: 0, endRadius: d * 0.707)
            .frame(width: d, height: d).clipShape(Circle())
    }
}

/// A name inside a circle, on up to three lines. It gets smaller to fit; a very long one rolls.
private struct RoundName: View {
    let text: String
    let size: CGFloat, w: CGFloat, lineHeight: CGFloat
    let colour: Color
    var body: some View {
        // About how wide the letters are at the smallest size that is still easy to read.
        let letter = max(13, size / 2) * 0.45, longest = text.split(separator: " ").map(\.count).max() ?? 0
        let long = CGFloat(text.count) * letter > w * 2.5 || CGFloat(longest) * letter > w
        FitText(text: text, size: long ? size * 0.75 : size, lines: long ? 1 : 3, colour: colour, centred: true, lineHeight: lineHeight, lyric: !long).frame(width: w)
    }
}

/// Where the circles on Home go: the biggest in the middle, each next one as near to it as it fits.
@MainActor
enum BubblePacking {
    struct Spot { var x, y, r: CGFloat }
    /// The sizes of the sixteen circles on a page of the usual size, the most played first.
    private static let sizes: [CGFloat] = [164, 134, 130, 122, 116, 112, 106, 98, 94, 88, 86, 82, 78, 74, 70, 60]
    private static var made: [String: [Spot]] = [:]

    static func spots(_ count: Int, _ w: CGFloat, _ h: CGFloat) -> [Spot] {
        let n = min(count, sizes.count), key = "\(n) \(w) \(h)"
        if let hit = made[key] { return hit }
        let area = CGRect(x: 16, y: 66, width: max(80, w - 32), height: max(80, h - 160))
        // Fewer circles are larger, so that together they still fill the page.
        let all = sizes.reduce(0) { $0 + $1 * $1 }, used = sizes.prefix(n).reduce(0) { $0 + $1 * $1 }
        var scale = min(sqrt(area.width * area.height / (1396 * 789)) * 1.05 * sqrt(all / max(used, 1)), min(area.width, area.height) * 0.38 / sizes[0])
        var best: [Spot] = []
        while scale > 0.1 {
            if let spots = pack(n, scale, area) { best = spots; if spots.count > min(8, n - 1) { break } }
            scale *= 0.94
        }
        if made.count > 60 { made = [:] }
        made[key] = best
        return best
    }

    /// Places the circles at one scale; nil when one of them finds no room.
    private static func pack(_ n: Int, _ scale: CGFloat, _ a: CGRect) -> [Spot]? {
        var put: [Spot] = []
        for k in 0..<n {
            let r = sizes[k] * scale
            if r < 37, k > 8 { break }
            var near = CGFloat.infinity, spot: Spot?
            for x in stride(from: a.minX + r, through: a.maxX - r, by: 7) {
                for y in stride(from: a.minY + r, through: a.maxY - r, by: 7) {
                    let dx = (x - a.midX) / (a.width / a.height), dy = y - a.midY, d = dx * dx + dy * dy
                    if d < near, put.allSatisfy({ hypot($0.x - x, $0.y - y) > $0.r + r + 6 }) { near = d; spot = Spot(x: x, y: y, r: r) }
                }
            }
            guard let spot else { return nil }
            put.append(spot)
        }
        return put
    }
}

// MARK: - The honeycomb

/// One circle of the honeycomb, with the few words at its foot.
private struct CombBubble { let item: MediaItem; let words: String }

/// Circles like the apps on an Apple Watch: swipe or drag them any way you like, they shrink towards the edge.
/// The most important one stands in the middle, the rest follow around it.
private struct Comb: View {
    struct Spot: Identifiable { let id: Int; let x, y: CGFloat; let bubble: CombBubble }
    let bubbles: [CombBubble]
    /// The songs that play on after the one you click.
    let list: [MediaItem]
    let W: CGFloat, H: CGFloat
    let t: Tones
    @State private var scroller = Scroller()

    static func count(_ rows: Int, _ columns: Int) -> Int { rows * columns + (rows % 4 == 1 ? (rows - 1) / 2 : (rows + 1) / 2) }
    /// How far apart the circles are.
    private var p: CGFloat { clamp(126, min(W * 0.15, H * 0.25), 230) }

    /// The number of rows and columns that suits the page best and that the items can fill.
    static func shape(_ items: Int, _ W: CGFloat, _ H: CGFloat) -> (rows: Int, columns: Int) {
        var out = (rows: 3, columns: 3), best = CGFloat(9)
        for r in [3, 5] {
            for c in [3, 5, 7, 9, 11] where count(r, c) <= items {
                let miss = abs(log(CGFloat(c) / (CGFloat(r) * 0.866) / (W / H))) - CGFloat(count(r, c)) / 60
                if miss < best { best = miss; out = (r, c) }
            }
        }
        return out
    }

    /// The middles of the circles, `p` apart; every second row has one more.
    private static func places(_ rows: Int, _ columns: Int, _ p: CGFloat) -> [CGPoint] {
        (-(rows - 1) / 2...(rows - 1) / 2).flatMap { r in
            let n = columns + abs(r) % 2
            return (0..<n).map { CGPoint(x: (CGFloat($0) - CGFloat(n - 1) / 2) * p, y: CGFloat(r) * 0.866 * p) }
        }
    }

    /// The nearest spots are filled first; the same cover never stands next to itself.
    private var spots: [Spot] {
        let s = Self.shape(bubbles.count, W, H), p = p
        var places = Self.places(s.rows, s.columns, p)
        // With items left over and only three rows, the rest go on around them instead of being left out.
        if s.rows == 3, bubbles.count > places.count { places = Self.places(5, 11, p) }
        let near = places.enumerated().sorted { a, b in
            let x = hypot(a.element.x / W * H, a.element.y), y = hypot(b.element.x / W * H, b.element.y)
            return x == y ? a.offset < b.offset : x < y
        }.map(\.element)
        var left = bubbles, put: [Spot] = []
        for (k, q) in near.enumerated() where !left.isEmpty {
            let i = left.firstIndex { b in !put.contains { $0.bubble.item.thumbnail == b.item.thumbnail && hypot($0.x - q.x, $0.y - q.y) < p * 1.2 } } ?? 0
            put.append(Spot(id: k, x: q.x, y: q.y, bubble: left.remove(at: i)))
        }
        return put
    }

    var body: some View {
        let spots = spots, d = p * 0.95
        let moreX = max(40, (spots.map(\.x).max() ?? 0) - W * 0.26), moreY = max(40, (spots.map(\.y).max() ?? 0) - H * 0.22)
        ScrollView([.horizontal, .vertical], showsIndicators: false) {
            ZStack {
                ForEach(spots) { s in
                    circle(s, d).modifier(FishEye(x: s.x, y: s.y, W: W, H: H))
                    words(s, d).modifier(FishEye(x: s.x, y: s.y, W: W, H: H, fades: true))
                }
            }
            .frame(width: W + 2 * moreX, height: H + 2 * moreY).background(ScrollerFinder(scroller: scroller)).contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 5, coordinateSpace: .global).onChanged { scroller.drag($0.translation) }.onEnded { scroller.letGo($0) })
        }
        .defaultScrollAnchor(.center).frame(width: W, height: H).clipped()
    }

    private func circle(_ s: Spot, _ d: CGFloat) -> some View {
        ItemButton(item: s.bubble.item, list: list) { _ in
            ZStack {
                Ball(url: s.bubble.item.thumbnail.map { Thumbs.upscale($0, size: 400) }, d: d, person: s.bubble.item.kind == .artist)
                Shade(d: d)
                RoundName(text: s.bubble.item.title, size: d * 0.185, w: d * 0.84, lineHeight: 0.98, colour: t.white).offset(y: -0.1 * d)
                if s.id == 0 { Circle().strokeBorder(t.pill.color, lineWidth: 5) }
            }.frame(width: d, height: d).contentShape(Circle())
        }
    }

    private func words(_ s: Spot, _ d: CGFloat) -> some View {
        Text(s.bubble.words).letters(clamp(12, d * 0.068, 15), .semibold).foregroundStyle(t.white).lineLimit(1).frame(width: d * 0.76).padding(.top, d * 0.69)
            .frame(width: d, height: d, alignment: .top).allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Near the middle everything keeps its size. Further out it shrinks, and moves closer together by the same amount.
    private struct FishEye: ViewModifier {
        let x, y, W, H: CGFloat
        var fades = false
        nonisolated static func size(_ u: CGFloat) -> CGFloat { u < 0.4 ? 1 : max(0.35, 1.2 - 0.5 * u) }
        nonisolated static func bent(_ u: CGFloat) -> CGFloat {
            let a = abs(u), b = a < 0.4 ? a : a < 1.7 ? a - 0.25 * (a - 0.4) * (a - 0.4) : 1.2775 + 0.35 * (a - 1.7)
            return u < 0 ? -b : b
        }
        func body(content: Content) -> some View {
            content.visualEffect { [x, y, W, H, fades] v, place in
                // Every circle lies in the middle of the area; how far that is from the middle of the view is how far it was moved.
                let f = place.frame(in: .scrollView), dx = f.midX - W / 2, dy = f.midY - H / 2
                let u = (x + dx) / (W / 2), v2 = (y + dy) / (H / 2), s = min(Self.size(abs(u)), Self.size(abs(v2)))
                return v.scaleEffect(s).offset(x: Self.bent(u) * W / 2 - dx, y: Self.bent(v2) * H / 2 - dy).opacity(fades && s <= 0.84 ? 0 : 1)
            }
        }
    }

    /// Moves the scroll view while you drag with the mouse, and lets it glide on for a moment.
    @MainActor final class Scroller {
        weak var view: NSScrollView?
        private var start: CGPoint?
        private func place(_ t: CGSize) -> CGPoint? {
            guard let clip = view?.contentView else { return nil }
            let from = start ?? clip.bounds.origin
            start = from
            return clip.constrainBoundsRect(CGRect(origin: CGPoint(x: from.x - t.width, y: from.y - t.height), size: clip.bounds.size)).origin
        }
        func drag(_ t: CGSize) { if let to = place(t), let view { view.contentView.scroll(to: to); view.reflectScrolledClipView(view.contentView) } }
        func letGo(_ g: DragGesture.Value) {
            if let to = place(g.predictedEndTranslation), let view {
                NSAnimationContext.runAnimationGroup { c in
                    c.duration = 0.5; c.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    view.contentView.animator().setBoundsOrigin(to)
                }
            }
            start = nil
        }
    }

    /// Tells `Scroller` which scroll view it moves.
    private struct ScrollerFinder: NSViewRepresentable {
        let scroller: Scroller
        final class Finder: NSView {
            var scroller: Scroller?
            override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); scroller?.view = enclosingScrollView }
        }
        func makeNSView(context: Context) -> Finder { let v = Finder(); v.scroller = scroller; return v }
        func updateNSView(_ v: Finder, context: Context) { scroller.view = v.enclosingScrollView }
    }
}

// MARK: - The time around a cover

/// A round cover with the time running around it. `r` is the radius of the line. The view is as wide as the line's circle.
private struct CoverRing: View {
    let url: URL?
    let r: CGFloat, line: CGFloat
    var knob: CGFloat? = nil
    var cover: CGFloat? = nil
    let t: Tones
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var clock: PlaybackClock
    @Environment(\.self) private var environment
    @State private var dragged: Double?

    var body: some View {
        let length = clock.duration, moves = player.isPlaying && length > 0 && dragged == nil
        ZStack {
            Ball(url: url, d: cover ?? 2 * r - 3 * line)
            Circle().stroke(t.line, lineWidth: line)
            GlidingKnob(fraction: length > 0 ? clamp(0, (dragged ?? clock.now()) / length, 1) : 0, perSecond: moves ? clock.rate / length : 0,
                        syncTick: Int(clock.time) &+ clock.epoch, size: 2 * (knob ?? line * 1.05), colour: paint(t.ink), ring: (r, line, paint(t.pill.color)))
            Color.clear.contentShape(Band(width: line + 14)).gesture(DragGesture(minimumDistance: 0).onChanged { dragged = time(at: $0.location) }
                .onEnded { _ in if let dragged { player.seek(to: dragged) }; dragged = nil })
        }
        .frame(width: 2 * r, height: 2 * r).background(KeepsPress())
        .accessibilityElement().accessibilityLabel("Position in song").accessibilityValue("\(formatTime(clock.time)) of \(formatTime(length))")
        .accessibilityAdjustableAction { player.skip(by: $0 == .increment ? 10 : -10) }
    }

    private func paint(_ c: Color) -> NSColor { NSColor(cgColor: c.resolve(in: environment).cgColor) ?? .white }

    /// The time that belongs to a point on the ring; the top is the start.
    private func time(at p: CGPoint) -> Double {
        let turn = (atan2(p.y - r, p.x - r) + .pi / 2) / (2 * .pi)
        return (turn < 0 ? turn + 1 : turn) * clock.duration
    }

    /// Only the ring takes the pointer, a little wider than it looks.
    private struct Band: Shape {
        let width: CGFloat
        func path(in rect: CGRect) -> Path { Circle().path(in: rect).strokedPath(StrokeStyle(lineWidth: width)) }
    }
}

/// " of 3:58", after the time.
private struct SongLength: View {
    @EnvironmentObject private var clock: PlaybackClock
    var body: some View { Text(" of " + formatTime(clock.duration)).monospacedDigit().lineLimit(1).fixedSize() }
}

/// A line of the lyrics in a pill of its own, further in the further away it is.
private struct LyricBubble: View {
    let d: Int
    let s: CGFloat, W: CGFloat
    let t: Tones
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        let far = CGFloat(abs(d)), size = s * (1.12 - 0.12 * far)
        if feed.line(d) != nil {
            LyricText(d: d, size: size, lines: 1, letters: .plain(.bold), lineHeight: 1.2)
                .padding(.horizontal, size * 0.95).padding(.vertical, size * 0.42)
                .background(t.soft, in: RoundedRectangle(cornerRadius: size * 1.1, style: .circular))
                .opacity(max(0.62, 1 - 0.13 * far)).padding(.leading, far * W * 0.035)
        }
    }
}
