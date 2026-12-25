// Fills the themes' pages with what YouTube Music sends. How things look is up to the design (ThemeDesign.swift).

import SwiftUI

/// A page drawn by the theme: its rows, one under the other, with room for the player bar at the end.
struct ThemedFeed: View {
    /// Changes when the page shows something else.
    let key: String
    var canLoadMore = false
    var onNearEnd: () -> Void = {}
    var onPull: (CGFloat) -> Void = { _ in }
    let rows: (ThemeDesign, CGFloat, CGFloat) -> [PageRow]
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    /// Empty space under every page, so its end clears the player bar.
    static let end: CGFloat = 112

    var body: some View {
        GeometryReader { g in
            let design = look.design(scheme), w = g.size.width.rounded(.down)
            if w > 200 {
                let all = rows(design, w, g.size.height)
                FeedView(rows: all.map { r in FeedRow(id: r.id, estimate: r.estimate, spacing: r.id == all.last?.id && !canLoadMore ? 0 : r.gap) { AnyView(r.content.environment(\.topOfPage, r.id == all.first?.id)) } } + tail,
                         resetKey: "\(look.theme)|\(key)", canLoadMore: canLoadMore, onNearEnd: onNearEnd, onPull: onPull)
                    .letters(14).foregroundStyle(design.t.ink).environment(\.paint, design.t.ink)
            }
        }
    }

    private var tail: [FeedRow] {
        (canLoadMore ? [FeedRow(id: "more", estimate: 52, spacing: 0) { AnyView(ProgressView().frame(maxWidth: .infinity).padding()) }] : [])
            + [FeedRow(id: "bottom", estimate: Self.end, spacing: 0) { AnyView(Color.clear.frame(height: Self.end)) }]
    }
}

/// While a page loads, or when it can't: calm grey shapes, or what went wrong with a button.
struct ThemedWait: View {
    var error: String? = nil
    var again: () -> Void = {}
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var dim = false
    var body: some View {
        let t = look.tones(scheme)
        if let error {
            VStack(spacing: 0) {
                Icon("cloud", 40)
                Text("Couldn't load").font(look.theme.poster(34)).padding(.top, 12).padding(.bottom, 6)
                Text(error).letters(14).multilineTextAlignment(.center).frame(maxWidth: 360).padding(.bottom, 16)
                Pill(title: "Try again", icon: "rep", fill: t.ink, text: t.page.color, small: true, action: again)
            }
            .foregroundStyle(t.ink).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 22) {
                RoundedRectangle(cornerRadius: 30, style: .continuous).fill(t.soft).frame(height: 300)
                ForEach(0..<4, id: \.self) { k in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(t.soft).frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 9) {
                            Capsule().fill(t.soft).frame(width: [320, 230, 360, 270][k], height: 14)
                            Capsule().fill(t.soft).frame(width: [170, 140, 200, 150][k], height: 11)
                        }
                    }
                    .opacity(1 - Double(k) * 0.2)
                }
            }
            .padding(28).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .opacity(dim ? 0.5 : 1)
            .onAppear { if !calm { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { dim = true } } }
            .accessibilityElement(children: .ignore).accessibilityLabel("Loading")
        }
    }
}

/// A page with nothing on it yet.
struct ThemedEmpty: View {
    let icon: String, title: String, text: String
    let t: Tones
    @Environment(\.look) private var look
    var body: some View {
        VStack(spacing: 6) {
            Icon(icon, 40)
            Text(title).font(look.theme.poster(34)).padding(.top, 6)
            Text(text).letters(14).multilineTextAlignment(.center).frame(maxWidth: 420)
        }
        .foregroundStyle(t.ink).frame(maxWidth: .infinity).padding(.vertical, 70)
    }
}

