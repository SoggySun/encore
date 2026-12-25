// The page of search results. (The dropdown under the search field is SearchPanel.swift.)

import SwiftUI

// MARK: - Search

struct SearchView: View {
    @Environment(\.look) private var look
    let query: String
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    @State private var filter: Filter = .all
    @State private var results: SearchResults?
    @State private var items: [MediaItem] = []
    @State private var continuation: String?
    /// Failed attempts to load the next page; a network blip shouldn't end the list early.
    @State private var loadFailures = 0
    @State private var error: String?
    @State private var reload = 0
    /// The page of the artist that was found, for its albums and similar artists.
    @State private var artist: ArtistPage?

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", songs = "Songs", videos = "Videos", albums = "Albums", artists = "Artists",
             playlists = "Community playlists", featured = "Featured playlists", podcasts = "Podcasts"
        var id: String { rawValue }
        var params: String? {
            switch self {
            case .all: return nil
            case .songs: return "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"
            case .videos: return "EgWKAQIQAWoKEAkQChAFEAMQBA%3D%3D"
            case .albums: return "EgWKAQIYAWoKEAkQChAFEAMQBA%3D%3D"
            case .artists: return "EgWKAQIgAWoKEAkQChAFEAMQBA%3D%3D"
            case .playlists: return "EgeKAQQoAEABagoQAxAEEAoQCRAF"
            case .featured: return "EgeKAQQoADgBagwQDhAKEAMQBRAJEAQ%3D"
            case .podcasts: return "EgWKAQJQAWoIEBAQERADEBU%3D"
            }
        }
    }

    private var themedPage: some View {
        ThemedFeed(key: "search|\(query)|\(filter.rawValue)", canLoadMore: filter != .all && continuation != nil, onNearEnd: { loadMore() }) { d, w, h in
            let t = d.t, w1 = d.room(w, search: true)
            let field = AnyView(SearchBar(w: w1, t: t) {
                let all: [Filter] = [.all, .songs, .albums, .artists, .playlists, .videos, .podcasts], n = w1 > 1080 ? 7 : w1 > 840 ? 4 : 2
                if w1 <= 700 {
                    ThemedMenu(chosen: $filter, options: all.map { ($0, $0 == .playlists ? "Playlists" : $0.rawValue) }).paint(t.ink)
                } else {
                    // The rest is under More. A filter picked there takes the last place in the row.
                    let shown = all.prefix(n).contains(filter) || !all.contains(filter) ? Array(all.prefix(n)) : all.prefix(n - 1) + [filter]
                    Choices(options: shown.map { ($0, $0 == .playlists ? "Playlists" : $0.rawValue) }, chosen: filter, t: t) { filter = $0 }
                    if n < all.count {
                        Menu { ForEach(all.filter { !shown.contains($0) }, id: \.self) { f in Button(f == .playlists ? "Playlists" : f.rawValue) { filter = f } } } label: { Text("More").letters(13, .semibold).frame(height: 30).contentShape(Rectangle()) }
                            .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().foregroundStyle(t.ink)
                    }
                }
            })
            var out = SearchContent(field: field, sections: [])
            if filter == .all, let r = results {
                if let top = r.top {
                    out.topItem = top
                    out.top = PageMaker.top(top, small: "Best match")
                    if let artist { out.top?.url = artist.thumbnail.map { Thumbs.upscale($0, size: 1200) }; out.top?.sub = artist.subscribersText.map { "Artist, \($0)" } ?? "Artist" }
                }
                let songs = r.shelves.flatMap(\.items).filter { $0.kind == .song }
                if !songs.isEmpty { out.songs = PageSection(id: "songs", title: "Songs", kind: .songs, items: Array(songs.prefix(8)), more: { filter = .songs }, all: songs) }
                let shelves = (artist?.shelves ?? []).filter { PageSection.kind(of: $0.items, style: $0.style) != .songs } + r.shelves.compactMap { s in
                    var s = s
                    s.items.removeAll { $0.kind == .song }
                    return s.items.isEmpty || s.title.isEmpty ? nil : s
                }
                out.sections = shelves.map { PageMaker.section($0) }
            } else if filter != .all, !items.isEmpty {
                out.sections = [PageSection(id: "found", title: "", kind: PageSection.kind(of: items, style: items.allSatisfy { $0.videoId != nil } ? .list : .cards), items: items)]
            }
            let nothing = results != nil && out.top == nil && out.songs == nil && out.sections.isEmpty
            return d.search(out, w, h)
                + (nothing ? [PageRow("none", 240) { ThemedEmpty(icon: "find", title: "Nothing found", text: "Check the spelling, or try fewer words.", t: t) }] : [])
                + (error.map { e in [PageRow("error", 300) { ThemedWait(error: e) { self.error = nil; reload += 1 } }] } ?? [])
                + (results == nil && error == nil && !query.isEmpty ? [PageRow("wait", 80) { ProgressView().frame(maxWidth: .infinity) }] : [])
        }
    }

    var body: some View {
        Group { if look.isClassic { classicPage } else { themedPage } }
        .task(id: "\(query)|\(filter.rawValue)|\(reload)") {
            results = nil; items = []; continuation = nil; error = nil; artist = nil
            guard !query.isEmpty else { return }
            do {
                let r = try await InnerTube.shared.search(query, params: filter.params?.removingPercentEncoding)
                results = r; items = r.items; continuation = r.continuation; error = nil
                if !look.isClassic, filter == .all, let top = r.top, top.kind == .artist, let id = top.browseId { artist = try? await InnerTube.shared.artist(id) }
            } catch is CancellationError {
            } catch { self.error = error.localizedDescription }
        }
        .navigationTitle("Results for “\(query)”")
    }

    private var classicPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Filter.allCases) { f in
                            Button(f.rawValue) { filter = f }.buttonStyle(ChipStyle(selected: filter == f))
                        }
                    }
                }
                if let error {
                    ErrorView(message: error) { self.error = nil; reload += 1 }
                } else if let results {
                    if filter == .all { allResults(results) } else { filtered }
                } else { LoadingView(inset: false) }
            }
            .pagePadding()
        }
    }

    @ViewBuilder private func allResults(_ r: SearchResults) -> some View {
        if r.top == nil && r.shelves.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            SearchOverview(results: r)
        }
    }

    @ViewBuilder private var filtered: some View {
        let isGrid = filter == .albums || filter == .playlists || filter == .featured || filter == .podcasts
        if items.isEmpty {
            ContentUnavailableView.search(text: query)
        } else if isGrid {
            CardGrid(items: items)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    if item.videoId != nil {
                        TrackRow(item: item) { player.play(item) }
                    } else { CollectionRow(item: item) }
                }
            }
        }
        if continuation != nil {
            ProgressView().frame(maxWidth: .infinity).padding().onAppear { loadMore() }
        }
    }

    private func loadMore() {
        guard let token = continuation else { return }
        continuation = nil
        Task {
            if let (more, next) = try? await InnerTube.shared.searchContinuation(token) {
                loadFailures = 0
                let known = Set(items.map(\.id))
                items += more.filter { !known.contains($0.id) }
                continuation = more.isEmpty ? nil : next
            } else if loadFailures < 3 {
                loadFailures += 1
                try? await Task.sleep(nanoseconds: UInt64(loadFailures) * 2_000_000_000)
                continuation = token
            }
        }
    }
}

