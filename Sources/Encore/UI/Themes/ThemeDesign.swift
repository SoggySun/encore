// What a theme can draw. Each theme is one file in Designs/, a class that replaces the parts it does its own way.
// Whatever a theme leaves out is drawn as written here.

import SwiftUI

// MARK: - What is on the pages (filled from YouTube Music, the same for every theme)

/// A part of a page: a heading with covers, songs, people or moods under it.
struct PageSection: Identifiable {
    enum Kind { case cards, songs, people, moods }
    let id: String
    var title: String
    var kind: Kind
    var items: [MediaItem]
    /// Opens the whole list ("See all").
    var more: (() -> Void)? = nil
    /// Takes the section off Home.
    var hide: (() -> Void)? = nil
    /// Songs in the order of a chart get their number.
    var ranked = false
    /// The playlist these songs belong to, and whether you can change it.
    var playlist: PlaylistContext? = nil
    /// A few words beside the title.
    var note: String? = nil
    /// At most this many rows of covers, and only whole rows. Nil shows everything.
    var rows: Int? = nil
    /// Songs with long titles (podcast episodes) get wider columns.
    var wide = false
    /// The number of the first song, when a long list comes in parts.
    var start = 0
    /// All the songs, when this is only a part: they play on after the last one shown.
    var all: [MediaItem]? = nil

    /// Covers, songs, people or moods, worked out from what the items are.
    static func kind(of items: [MediaItem], style: ShelfStyle) -> Kind {
        if style == .moods || items.allSatisfy({ $0.kind == .mood }) { return .moods }
        if items.allSatisfy({ $0.kind == .artist }) { return .people }
        if style == .quickPicks || style == .list { return items.allSatisfy { $0.videoId != nil } ? .songs : .cards }
        return .cards
    }
}

/// The playlist a song is in, so that its menu can take it out.
struct PlaylistContext {
    var id: String
    var editable: Bool
    var removed: (MediaItem) -> Void = { _ in }
}

/// The big buttons of an album, a playlist or an artist.
struct PageActions {
    var play: () -> Void
    var shuffle: (() -> Void)? = nil
    /// One more with words, such as Subscribe.
    var named: (title: String, action: () -> Void)? = nil
    var like: (on: Bool, action: () -> Void)? = nil
    /// The rest, in the ⋯ menu.
    var more: AnyView? = nil
}

/// What fills the top of a page.
struct TopContent {
    var small: String
    var title: String
    var sub: String
    var url: URL?
    var round = false
    var actions: PageActions
    var playLabel = "Play"
    var playIcon = "play"
    var shuffleLabel = "Shuffle"
    /// The album, playlist or song it shows.
    var item: MediaItem? = nil
}

struct HomeContent {
    /// The opening: what you played last, or the first album of the page.
    var lead: TopContent?
    /// The covers right under it.
    var first: PageSection?
    /// What you come back to: your Speed Dial, or what you played lately.
    var again: PageSection?
    /// One new album, shown large halfway down.
    var feature: TopContent?
    /// Songs picked for you.
    var quick: PageSection?
    var moods: PageSection?
    /// Everything else YouTube puts on your Home. More follows as you scroll.
    var sections: [PageSection]
}

struct ExploreContent {
    var lead: TopContent?
    var new: PageSection?
    var charts: PageSection?
    var moods: PageSection?
    var sections: [PageSection]
}

struct LibraryContent {
    var liked: TopContent
    /// Covers to lay out beside the title.
    var covers: [URL?]
    var playlists: PageSection?
    var artists: PageSection?
    var uploads: PageSection?
    /// Playlists, Songs, Albums … as buttons, and New playlist.
    var tabs: AnyView
    var newPlaylist: () -> Void
}

struct AlbumContent {
    var top: TopContent
    var tracks: [MediaItem]
    var sections: [PageSection]
}