/// The field that narrows a long list.
struct FilterPill: View {
    @Binding var text: String
    let t: Tones
    var w: CGFloat = 170
    var body: some View {
        HStack(spacing: 8) {
            Icon("find", 16)
            TextField("Filter", text: $text).textFieldStyle(.plain).letters(13.5, .semibold)
            if !text.isEmpty { Button { text = "" } label: { Icon("x", 14) }.buttonStyle(.plain).accessibilityLabel("Clear") }
        }
        .foregroundStyle(t.ink).padding(.horizontal, 13).frame(width: w, height: 36).background(t.soft, in: Capsule())
    }
}

// MARK: - From YouTube's answer to a page

@MainActor
enum PageMaker {
    /// "2013 • 13 songs • 1 hour, 14 minutes" as "2013, 13 songs, 1 hr 14 min".
    static func plain(_ note: String) -> String {
        [(" hours, ", " hr "), (" hour, ", " hr "), (" hours", " hr"), (" hour", " hr"), (" minutes", " min"), (" minute", " min"), (" • ", ", ")]
            .reduce(note) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    static func open(_ id: String, _ params: String?, _ title: String) {
        AppModel.shared.push(id.hasPrefix("VL") || id.hasPrefix("MPRE") ? .collection(id) : .browse(id, params, title))
    }

    static func section(_ s: Shelf, rows: Int? = nil, hide: (() -> Void)? = nil, ranked: Bool = false, expand: (() -> Void)? = nil) -> PageSection {
        let kind = PageSection.kind(of: s.items, style: s.style)
        let limit = s.moreBrowseId == nil && expand == nil ? nil : rows
        return PageSection(id: s.id.uuidString, title: s.title.isEmpty ? (s.strapline ?? "") : s.title, kind: kind,
                           items: kind == .songs && limit != nil ? Array(s.items.prefix(12)) : s.items,
                           more: s.moreBrowseId.map { id in { open(id, s.moreParams, s.title) } } ?? (s.items.count > 6 ? expand : nil), hide: hide,
                           ranked: ranked && kind == .songs, note: s.title.isEmpty ? nil : s.strapline, rows: limit, wide: s.items.contains { $0.kind == .episode || $0.kind == .podcast }, all: kind == .songs ? s.items : nil)
    }

    /// The top of a page from one album, playlist or artist: Play, Shuffle and the menu.
    static func top(_ i: MediaItem, small: String, play: String = "Play") -> TopContent {
        let p = PlayerController.shared
        let open = i.kind.isCollection || i.kind == .artist
        return TopContent(small: small, title: i.title, sub: i.kind.isPlayable ? i.artistLine : i.maker, url: i.thumbnail.map { Thumbs.upscale($0, size: 900) }, round: i.kind == .artist,
                          actions: PageActions(play: { p.play(i) }, shuffle: open ? { p.play(i, shuffle: true) } : { p.startRadio(i) },
                                               named: open ? ("Open", { AppModel.shared.open(i) }) : nil, more: AnyView(ItemMenu(item: i))),
                          playLabel: play, shuffleLabel: open ? "Shuffle" : "Start a mix", item: i)
    }

    /// "Title (Slowed + Reverb)" and "Title" are the same song.
    private static func songName(_ title: String) -> String {
        let name = title.prefix { $0 != "(" }.trimmingCharacters(in: .whitespaces).lowercased()
        return name.isEmpty ? title.lowercased() : name
    }

    static func home(_ page: BrowsePage, extra: [Shelf], last: Track?, dial: [MediaItem], expanded: Set<String>, expand: @escaping (String) -> Void) -> HomeContent {
        let prefs = Prefs.shared
        let hidden = Set(prefs.hiddenHomeSections)
        var shelves = page.shelves.filter { !hidden.contains($0.title) && !$0.items.isEmpty }
        func make(_ s: Shelf, rows: Int? = 2) -> PageSection {
            let id = s.id.uuidString
            return section(s, rows: expanded.contains(id) ? nil : rows, hide: { prefs.hiddenHomeSections.append(s.title) }, expand: expanded.contains(id) ? nil : { expand(id) })
        }
        func take(_ match: (Shelf) -> Bool) -> Shelf? { shelves.firstIndex(where: match).map { shelves.remove(at: $0) } }

        var out = HomeContent(sections: [])
        out.quick = take { $0.style == .quickPicks || PageSection.kind(of: $0.items, style: $0.style) == .songs }.map { make($0) }
        out.first = take { $0.style == .cards }.map { make($0) }
        if out.first == nil {
            // On some days YouTube sends only lists of songs. Then the covers of one of them open the page, instead of a hole.
            out.first = take { Set($0.items.map { songName($0.title) }).count > 3 }.map { make($0) }
            if out.first == nil { swap(&out.first, &out.quick) }
            out.first?.kind = .cards
        }
        if let last {
            var i = last.asItem
            i.thumbnail = last.largeArtwork
            out.lead = top(i, small: "Pick up where you left off", play: "Resume")
            // The song itself goes on from where it was.
            out.lead?.actions.play = { let p = PlayerController.shared; if p.current?.videoId == last.videoId { p.resume() } else { p.play(i) } }
        } else if let i = (out.first?.items ?? []).first(where: { $0.kind.isCollection }) ?? shelves.flatMap(\.items).first(where: { $0.kind.isCollection }) {
            out.lead = top(i, small: out.first?.title ?? "For you")
        }
        // The song on top isn't repeated in the row below it ("Covers and remixes" is full of it).
        if let title = out.lead?.title { out.first?.items.removeAll { songName($0.title) == songName(title) } }
        if SpeedDialStore.shared.visible, !dial.isEmpty {
            out.again = PageSection(id: "dial", title: "Speed Dial", kind: .cards, items: dial, more: { AppModel.shared.selection = .speedDial }, rows: expanded.contains("dial") ? nil : 2)
        } else { out.again = take { $0.style == .cards }.map { make($0) } }
        // A new album gets the big place halfway down.
        if let s = shelves.first(where: { $0.title.localizedCaseInsensitiveContains("new") || $0.title.localizedCaseInsensitiveContains("album") }) ?? shelves.last,
           let i = s.items.first(where: { $0.kind == .album || $0.kind == .single || $0.kind == .ep }) { out.feature = top(i, small: s.title) }
        if prefs.showHomeChips, !page.chips.isEmpty {
            out.moods = PageSection(id: "moods", title: "In the mood for", kind: .moods,
                                    items: page.chips.map { MediaItem(id: "chip." + $0.title, kind: .mood, title: $0.title, browseId: $0.browseId ?? "FEmusic_home", params: $0.params) },
                                    more: { AppModel.shared.selection = .moods }, rows: 2)
        }
        out.sections = shelves.map { make($0) } + extra.filter { !hidden.contains($0.title) && !$0.items.isEmpty }.map { make($0) }
        return out
    }

    static func explore(_ page: BrowsePage, extra: [Shelf], expanded: Set<String>, expand: @escaping (String) -> Void) -> ExploreContent {
        // YouTube's own buttons for New releases, Charts and Moods are left out: the sidebar has them.
        var shelves = page.shelves.filter { !$0.items.isEmpty && !$0.items.contains { ["FEmusic_new_releases", "FEmusic_charts"].contains($0.browseId) } }
        func make(_ s: Shelf) -> PageSection {
            let id = s.id.uuidString
            return section(s, rows: expanded.contains(id) ? nil : 2, ranked: s.title.localizedCaseInsensitiveContains("top") || s.title.localizedCaseInsensitiveContains("trending"),
                           expand: expanded.contains(id) ? nil : { expand(id) })
        }
        func take(_ match: (Shelf) -> Bool) -> Shelf? { shelves.firstIndex(where: match).map { shelves.remove(at: $0) } }
        var out = ExploreContent(sections: [])
        out.new = take { $0.items.contains { $0.kind == .album || $0.kind == .single || $0.kind == .ep } }.map(make)
        // Some countries get no new albums; then the first covers there are (new videos) open the page.
        if out.new == nil { out.new = take { PageSection.kind(of: $0.items, style: $0.style) == .cards }.map(make) }
        out.moods = take { PageSection.kind(of: $0.items, style: $0.style) == .moods }.map(make)
        out.charts = take { PageSection.kind(of: $0.items, style: $0.style) == .songs && $0.items.count > 5 }.map(make)
        out.charts?.ranked = true
        if let i = out.new?.items.first { out.lead = top(i, small: "New this week") }
        out.sections = (shelves + extra.filter { !$0.items.isEmpty }).map(make)
        return out
    }
}

// MARK: - Library

/// The Library's first page: Liked Music, your playlists, the artists you follow, your uploads.
struct LibraryHome: View {
    @EnvironmentObject private var model: AppModel
    @State private var liked: CollectionPage?
    @State private var artists: [MediaItem] = []
    @State private var uploads: [MediaItem] = []