struct TopResultCard: View {
    let item: MediaItem
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    @State private var hover = false
    var body: some View {
        HStack(spacing: 18) {
            Artwork(url: item.thumbnail.map { Thumbs.upscale($0, size: 400) }, cornerRadius: item.kind == .artist ? 60 : 10, aspect: 1,
                    symbol: item.kind == .artist ? "person.fill" : "music.note", size: 120)
                .frame(width: 120, height: 120)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.title).font(.system(size: 24, weight: .bold)).lineLimit(2)
                Text(item.subtitle).foregroundStyle(.secondary).lineLimit(1)
                HStack {
                    Button { player.play(item) } label: { Label("Play", systemImage: "play.fill") }.glassButton(prominent: true)
                    if item.kind.isCollection || item.kind == .artist {
                        Button("Open") { model.open(item) }.glassButton()
                    } else {
                        Button { player.startRadio(item) } label: { Label("Radio", systemImage: "dot.radiowaves.left.and.right") }.glassButton()
                    }
                }
                .padding(.top, 4)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: 620)
        .cardSurface(16)
        .scaleEffect(hover ? 1.01 : 1)
        .animation(.spring(duration: 0.25), value: hover)
        .onHover { hover = $0 }
        .onTapGesture { model.open(item) }
        .contextMenu { ItemMenu(item: item) }
    }
}


// MARK: - Search overview ("All" tab)

/// Uses the full width: a large top result beside the top songs, then (for
/// artists) their popular songs, albums, singles, videos and bio, then the
/// remaining results. Song lists flow into two columns on wide windows.
struct SearchOverview: View {
    let results: SearchResults
    @State private var artist: ArtistPage?
    @State private var width: CGFloat = 1000
    private var player: PlayerController { .shared }

