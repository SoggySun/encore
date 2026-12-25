// Headliner: one album gets the whole top of the page, in huge poster letters.
// The mock-up it follows is branding/themes/Headliner/theme.js.

import SwiftUI

final class HeadlinerDesign: ThemeDesign {
    override var round: CGFloat { 18 }

    // MARK: Pieces

    private let left = UnevenRoundedRectangle(topLeadingRadius: 30, bottomLeadingRadius: 30, style: .continuous)
    private func dark(on c: NSColor) -> Bool { !t.carriesWhite(c) }
    /// The plain copy behind a leaning cover on a block of colour `c`.
    private func back(on c: NSColor) -> Color { dark(on: c) ? .ink : t.pageLow.color }
    private func heading(_ s: String, _ z: CGFloat = 52) -> some View { Poster(s, z).foregroundStyle(t.ink).padding(.leading, -2) }

    /// The buttons on a block of colour `c`.
    private func buttons(_ top: TopContent, on c: NSColor) -> ActionRow {
        dark(on: c) && !t.dark ? ActionRow(c: top, fill: .ink, text: .white, fill2: .white, text2: .ink) : ActionRow(c: top, fill: t.whiteFill, text: .ink, fill2: t.veil, text2: t.white)
    }

    private func words(_ c: TopContent, big: CGFloat, lines: Int = 1, on back: NSColor) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(c.small).letters(15, .semibold).lineLimit(1)
            FitText(text: c.title, size: big, lines: lines, colour: t.on(back)).padding(.top, 8).padding(.bottom, 2).padding(.leading, -3)
            if !c.sub.isEmpty { Text(c.sub).letters(17, .semibold).lineLimit(1).padding(.bottom, 16) }
            buttons(c, on: back)
        }
        .paint(t.on(back))
    }

    /// A wide colour block with a doubled cover. `flip` puts the cover on the left.
    private func band(_ c: TopContent, _ w: CGFloat, _ hh: CGFloat, _ colour: NSColor, flip: Bool = false) -> some View {
        let s = min(hh - 120, w * 0.27)
        return Board(w: w, h: hh) {
            self.left.fill(colour.color)
            DoubledCover(url: c.url, side: s, back: self.back(on: colour), shift: s * 0.1, radius: c.round ? s / 2 : nil).at(flip ? 54 : w - s - 70, (hh - s) / 2 + 8)
            self.words(c, big: min(150, hh * 0.29), on: colour).at(flip ? s + 110 : 28, hh < 360 ? 44 : 20, w: w - s - 150, h: hh < 360 ? hh - 52 : hh - 40, .leading)
        }
        .clipShape(left)
    }

    /// A tall card: the cover on top, running out into its own colour.
    private func card(_ c: MediaItem, _ w: CGFloat, _ H: CGFloat, picture: CGFloat? = nil, title: CGFloat = 20) -> some View {
        ItemButton(item: c) { _ in
            WithCover(c.thumbnail) { colour in
                Board(w: w, h: H) {
                    self.t.calm(colour, 0.05).color
                    Cover(c.thumbnail, w, picture ?? H - 74).mask(LinearGradient(stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(c.kindName).letters(13, .semibold)
                        FitText(text: c.title, size: title, letters: .plain(.heavy), colour: .white, tracking: -0.02).padding(.vertical, 2)
                        Text(c.maker).letters(13).lineLimit(1)
                    }
                    .at(16, 0, w: w - 32, h: H - 14, .bottomLeading)
                }
                .paint(.white).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
    }

    /// A low card: the cover at the left, the words beside it.
    private func strip(_ c: MediaItem, _ w: CGFloat, sub: String? = nil, list: [MediaItem] = []) -> some View {
        ItemButton(item: c, list: list) { _ in
            WithCover(c.thumbnail) { colour in
                HStack(spacing: 0) {
                    Cover(c.thumbnail, 92, symbol: c.kind == .artist ? "person.fill" : "music.note")
                    VStack(alignment: .leading, spacing: 2) {
                        FitText(text: c.title, size: 16, letters: .plain(.bold), colour: .white)
                        Text(sub ?? [c.kindName, c.maker].filter { !$0.isEmpty }.joined(separator: ", ")).letters(13).lineLimit(1)
                    }
                    .padding(.horizontal, 16).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: w, height: 92).background(self.t.calm(colour, 0.05).color).paint(.white).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    /// A wide card for a low window: a square cover at the left, the words beside it.
    private func low(_ c: MediaItem, _ H: CGFloat) -> some View {
        ItemButton(item: c) { _ in
            WithCover(c.thumbnail) { colour in
                HStack(spacing: 0) {
                    Cover(c.thumbnail, H)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(c.kindName).letters(12.5, .semibold)
                        FitText(text: c.title, size: 18, letters: .plain(.heavy), colour: self.t.white).padding(.vertical, 1)
                        Text(c.maker).letters(13).lineLimit(1)
                    }
                    .padding(.horizontal, 14).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: 300, height: H).background(self.t.calm(colour, 0.05).color).paint(self.t.white).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func strips(_ s: PageSection, _ W: CGFloat, _ n: Int) -> AnyView { Columns(items: whole(s, n), n: n, W: W) { c, _, w in self.strip(c, w) }.any() }

    /// A section with a heading of its own and content of its own.
    private func part(_ s: PageSection?, _ w: CGFloat, gap: CGFloat = 42, _ body: @escaping (PageSection, CGFloat) -> AnyView) -> [PageRow] {
        guard let s, !s.items.isEmpty else { return [] }
        return [PageRow(s.id + ".title", 60, gap: 18) { SectionHead(section: s, t: self.t) { self.heading(s.title) }.frame(width: w - 56).padding(.horizontal, 28) },
                PageRow(s.id, 300, gap: gap) { body(s, w - 56).padding(.horizontal, 28) }]
    }
    private func moods(_ h: CGFloat, _ low: CGFloat, _ min: Int, _ max: Int) -> (PageSection, CGFloat) -> AnyView {
        { s, W in let n = columns(W, low, min, max); return Columns(items: self.whole(s, n), n: n, W: W) { m, _, _ in MoodCard(item: m, h: h, t: self.t) }.any() }
    }
    private func rest(_ list: [PageSection], _ w: CGFloat) -> [PageRow] {
        list.flatMap { s in s.kind == .moods ? part(s, w, moods(120, 200, 3, 6)) : part(s, w) { self.body($0, $1) } }
    }

    // MARK: The kit

    override func title(_ text: String) -> AnyView { heading(text, 44).any() }

    override func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = songColumns(s, W, 400), one = s.ranked && s.start == 0 ? s.items.first : nil
        let songs = one == nil ? s.items : Array(s.items.dropFirst()), first = s.start + (one == nil ? 1 : 2)
        return VStack(spacing: 14) {
            if let one {
                self.band(TopContent(small: "Number one", title: one.title, sub: one.artistLine, url: one.thumbnail.map { Thumbs.upscale($0, size: 700) },
                                     actions: PageActions(play: { PlayerController.shared.play(tracks: s.items.compactMap(\.track)) }, shuffle: { PlayerController.shared.play(tracks: s.items.compactMap(\.track), shuffle: true) })),
                          W + 56, clamp(230, W * 0.24, 320), self.t.bright).padding(.horizontal, -28)
            }
            Columns(items: songs, n: n, gap: 12, W: W) { g, k, _ in
                SongCard(item: g, k: k % 4, n: 4, list: s.all ?? s.items, playlist: s.playlist, h: 68, radius: 18, gap: 14, pad: 9, playing: self.t.pill, big: 27, sub: g.artistLine, t: self.t) { _, _ in
                    HStack(spacing: 14) {
                        if s.ranked { Text("\(first + k)").font(self.look.theme.poster(34)).fixedSize().frame(width: 40) }
                        Cover(g.thumbnail, 50, radius: 12)
                    }
                }
            }
        }.any()
    }

    override func cards(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 232, 3, 6)
        return Columns(items: whole(s, n), n: n, W: W) { c, _, w in self.card(c, w, 290) }.any()
    }

    override var topFillsCorner: Bool { true }
    override func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView { band(c, w, clamp(280, h * 0.44, 420), t.bright).any() }
    override func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView { card(item, s * 1.1, s * 1.32).any() }

    override func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        return inner.frame(width: W).background(t.panel(cover).color).clipShape(shape).shadow(color: .black.opacity(0.5), radius: 40, y: 30)
            .background { shape.fill(t.bright.color).offset(x: 12, y: -10) }.paint(t.ink).any()
    }

    override func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return inner.frame(width: W, height: H).clipShape(shape).shadow(color: .black.opacity(0.36), radius: 30, y: 24).background { shape.fill(t.bright.color).offset(x: 14, y: -12) }.any()
    }

    override func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        ZStack {
            t.bright.color
            VStack(spacing: h * 0.03) { AppMark(size: clamp(110, h * 0.2, 190)); Poster("Encore", w * 0.29).foregroundStyle(t.on(t.bright)).frame(height: w * 0.232) }
        }.frame(width: w, height: h).any()
    }

    // MARK: Pages

    override func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        var rows: [PageRow] = []
        let hh = clamp(290, h * 0.52, 500), s = min(hh - 140, w * 0.27), y = hh + 20, low = h - y - 146
        if let lead = c.lead {
            rows.append(PageRow("lead", hh, gap: 20) {
                Board(w: w, h: hh) {
                    self.left.fill(self.t.bright.color)
                    DoubledCover(url: lead.url, side: s, back: self.back(on: self.t.bright), shift: s * 0.1).at(w - s - 70, s * 0.17 + 14)
                    self.words(lead, big: min(150, hh * 0.29), on: self.t.bright).at(28, 70, w: w - s - 130, h: hh - 90, .leading)
                }
            })
        }
        if let first = c.first, !first.items.isEmpty {
            rows.append(PageRow("first.title", 40, gap: 0) { SectionHead(section: first, t: self.t) { self.heading(first.title, 36).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 } }.frame(width: w - 56, height: 40, alignment: .top).padding(.horizontal, 28) })
            let H = max(low > 204 ? 0 : 88, low)
            rows.append(PageRow("first", H, gap: max(42, h - 76 - (y + 40 + H) + 42)) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) { ForEach(first.items) { i in if low > 204 { self.card(i, 232, H, picture: H - 70, title: 21) } else { self.low(i, H) } } }.padding(.horizontal, 28)
                }.frame(width: w)
            })
        }
        rows += part(c.again, w, gap: 46) { s, W in self.strips(s, W, columns(W, 330, 2, 4)) }
        if let f = c.feature { rows.append(PageRow("feature", 390) { self.band(f, w, clamp(280, h * 0.42, 400), self.t.deep, flip: true) }) }
        rows += part(c.quick, w) { s, W in self.plainSongs(s, W) }
        rows += part(c.moods, w, moods(120, 200, 3, 6))
        return rows + rest(c.sections, w)
    }

    override func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        (c.lead.map { l in [PageRow("lead", 430) { self.band(l, w, clamp(290, h * 0.46, 440), self.t.deep) }] } ?? []) + rest([rest(of: c.new, without: c.lead)].compactMap { $0 }, w)
            + part(c.charts, w) { s, W in
                let side = min(260, W / 3 * (W > 820 ? 0.5 : 0.44))
                return VStack(spacing: 20) {
                    Columns(items: Array(s.items.prefix(3)), n: 3, gap: 20, W: W) { g, i, cw in
                        ItemButton(item: g, list: s.items) { _ in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .bottom, spacing: -side * 0.09) {
                                    Text("\(i + 1)").font(self.look.theme.poster(side * 1.35)).tracking(-0.06 * side).foregroundStyle(self.t.word(i)).fixedSize().frame(height: side * 0.97, alignment: .center)
                                    Cover(g.thumbnail.map { Thumbs.upscale($0, size: 600) }, side, radius: 18)
                                }
                                FitText(text: g.title, size: 17, letters: .plain(.bold), colour: self.t.ink).padding(.top, 14)
                                Text(g.artistLine).letters(14).opacity(0.8).lineLimit(1)
                            }.frame(width: cw, alignment: .leading)
                        }
                    }
                    Columns(items: Array(s.items.dropFirst(3).prefix(6)), n: W > 1050 ? 2 : 1, gap: 34, rowGap: 0, W: W) { g, i, _ in SongLine(item: g, list: s.items, rank: (i + 4, self.t.accent)) }
                }.any()
            }
            + part(c.moods, w, moods(120, 200, 3, 6)) + rest(c.sections, w)
    }

    override func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let hh = clamp(280, h * 0.4, 400), s = hh * 0.5, H = t.bright, covers = Array(c.covers.prefix(4))
        return [PageRow("liked", hh, gap: 22) {
            Board(w: w, h: hh) {
                self.left.fill(H.color)
                ForEach(covers.indices, id: \.self) { k in
                    Cover(covers[k], s, radius: s * 0.1).shadow(color: .black.opacity(0.3), radius: 13, y: 10).rotationEffect(.degrees([-9, 5, -4, 7][k]))
                        .at(w - 40 - CGFloat(3 - k) * s * 0.42 - s, (hh - s) / 2 + [14, -10, 8, -4][k])
                }
                self.words(c.liked, big: min(140, hh * 0.32), on: H).at(28, hh < 360 ? 48 : 20, w: w - s * 2.3 - 90, h: hh < 360 ? hh - 56 : hh - 40, .leading)
            }.clipShape(self.left)
        }, PageRow("tabs", 40, gap: 20) { self.libraryTabs(c, w) }]
            + (c.playlists.map { p in [PageRow("playlists", 600) { self.cards(p, w - 56).padding(.horizontal, 28) }] } ?? []) + rest([c.artists].compactMap { $0 }, w)
            + part(c.uploads, w) { s, W in
                let n = columns(W, 400, 2, 3)
                return Columns(items: Array(s.items.prefix(n == 2 ? 4 : 6)), n: n, W: W) { u, _, cw in self.strip(u, cw, sub: "You" + (u.duration.map { ", " + formatTime($0) } ?? ""), list: s.all ?? s.items) }.any()
            }
    }

    override func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let n = w - 56 > 640 ? 2 : 1, half = Int(ceil(Double(c.tracks.count) / Double(n)))
        return [PageRow("top", 470, gap: 28) { self.band(c.top, w, clamp(300, h * 0.5, 470), self.t.deep) }]
            + [PageRow("tracks", CGFloat(half) * 72) {
                Columns(items: c.tracks, n: n, gap: 10, down: true, W: w - 56) { g, k, _ in
                    SongCard(item: g, k: k, n: c.tracks.count, list: c.tracks, h: 62, radius: 20, gap: 16, pad: 0, playing: self.t.bright, titleSize: 16.5, t: self.t) { on, _ in
                        Text("\(k + 1)").font(self.look.theme.poster(34)).foregroundStyle(.white).frame(width: 66, height: 62).background(on ? Color.ink : .black.opacity(0.24))
                    }
                }.padding(.horizontal, 28)
            }] + rest(Array(c.sections.prefix(1)), w)
            + c.sections.dropFirst().flatMap { s in s.kind == .cards ? part(s, w) { self.strips($0, $1, columns($1, 330, 2, 3)) } : rest([s], w) }
    }

    override func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let hh = clamp(320, h * 0.6, 580), iw = min(hh * 1.2, w * 0.62), H = t.bright
        return [PageRow("top", hh) {
            Board(w: w, h: hh) {
                self.left.fill(H.color)
                Cover(c.top.url, iw, hh, focus: 0.2, symbol: "person.fill").mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.42)], startPoint: .leading, endPoint: .trailing)).at(w - iw, 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(c.top.small).letters(15, .semibold)
                    FitText(text: c.top.title, size: min(210, (hh - 48) * 0.36), lines: 2, colour: self.t.on(H)).padding(.top, 8).padding(.bottom, 12).padding(.leading, -3)
                    self.buttons(c.top, on: H)
                }.paint(self.t.on(H)).at(28, 60, w: w - iw * 0.78 - 28, h: hh - 80, .leading)
            }.clipShape(self.left)
        }] + part(c.songs, w) { s, W in self.plainSongs(s, W) } + rest([c.albums].compactMap { $0 } + c.sections, w)
    }

    override func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let hh = clamp(300, h * 0.52, 500), iw = min(w * 0.6, (hh + 78) * 1.35), tw = max(300, w - iw * 0.8 - 28), H = t.bright
        let head: PageRow
        if let top = c.top {
            head = PageRow("top", hh + 78, gap: 34) {
                Board(w: w, h: hh + 78) {
                    self.left.fill(H.color)
                    Cover(top.url, iw, hh + 78, focus: 0.4)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.46)], startPoint: .leading, endPoint: .trailing))
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 40 / (hh + 78)), .init(color: .black, location: 150 / (hh + 78))], startPoint: .top, endPoint: .bottom)).at(w - iw, 0)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(top.small).letters(15, .semibold)
                        FitText(text: top.title, size: min(170, hh * 0.36), lines: hh > 380 ? 2 : 1, colour: self.t.on(H)).padding(.vertical, 8).padding(.leading, -3)
                        Text(top.sub).letters(16, .semibold).lineLimit(1).padding(.bottom, 18)
                        self.buttons(top, on: H)
                    }.paint(self.t.on(H)).at(28, 78, w: tw - 28, h: hh - 26, .leading)
                    c.field
                }.clipShape(self.left)
            }
        } else { head = PageRow("field", 78, gap: 20) { c.field } }
        return [head] + part(c.songs, w) { s, W in self.plainSongs(s, W, line: true) }
            + c.sections.flatMap { s in s.items.allSatisfy { $0.kind == .playlist } ? part(s, w) { self.strips($0, $1, columns($1, 330, 2, 3)) } : rest([s], w) }
    }

    override func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 56, wide = w > 900, nw: CGFloat = wide ? 246 : 186
        return VStack(alignment: .leading, spacing: 0) {
            FitText(text: c.chosen.rawValue, size: 110, colour: t.on(t.bright)).padding(.horizontal, 28).padding(.top, 62).padding(.bottom, 26).frame(width: w, alignment: .leading).background(left.fill(t.bright.color))
            HStack(alignment: .top, spacing: 36) {
                VStack(spacing: 0) {
                    ForEach(c.parts) { p in
                        Button { c.choose(p) } label: {
                            HStack(spacing: 13) { Icon(p.rawValue, 23); Text(wide ? p.rawValue : p.short).font(self.look.theme.poster(25)).tracking(-0.5).lineLimit(1).fixedSize(); Spacer(minLength: 0) }
                                .frame(height: 54).foregroundStyle(p == c.chosen ? self.t.accent : self.t.ink).contentShape(Rectangle())
                                .overlay(alignment: .top) { if p != c.parts.first { Rectangle().fill(self.t.line).frame(height: 1) } }
                        }.buttonStyle(Lively()).accessibilityAddTraits(p == c.chosen ? .isSelected : [])
                    }
                }.frame(width: nw)
                c.controls.frame(width: max(200, W - nw - 36), alignment: .leading)
            }.padding(28)
        }.any()
    }

    // MARK: The full-screen player

    private func glow(_ c: NowContent, _ w: CGFloat, _ h: CGFloat, _ part: Double) -> some View {
        Glow(url: c.url).overlay(Color.black.opacity(t.dark ? 0.28 : 0)).frame(width: w * 0.62, height: h).opacity(part)
            .mask(LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing))
            .mask(Rectangle().padding(.leading, -200).blur(radius: 60)).at(w * 0.38, 0)
    }

    /// The title fills the room, the cover leans in from the right, and the next songs wait in a row under the title.
    override func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = t.bright, W = w - 80, bh = BigBoard.height(W), y = h - bh - 30, s = min(y - 128, w * 0.42), tw = w - s * 1.2 - 110, more = h > 780 && tw > 560
        return Board(w: w, h: h) {
            H.color
            self.glow(c, w, h, 0.55)
            PlayerTop(w: w)
            DoubledCover(url: c.url, side: s, back: self.back(on: H), shift: s * 0.07).at(w - s * 1.14 - 34, 68 + (y - 68 - s) / 2)
            VStack(alignment: .leading, spacing: 0) {
                Text(c.item.album.map { "From " + $0.name } ?? "Now playing").letters(16, .semibold).lineLimit(1)
                FitText(text: c.item.title, size: min(330, (y - (more ? 250 : 170)) * 0.46), lines: 2, colour: self.t.on(H)).padding(.top, 6).padding(.bottom, 4).padding(.leading, -5).padding(.trailing, tw * 0.01)
                Text(c.item.artistLine).letters(23, .bold).lineLimit(1)
                if more, !c.next.isEmpty {
                    HStack(spacing: 12) {
                        ForEach(Array(c.next.prefix(2).enumerated()), id: \.element.id) { j, n in
                            QueueButton(item: n) {
                                WithCover(n.thumbnail) { colour in
                                    HStack(spacing: 0) {
                                        Cover(n.thumbnail, 72)
                                        VStack(alignment: .leading, spacing: 0) { Text(j == 0 ? "Up next" : "Then").letters(13); FitText(text: n.title, size: 16, letters: .plain(.bold), colour: .white) }.padding(.horizontal, 14).frame(maxWidth: .infinity, alignment: .leading)
                                    }.frame(height: 72).background(self.t.calm(colour, 0.05).color).paint(.white).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                            }
                        }
                    }.padding(.top, 30)
                }
            }.at(40, 68, w: tw, h: y - 80, .leading)
            BigBoard(W: W, fill: self.dark(on: H) ? .ink : self.t.whiteFill, sign: self.dark(on: H) ? .white : .ink, t: self.t).at(40, y)
        }.paint(t.on(H)).any()
    }

    /// The line being sung is the headline. The next two wait below it. The cover has the right side to itself.
    override func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let B = t.bright, H = h - 168, s = clamp(96, min(H * 0.42, w * 0.2), 290), W = w - 80 - s * 1.34, z = min(230, H * 0.29, W * 0.172)
        return Board(w: w, h: h) {
            B.color
            self.glow(c, w, h, 0.5)
            PlayerTop(w: w)
            DoubledCover(url: c.url, side: s, back: self.back(on: B), shift: s * 0.07).at(w - s * 1.12 - 40, 64 + (H - s) / 2)
            LyricsOr {
                VStack(alignment: .leading, spacing: 0) {
                    LyricText(d: -1, size: clamp(17, h * 0.03, 28), letters: .plain(.bold)).opacity(0.72).padding(.bottom, 8)
                    LyricText(d: 0, size: z).padding(.bottom, 14).padding(.leading, -4)
                    LyricText(d: 1, size: clamp(20, h * 0.046, 44)).opacity(0.78).padding(.top, 4)
                    LyricText(d: 2, size: clamp(20, h * 0.046, 44)).opacity(0.78).padding(.top, 4)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }.at(40, 64, w: W, h: H, .leading)
        }.paint(t.on(B)).any()
    }

    /// The next song gets the headline, everything after it a strip.
    override func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let H = t.bright, W = w - 56, hh = clamp(216, h * 0.35, 340), s = min(hh - 46, w * 0.27), n = W > 1000 ? 3 : W > 560 ? 2 : 1
        return Board(w: w, h: h) {
            PlayerTop(w: w)
            QueueScroll(x: 28, y: 64, W: W, h: h) {
                VStack(spacing: 14) {
                    if let q = c.next.first {
                        Board(w: W, h: hh) {
                            H.color
                            DoubledCover(url: q.thumbnail.map { Thumbs.upscale($0, size: 700) }, side: s, back: self.back(on: H), shift: s * 0.07).at(W - s - 50, (hh - s) / 2 + s * 0.04)
                            VStack(alignment: .leading, spacing: 0) {
                                NextIn().letters(15, .bold)
                                FitText(text: q.title, size: min(170, hh * 0.4), lines: hh > 280 ? 2 : 1, colour: self.t.on(H)).padding(.top, 6).padding(.bottom, 2).padding(.leading, -3)
                                Text(q.artistLine).letters(18, .semibold).lineLimit(1).padding(.bottom, 16)
                                NextButtons(item: q, fill: self.dark(on: H) ? .ink : self.t.whiteFill, text: self.dark(on: H) ? .white : .ink, fill2: self.dark(on: H) ? .ink.opacity(0.14) : self.t.veil, text2: self.t.on(H))
                            }.paint(self.t.on(H)).at(32, 0, w: W - s - 120, h: hh, .leading)
                        }.clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous)).padding(.bottom, 2)
                    }
                    QueueHead(W: W, t: self.t)
                    Columns(items: Array(c.next.dropFirst()), n: n, gap: 12, lazy: true, W: W) { g, k, _ in
                        QueueButton(item: g) {
                            WithCover(g.thumbnail) { colour in
                                HStack(spacing: 0) {
                                    Cover(g.thumbnail, 64)
                                    Text("\(k + 2)").font(self.look.theme.poster(28)).frame(width: 46)
                                    VStack(alignment: .leading, spacing: 0) { FitText(text: g.title, size: 15, letters: .plain(.bold), colour: .white); Text(g.artistLine).letters(13).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
                                    Length(item: g).padding(.leading, 10).padding(.trailing, 16)
                                }.frame(height: 64).background(self.t.calm(colour, 0.05).color).paint(.white).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                    }
                }
            }
        }.paint(t.ink).any()
    }

    // MARK: The small players

    /// The buttons lie on the card's own colour, so the round one is black or white there: pink on pink wouldn't show.
    private func keys(_ s: CGFloat, on H: NSColor, gap: CGFloat? = nil, more: Bool = false) -> some View {
        Trio(s: s, fill: dark(on: H) ? .ink : t.whiteFill, sign: dark(on: H) ? .white : .ink, gap: gap, more: more)
    }

    override func tall(_ c: NowContent) -> AnyView {
        let H = t.bright
        return Board(w: 300, h: 484) {
            H.color
            VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 72, colour: self.t.on(H)).padding(.leading, -3); Text(c.item.artistLine).letters(16, .bold).lineLimit(1) }.at(22, 44, w: 262)
            DoubledCover(url: c.url, side: 218, back: self.back(on: H), shift: 14).at(36, 162)
            VStack(spacing: 13) { TimeLine(h: 6, faint: 0.24); self.keys(50, on: H, more: true) }.at(22, 402, w: 256, h: 82, .top)
        }.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.on(H)).any()
    }

    override func strip(_ c: NowContent) -> AnyView {
        let H = t.bright
        return Board(w: 384, h: 96) {
            H.color
            VStack(alignment: .leading, spacing: 1) { FitText(text: c.item.title, size: 40, colour: self.t.on(H)); Text(c.item.artistLine).letters(13, .semibold).lineLimit(1) }.at(20, 14, w: 118)
            DoubledCover(url: c.url, side: 108, back: .ink, shift: 0).at(150, -9)
            self.keys(42, on: H, gap: 1).at(272, 22)
            TimeLine(h: 6, faint: 0.24, square: true).at(0, 90, w: 384, h: 6)
        }.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.on(H)).any()
    }

    override func menu(_ c: NowContent) -> AnyView {
        let H = t.bright
        return Board(w: 340, h: 138) {
            H.color
            DoubledCover(url: c.url, side: 124, back: self.back(on: H), shift: 9).at(212, 14)
            VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 48, lines: 2, colour: self.t.on(H)).padding(.leading, -2); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1) }.at(18, 0, w: 176, h: 138, .leading)
        }.clipped().paint(t.on(H)).any()
    }

    override func land(_ c: NowContent) -> AnyView {
        let H = t.bright
        return Board(w: 640, h: 324) {
            H.color
            DoubledCover(url: c.url, side: 246, back: self.back(on: H), shift: 18).at(362, 34)
            VStack(alignment: .leading, spacing: 0) {
                FitText(text: c.item.title, size: 92, lines: 2, colour: self.t.on(H)).padding(.leading, -4)
                Text(c.item.artistLine).letters(17, .semibold).lineLimit(1).padding(.top, 2).padding(.bottom, 14)
                HStack(spacing: 13) { SongTime(); TimeLine(h: 7); SongTime(left: true) }.font(.system(size: 13, weight: .semibold))
                Trio(s: 54, fill: self.dark(on: H) ? .ink : self.t.whiteFill, sign: self.dark(on: H) ? .white : .ink, gap: 12).padding(.top, 14)
            }.at(34, 0, w: 300, h: 324, .leading)
        }.clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous)).paint(t.on(H)).any()
    }
}