struct ArtistContent {
    var top: TopContent
    var songs: PageSection?
    var albums: PageSection?
    var sections: [PageSection]
    var about: String?
}

struct SearchContent {
    /// The search field and the filters, ready to place at the top (78 high).
    var field: AnyView
    var top: TopContent?
    var topItem: MediaItem?
    var songs: PageSection?
    var sections: [PageSection]
}

struct SettingsContent {
    var parts: [SettingsView.Section]
    var chosen: SettingsView.Section
    var choose: (SettingsView.Section) -> Void
    /// The switches and sliders of the chosen part. It fills the width it gets.
    var controls: AnyView
}

/// The full-screen player and the small players.
struct NowContent {
    var item: MediaItem
    /// The cover, large.
    var url: URL?
    /// The cover's own colour.
    var cover: NSColor
    /// What comes after this song.
    var next: [MediaItem]
}

/// One row of a scrolling page. Rows far from view cost nothing.
struct PageRow: Identifiable {
    let id: String
    /// About how high it is, until it has been drawn once.
    var estimate: CGFloat
    /// Space under it.
    var gap: CGFloat = 42
    let content: AnyView
    init<V: View>(_ id: String, _ estimate: CGFloat, gap: CGFloat = 42, @ViewBuilder content: () -> V) {
        self.id = id; self.estimate = estimate; self.gap = gap; self.content = AnyView(content())
    }
}

// MARK: - A theme

/// `w` and `h` are the room a page has; `W` is what's left inside its margins of 28.
@MainActor
class ThemeDesign {
    let look: ThemeLook
    let t: Tones
    required init(look: ThemeLook, t: Tones) { self.look = look; self.t = t }

    // MARK: The kit: how this theme draws the things pages are made of

    /// How round small things are.
    var round: CGFloat { 16 }

    /// The words above a section.
    func title(_ text: String) -> AnyView { Text(text).letters(22, .bold).lineLimit(1).foregroundStyle(t.ink).any() }