    private var topSongs: [MediaItem] {
        let songs = results.shelves.flatMap(\.items).filter { $0.videoId != nil }
        return Array(songs.prefix(5))
    }
    private var otherShelves: [Shelf] {
        results.shelves.filter { !$0.title.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            if let top = results.top {
                if width > 960 {
                    HStack(alignment: .top, spacing: 28) {
                        TopResultHero(item: top, artist: artist).frame(width: min(520, width * 0.42))
                        topSongsColumn.frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        TopResultHero(item: top, artist: artist)
                        topSongsColumn
                    }
                }
            }
            if let artist, let top = results.top {
                ForEach(artist.shelves) { shelf in
                    if shelf.style == .list {
                        SongGrid(title: shelf.title.isEmpty ? "Popular" : shelf.title,
                                 strapline: top.title, items: shelf.items, twoColumns: width > 900)
                    } else {
                        ShelfView(shelf: Shelf(title: shelf.title, strapline: top.title, thumbnail: nil,
                                               style: shelf.style, items: shelf.items,
                                               moreBrowseId: shelf.moreBrowseId, moreParams: shelf.moreParams))
                    }
                }
                if let about = artist.description, !about.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About \(artist.name)").font(.system(size: 22, weight: .bold))
                        if let subs = artist.subscribers { Text(subs).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary) }
                        Text(about).font(.system(size: 13)).foregroundStyle(.secondary)
                            .lineLimit(6).frame(maxWidth: 820, alignment: .leading).textSelection(.enabled)
                    }
                }
                Text("More results").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).padding(.bottom, -24)
            }
            ForEach(otherShelves) { shelf in
                if shelf.style == .list {
                    SongGrid(title: shelf.title, strapline: nil, items: shelf.items, twoColumns: width > 900)
                } else {
                    ShelfView(shelf: shelf)
                }
            }
        }
        .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { width = g.size.width } })
        .task(id: results.top?.id) {
            artist = nil
            guard let top = results.top, top.kind == .artist, let bid = top.browseId else { return }
            artist = try? await InnerTube.shared.artist(bid)
        }
    }

    private var topSongsColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Top songs").font(.system(size: 22, weight: .bold))
            VStack(spacing: 2) {
                ForEach(topSongs) { item in
                    TrackRow(item: item, showAlbum: false) { player.play(item) }
                }
            }
        }
    }
}

/// Large top result: big artwork, name, details and actions over a soft tint.
struct TopResultHero: View {
    let item: MediaItem
    let artist: ArtistPage?
    @State private var hover = false
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }

    var body: some View {
        let round = item.kind == .artist
        VStack(alignment: .leading, spacing: 16) {
            Text("Top result").font(.system(size: 22, weight: .bold))
            VStack(alignment: .leading, spacing: 18) {
                Artwork(url: (artist?.thumbnail ?? item.thumbnail).map { Thumbs.upscale($0, size: 600) },
                        cornerRadius: round ? 80 : 14, symbol: round ? "person.fill" : "music.note", size: 160)
                    .frame(width: 160, height: 160)
                    .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title).font(.system(size: 32, weight: .heavy)).lineLimit(2).minimumScaleFactor(0.7)
                    Text(artist?.subscribers.map { "Artist · \($0)" } ?? item.subtitle)
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 10) {
                    Button { player.play(item) } label: { Label("Play", systemImage: "play.fill") }
                        .glassButton(prominent: true).controlSize(.large)
                    if round || item.kind.isCollection {
                        Button { player.play(item, shuffle: true) } label: { Label("Shuffle", systemImage: "shuffle") }
                            .glassButton().controlSize(.large)
                        Button { model.open(item) } label: { Label("Open", systemImage: "arrow.up.right") }
                            .glassButton().controlSize(.large)
                    } else {
                        Button { player.startRadio(item) } label: { Label("Radio", systemImage: "dot.radiowaves.left.and.right") }
                            .glassButton().controlSize(.large)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(20)
            .scaleEffect(hover ? 1.005 : 1)
            .animation(.easeOut(duration: 0.2), value: hover)
            .onHover { hover = $0 }
            .contextMenu { ItemMenu(item: item) }
        }
    }
}

/// A song list that flows into two columns when there's room.
struct SongGrid: View {
    let title: String
    let strapline: String?
    let items: [MediaItem]
    let twoColumns: Bool
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }

    var body: some View {
        let rows = Array(items.prefix(twoColumns ? 10 : 6))
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                if let strapline { Text(strapline).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary) }
                Text(title).font(.system(size: 22, weight: .bold))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24, alignment: .top), count: twoColumns ? 2 : 1),
                      alignment: .leading, spacing: 2) {
                ForEach(rows) { item in
                    if item.videoId != nil {
                        TrackRow(item: item, showAlbum: false) {
                            let list = rows.compactMap(\.track)
                            player.play(tracks: list, startAt: list.firstIndex { $0.videoId == item.videoId } ?? 0)
                        }
                    } else {
                        CollectionRow(item: item)
                    }
                }
            }
        }
    }
}