    var body: some View {
        ThemedFeed(key: "library") { d, w, h in
            let nothing = model.playlists.isEmpty && artists.isEmpty && uploads.isEmpty
            // Without an account there is nothing to show but the way in.
            if nothing, model.signedIn != true {
                return d.listing("Library", sub: "", right: AnyView(EmptyView()), top: nil, [], w, h) + [d.extra(PageRow("empty", 300) { empty(d.t) }, w, h)]
            }
            return d.library(content(d.t, w), w, h) + (nothing ? [d.extra(PageRow("empty", 300) { empty(d.t) }, w, h)] : [])
        }
            .task(id: model.refreshToken) {
                async let l = try? InnerTube.shared.collection("VLLM")
                async let a = try? InnerTube.shared.library(.artists)
                async let u = try? InnerTube.shared.uploads(.songs)
                liked = await l
                artists = (await a)?.shelves.flatMap(\.items).filter { $0.browseId != nil } ?? []
                uploads = await u ?? []
            }
    }

    @ViewBuilder private func empty(_ t: Tones) -> some View {
        if model.signedIn == true {
            ThemedEmpty(icon: "lib", title: "Nothing here yet", text: "Playlists you make and artists you follow appear here.", t: t)
        } else {
            VStack(spacing: -40) {
                ThemedEmpty(icon: "lib", title: "Your library is on YouTube", text: "Sign in to see your playlists, songs and artists here.", t: t)
                Pill(title: "Sign in", fill: t.pill.color, text: .ink) { model.showSignIn = true }.padding(.bottom, 60)
            }
        }
    }