    func songs(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: columns(W, 460, 1, 2), gap: 34, rowGap: 0, W: W) { g, k, _ in
            SongLine(item: g, list: s.all ?? s.items, rank: s.ranked ? (s.start + k + 1, self.t.accent) : nil).paint(self.t.ink)
        }.any()
    }

    func cards(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = columns(W, 200, 2, 7)
        return Columns(items: whole(s, n), n: n, gap: 16, W: W) { c, _, w in
            ItemButton(item: c) { _ in
                VStack(alignment: .leading, spacing: 2) {
                    Cover(c.thumbnail, w, radius: 14)
                    FitText(text: c.title, size: 14, letters: .plain(.semibold), colour: self.t.ink).padding(.top, 8)
                    Text(c.maker).letters(13).foregroundStyle(self.t.dim).lineLimit(1)
                }
            }
        }.any()
    }

    func people(_ s: PageSection, _ W: CGFloat) -> AnyView {
        let n = even(s.items.count, columns(W, 170, 4, 8))
        return Columns(items: whole(s, n), n: n, gap: 18, rowGap: 26, W: W) { a, _, w in
            ItemButton(item: a) { _ in
                VStack(spacing: 10) {
                    Cover(a.thumbnail, w, radius: w / 2, focus: 0.35, symbol: "person.fill")
                    Text(a.title).letters(14, .semibold).lineLimit(1).foregroundStyle(self.t.ink).frame(maxWidth: .infinity)
                }
            }
        }.any()
    }

    func moods(_ s: PageSection, _ W: CGFloat) -> AnyView {
        Columns(items: s.items, n: columns(W, 270, 2, 4), gap: 14, W: W) { m, _, _ in MoodCard(item: m, h: 150, t: self.t) }.any()
    }

    /// The top of an album, a playlist or New Releases. It reaches over the whole width `w`.
    func top(_ c: TopContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        HStack(alignment: .bottom, spacing: 26) {
            Cover(c.url, 240, radius: c.round ? 120 : 20)
            VStack(alignment: .leading, spacing: 8) {
                Text(c.small).letters(15, .semibold)
                FitText(text: c.title, size: 90, lines: 2, colour: self.t.ink)
                Text(c.sub).letters(16, .semibold).lineLimit(2)
                ActionRow(c: c, fill: t.ink, text: t.page.color, fill2: t.soft, text2: t.ink)
            }
        }
        .padding(28).padding(.top, 20).frame(width: w, alignment: .leading).paint(t.ink).any()
    }

    /// One cover as this theme shows it, `s` points wide. `k` is its place among others.
    func tile(_ url: URL?, _ s: CGFloat, _ k: Int = 0) -> AnyView { Cover(url, s, radius: s * 0.12).any() }

    /// One song, album or playlist with its name, as this theme shows it. For the sign-in screen.
    func piece(_ item: MediaItem, _ s: CGFloat, _ k: Int = 0) -> AnyView { tile(item.thumbnail, s, k) }

    /// A small window: menus, sheets, the search suggestions. `cover` is the colour of the cover that plays.
    func panel(_ W: CGFloat, _ cover: NSColor, _ inner: AnyView) -> AnyView {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return inner.frame(width: W).background(t.panel(cover).color).clipShape(shape).overlay(shape.strokeBorder(t.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 40, y: 30).paint(t.ink).any()
    }

    /// How wide the page is beside what stands still on it. Fields and buttons stay within that.
    func room(_ w: CGFloat, search: Bool = false) -> CGFloat { w }
    /// A row that a page adds between those of `listing`.
    func extra(_ row: PageRow, _ w: CGFloat, _ h: CGFloat) -> PageRow { row }
    /// The section without what the top of the page shows already.
    func rest(of s: PageSection?, without lead: TopContent?) -> PageSection? {
        guard var s, let id = lead?.item?.id else { return s }
        s.items.removeAll { $0.id == id }
        return s
    }

    /// The time line of the menu bar player, W wide.
    func menuTime(_ W: CGFloat) -> AnyView { TimeLine(h: 7, faint: 0.22).any() }

    /// The play buttons of the menu bar player, when they aren't the round ones.
    var menuKeys: AnyView? { nil }
    /// Where the window buttons of the tall mini player are.
    var miniLights: CGPoint { CGPoint(x: 14, y: 14) }
    /// The cover beside the form for a new playlist.
    func sleeve(_ url: URL?, _ s: CGFloat) -> AnyView { tile(url, s, 1) }

    /// How round the corners of the video are. The same as in `frame`.
    var videoRadius: CGFloat {
        switch look.theme {
        case .flyer: 0
        case .vinyl: 12
        case .mixtape: 18
        case .headliner, .backstage: 24
        case .accordion: 26
        case .sampler: 28
        case .sticker: 30
        case .bubble: 54
        default: 22
        }
    }

    /// What stands around the video.
    func frame(_ W: CGFloat, _ H: CGFloat, _ inner: AnyView) -> AnyView {
        inner.frame(width: W, height: H).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.36), radius: 30, y: 24).any()
    }

    /// The screen while Encore starts.
    func launch(_ w: CGFloat, _ h: CGFloat) -> AnyView {
        VStack(spacing: 18) { AppMark(size: clamp(90, h * 0.16, 160)); Text("Encore").font(look.theme.poster(64)).foregroundStyle(t.ink) }.any()
    }

    // MARK: Pages

    func home(_ c: HomeContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        (c.lead.map { lead in [PageRow("lead", 340) { self.top(lead, w, h) }] } ?? []) + ([c.first, c.again, c.quick, c.moods].compactMap { $0 } + c.sections).flatMap { section($0, w) }
    }

    func explore(_ c: ExploreContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        (c.lead.map { lead in [PageRow("lead", 340) { self.top(lead, w, h) }] } ?? []) + ([c.new, c.charts, c.moods].compactMap { $0 } + c.sections).flatMap { section($0, w) }
    }

    func library(_ c: LibraryContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("liked", 340, gap: 22) { self.top(c.liked, w, h) }, PageRow("tabs", 40, gap: 20) { self.libraryTabs(c, w) }]
            + [c.playlists.map { var p = $0; p.title = ""; return p }, c.artists, c.uploads].compactMap { $0 }.flatMap { section($0, w) }
    }

    func album(_ c: AlbumContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("top", 340, gap: 28) { self.top(c.top, w, h) }] + section(PageSection(id: "tracks", title: "", kind: .songs, items: c.tracks), w) + c.sections.flatMap { section($0, w) }
    }

    func artist(_ c: ArtistContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("top", 380) { self.top(c.top, w, h) }] + ([c.songs, c.albums].compactMap { $0 } + c.sections).flatMap { section($0, w) }
    }

    func search(_ c: SearchContent, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        [PageRow("field", 78, gap: 6) { c.field }] + (c.top.map { top in [PageRow("top", 340) { self.top(top, w, h) }] } ?? [])
            + ([c.songs].compactMap { $0 } + c.sections).flatMap { section($0, w) }
    }

    /// Settings: the chosen part's name, the list of parts, and the controls. It scrolls as one page.
    func settings(_ c: SettingsContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        VStack(alignment: .leading, spacing: 0) {
            title(c.chosen.rawValue).padding(.horizontal, 28).padding(.top, 34)
            HStack(alignment: .top, spacing: 36) { SettingsNav(c: c, t: t, wide: w > 900).frame(width: w > 900 ? 246 : 186); c.controls.frame(width: max(200, w - 56 - 36 - (w > 900 ? 246 : 186))) }.padding(28)
        }.any()
    }

    /// Pages that are a list: Playlists, Songs, History, Charts … `right` holds the page's own buttons.
    /// Whether the top of a playlist is a coloured band up to the corner of the window. Then the pill may lie on it.
    var topFillsCorner: Bool { false }

    func listing(_ name: String, sub: String, right: AnyView, top: TopContent?, _ parts: [PageSection], _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        if var c = top {
            let rest = parts.flatMap { section($0, w) }
            if topFillsCorner { return [PageRow("head", 340, gap: 30) { self.top(c, w, h) }] + rest }
            // What this is ("Playlist") stands beside the pill with Back and Forward, so the pill never lies on the cover.
            let kind = c.small
            c.small = ""
            return [PageRow("kind", 60, gap: 0) {
                Text(kind).letters(22, .bold).lineLimit(1).foregroundStyle(self.t.ink).besidePill().padding(.horizontal, 28)
                    .frame(width: w, height: 74, alignment: .leading).frame(height: 60, alignment: .top)
            }, PageRow("head", 340, gap: 30) { [c] in self.top(c, w, h) }] + rest
        }
        let head = PageRow("head", 74, gap: 6) {
                HStack(spacing: 14) {
                    Text(name).letters(22, .bold).lineLimit(1).fixedSize()
                    Text(sub).letters(14).foregroundStyle(self.t.dim).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    right
                }
                .paint(self.t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 74)
            }
        return [head] + parts.flatMap { section($0, w) }
    }

    /// One section as rows: its heading, then what's in it. Long lists of songs come in parts, so only what you see is drawn.
    func section(_ s: PageSection, _ w: CGFloat) -> [PageRow] {
        let W = w - 56
        guard !s.items.isEmpty else { return [] }
        var out: [PageRow] = []
        if !s.title.isEmpty { out.append(PageRow(s.id + ".title", 30, gap: 16) { SectionHead(section: s, t: self.t) { self.title(s.title) }.frame(width: W).padding(.horizontal, 28) }) }
        let parts: [PageSection]
        if s.kind == .songs, s.items.count > 30 {
            parts = stride(from: 0, to: s.items.count, by: 24).map { i in
                var p = s; p.items = Array(s.items[i..<min(i + 24, s.items.count)]); p.start = i; p.all = s.all ?? s.items; return p
            }
        } else { parts = [s] }
        for (i, p) in parts.enumerated() {
            out.append(PageRow("\(s.id).\(i)", s.kind == .songs ? CGFloat(p.items.count) * 32 : 300, gap: i == parts.count - 1 ? 42 : 12) { self.body(p, W).padding(.horizontal, 28) })
        }
        return out
    }

    /// Only what's under the heading.
    func body(_ s: PageSection, _ W: CGFloat) -> AnyView {
        switch s.kind {
        case .cards: return cards(s, W)
        case .songs: return songs(s, W)
        case .people: return people(s, W)
        case .moods:
            // Moods are large cards with pictures. Genres are many, so theirs are low.
            guard s.title.localizedCaseInsensitiveContains("genre"), !s.title.localizedCaseInsensitiveContains("mood") else { return moods(s, W) }
            return Columns(items: s.items, n: columns(W, 210, 2, 6), gap: 12, W: W) { g, k, _ in GenreCard(item: g, k: k, radius: self.round, t: self.t) }.any()
        }
    }

    func libraryTabs(_ c: LibraryContent, _ w: CGFloat) -> AnyView {
        HStack(spacing: 12) { c.tabs; Spacer(minLength: 0); Pill(title: "New playlist", icon: "plus", fill: t.ink, text: t.page.color, small: true, action: c.newPlaylist) }
            .padding(.horizontal, 28).frame(width: w).any()
    }

    // MARK: The full-screen player: the whole window

    func playing(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        let W = w - 80, bh = BigBoard.height(W), y = h - bh - 30, s = min(y - 110, w * 0.42)
        return Board(w: w, h: h) {
            self.t.body(c.cover).color
            PlayerTop(w: w)
            Cover(c.url, s, radius: s * 0.05).at((w - s) / 2, 76)
            BigBoard(W: W, fill: self.t.whiteFill, sign: .ink, t: self.t).at(40, y)
        }.paint(t.white).any()
    }

    func lyrics(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        Board(w: w, h: h) {
            self.t.body(c.cover).color
            PlayerTop(w: w)
            CalmLyrics(size: clamp(34, h * 0.075, 74)).frame(width: w * 0.8, height: h - 200).at(w * 0.1, 80)
        }.paint(t.white).any()
    }

    func queue(_ c: NowContent, _ w: CGFloat, _ h: CGFloat) -> AnyView {
        Board(w: w, h: h) {
            PlayerTop(w: w)
            QueueScroll(x: 28, y: 64, W: w - 56, h: h) {
                VStack(alignment: .leading, spacing: 14) {
                    QueueHead(W: w - 56, t: self.t)
                    self.songs(PageSection(id: "queue", title: "", kind: .songs, items: c.next), w - 56)
                }
            }
        }.paint(t.ink).any()
    }

    // MARK: The small players

    /// 300 wide.
    func tall(_ c: NowContent) -> AnyView {
        VStack(spacing: 16) {
            Cover(c.url, 256, radius: 18)
            FitText(text: c.item.title, size: 34, colour: t.white); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1)
            TimeLine(h: 6); Trio(s: 50, fill: t.pill.color, sign: .ink, more: true)
        }
        .padding(22).frame(width: 300).background(t.body(c.cover).color).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.white).any()
    }

    /// 384 wide.
    func strip(_ c: NowContent) -> AnyView {
        HStack(spacing: 14) {
            Cover(c.url, 72, radius: 14)
            VStack(alignment: .leading) { FitText(text: c.item.title, size: 24, colour: t.white); Text(c.item.artistLine).letters(13).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
            Trio(s: 42, fill: t.pill.color, sign: .ink)
        }
        .padding(12).frame(width: 384, height: 96).background(t.body(c.cover).color).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).paint(t.white).any()
    }

    /// The top of the player in the menu bar, 340 wide.
    func menu(_ c: NowContent) -> AnyView {
        HStack(spacing: 14) {
            Cover(c.url, 92, radius: 14)
            VStack(alignment: .leading) { FitText(text: c.item.title, size: 34, lines: 2, colour: t.ink); Text(c.item.artistLine).letters(14).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18).frame(width: 340).any()
    }

    /// About 600 x 300, for the lock screen.
    func land(_ c: NowContent) -> AnyView {
        HStack(spacing: 28) {
            Cover(c.url, 240, radius: 22)
            VStack(alignment: .leading, spacing: 10) { FitText(text: c.item.title, size: 60, lines: 2, colour: t.white); Text(c.item.artistLine).letters(17, .semibold).lineLimit(1); TimeLine(h: 7); Trio(s: 54, fill: t.whiteFill, sign: .ink, gap: 12) }
        }
        .padding(28).frame(width: 620, height: 300).background(t.body(c.cover).color).clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous)).paint(t.white).any()
    }

    // MARK: Sums

    /// What a section shows in `n` columns: whole rows only when it has a limit, everything when it doesn't.
    func whole(_ s: PageSection, _ n: Int) -> [MediaItem] {
        guard let rows = s.rows, n > 0 else { return s.items }
        return Array(s.items.prefix(max(n, min(rows * n, s.items.count / n * n))))
    }
    /// How many columns a list of song cards gets (the mock-ups' songCols).
    func songColumns(_ s: PageSection, _ W: CGFloat, _ ideal: CGFloat) -> Int { columns(W, s.wide ? ideal * 1.5 : ideal, 1, s.wide ? 2 : 3) }

    /// The plain list of songs the mock-ups use on Home, Search and artist pages: two columns, read downwards.
    func plainSongs(_ s: PageSection, _ W: CGFloat, line: Bool = false, most: Int = 10) -> AnyView {
        Columns(items: Array(s.items.prefix(most)), n: W > 1050 ? 2 : 1, gap: 34, rowGap: 0, down: true, W: W) { g, k, _ in
            SongLine(item: g, list: s.all ?? s.items, rank: s.ranked ? (k + 1, self.t.accent) : nil, ruled: line)
        }.paint(t.ink).any()
    }

    /// `n` columns, or one fewer when that leaves a fuller last row.
    func even(_ count: Int, _ n: Int) -> Int { n < 4 || count < n ? n : (count / (n - 1) * (n - 1) > count / n * n ? n - 1 : n) }
}

extension AppTheme {
    /// The class that draws this theme.
    @MainActor func design(_ look: ThemeLook, _ t: Tones) -> ThemeDesign {
        switch self {
        case .headliner: return HeadlinerDesign(look: look, t: t)
        case .setlist: return SetlistDesign(look: look, t: t)
        case .accordion: return AccordionDesign(look: look, t: t)
        case .flyer: return FlyerDesign(look: look, t: t)
        case .vinyl: return VinylDesign(look: look, t: t)
        case .mixtape: return MixtapeDesign(look: look, t: t)
        case .sticker: return StickerDesign(look: look, t: t)
        case .bubble: return BubbleDesign(look: look, t: t)
        case .backstage: return BackstageDesign(look: look, t: t)
        case .sampler: return SamplerDesign(look: look, t: t)
        case .classic: return ThemeDesign(look: look, t: t)
        }
    }
}

extension ThemeLook {
    /// The design in light or dark mode. Made once and kept.
    @MainActor func design(_ scheme: ColorScheme) -> ThemeDesign {
        let key = "\(theme.rawValue)|\(palette.id)|\(scheme == .dark)"
        if let hit = Self.designs[key] { return hit }
        let d = theme.design(self, tones(scheme))
        Self.designs[key] = d
        return d
    }
    @MainActor private static var designs: [String: ThemeDesign] = [:]
}