    private func content(_ t: Tones, _ w: CGFloat) -> LibraryContent {
        let player = PlayerController.shared
        func play(_ shuffle: Bool) { if let liked { Task { await player.play(liked, shuffle: shuffle) } } else { model.selection = .liked } }
        let covers = (liked?.tracks ?? []).compactMap(\.thumbnail)
        func to(_ s: InnerTube.LibrarySection) -> () -> Void { { model.selection = .library(s) } }
        return LibraryContent(
            liked: TopContent(small: "Your library", title: "Liked Music", sub: liked.map { PageMaker.plain($0.secondSubtitle) } ?? "Every song you gave a thumbs up", url: covers.first,
                              actions: PageActions(play: { play(false) }, shuffle: { play(true) }, named: ("Open", { model.selection = .liked }))),
            covers: Array(covers.prefix(8)),
            playlists: model.playlists.isEmpty ? nil : PageSection(id: "playlists", title: "Playlists", kind: .cards, items: model.playlists),
            artists: artists.isEmpty ? nil : PageSection(id: "artists", title: "Artists you follow", kind: .people, items: artists, more: to(.artists), rows: 1),
            uploads: uploads.isEmpty ? nil : PageSection(id: "uploads", title: "Uploaded songs", kind: .songs, items: Array(uploads.prefix(6)), more: to(.uploads), all: uploads),
            tabs: LibraryTabs(chosen: nil, w: w, t: t).any(), newPlaylist: { model.newPlaylistFor = [] })
    }
}

/// Playlists, Songs, Albums … as one row of choices; as many as fit, the rest under More.
struct LibraryTabs: View {
    let chosen: InnerTube.LibrarySection?
    let w: CGFloat
    let t: Tones
    var body: some View {
        let all: [InnerTube.LibrarySection] = [.playlists, .songs, .albums, .artists, .subscriptions, .podcasts, .uploads, .history]
        let n = w > 1090 ? 8 : w > 780 ? 5 : w > 560 ? 3 : 2
        HStack(spacing: 0) {
            Choices(options: all.prefix(n).map { ($0, $0.rawValue) }, chosen: chosen ?? .playlists, t: t) { AppModel.shared.selection = .library($0) }
            if n < all.count {
                Menu { ForEach(all.dropFirst(n)) { s in Button(s.rawValue) { AppModel.shared.selection = .library(s) } } } label: { Text("More").letters(13, .semibold).padding(.horizontal, 13).frame(height: 30) }
                    .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize()
            }
        }
        .foregroundStyle(t.ink)
    }
}

/// Speed Dial on a page of its own.
struct SpeedDialPage: View {
    @ObservedObject private var store = SpeedDialStore.shared
    @ObservedObject private var stats = PlayStats.shared
    var body: some View {
        ThemedFeed(key: "speed") { d, w, h in
            let artists = store.pinned.filter { $0.kind == .artist }, rest = store.pinned.filter { $0.kind != .artist }
            let played = stats.recent(6).map(\.asItem)
            let parts = [PageSection(id: "pins", title: "", kind: .cards, items: rest), PageSection(id: "played", title: "Last played", kind: .songs, items: played),
                         PageSection(id: "people", title: "Artists you pinned", kind: .people, items: artists)]
            let head = d.listing("Speed Dial", sub: "One click away", right: Pill(title: "Edit", fill: d.t.soft, text: d.t.ink, small: true) { Panels.shared.speedDial = true }.any(), top: nil, parts, w, h)
            return head + (store.pinned.isEmpty ? [PageRow("empty", 240) { ThemedEmpty(icon: "pin", title: "One click away", text: "Right-click any song, album, playlist or artist and choose “Add to Speed Dial”.", t: d.t) }] : [])
        }
    }
}

// MARK: - Search

/// The large search field on the Search page, with the filters beside it.
struct SearchBar<Filters: View>: View {
    let w: CGFloat
    let t: Tones
    @ViewBuilder let filters: () -> Filters
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var search = SearchController.shared
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 11) {
                Icon("find")
                TextField("Songs, artists, lyrics…", text: $model.searchText).textFieldStyle(.plain).letters(16, .semibold).focused($focused).tint(t.accent)
                    .onSubmit { search.commit() }
                    .onKeyPress(.downArrow) { search.visible = true; search.move(1); return .handled }
                    .onKeyPress(.upArrow) { search.move(-1); return .handled }
                    .onKeyPress(.escape) { if search.visible { search.visible = false } else { focused = false }; return .handled }
                if search.loading { ProgressView().controlSize(.small) }
                if !model.searchText.isEmpty { RoundButton(icon: "x", label: "Clear", size: 30) { model.searchText = ""; focused = true } }
            }
            .padding(.leading, 17).padding(.trailing, 8).frame(maxWidth: .infinity).frame(height: 46).background(t.soft, in: Capsule()).contentShape(Capsule())
            .onTapGesture { focused = true; search.visible = true }
            .anchorPreference(key: SearchFieldAnchorKey.self, value: .bounds) { $0 }
            filters()
        }
        .foregroundStyle(t.ink).besidePill().padding(.horizontal, 28).frame(width: w, height: 78)
        .onAppear { if model.focusSearch || model.submittedSearch.isEmpty { focused = true; search.visible = true; model.focusSearch = false } }
        .onChange(of: model.focusSearch) { if model.focusSearch { focused = true; search.visible = true; model.focusSearch = false } }
        .onChange(of: model.searchText) {
            search.queryChanged(model.searchText)
            if focused, model.searchText != model.submittedSearch { search.visible = true }
        }
        .onChange(of: search.visible) { if !search.visible { focused = false } }
    }
}
