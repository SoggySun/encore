// An album or playlist: cover, Play and Shuffle, the song list.

import SwiftUI

// MARK: - Album / playlist

struct CollectionView: View {
    let browseId: String
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    @State private var page: CollectionPage?
    @State private var tracks: [MediaItem] = []
    @State private var stagger = StaggerClock()
    @State private var continuation: String?
    /// Failed attempts to load the next page; a network blip shouldn't end the list early.
    @State private var loadFailures = 0
    @State private var error: String?
    @State private var reload = 0
    @State private var filter = ""
    @State private var descExpanded = false
    @State private var saved: Bool?
    @State private var loadingMore = false
    @State private var confirmDelete = false
    @State private var pageWidth: CGFloat = 900
    @Environment(\.look) private var look

    var body: some View {
        Group {
            if !look.isClassic {
                if let page { themedPage(page) } else { ThemedWait(error: error) { self.error = nil; reload += 1 } }
            } else if let page {
                // Native list (NSTableView): rows are recycled as you scroll, so
                // even thousands of songs scroll at the display's full frame rate.
                List {
                    // Spacing as padding inside the row: the native list applies a row's
                    // large top inset below it too, which left a ~70 pt gap above the songs.
                    header(page)
                        .padding(.top, PageInsets.top)
                        .padding(.bottom, 18)
                        .listChrome()
                        .background(GeometryReader { g in
                            // In steps of 20 pt: the whole list re-renders when it changes,
                            // which made resizing the window stutter.
                            let width = (g.size.width / 20).rounded(.down) * 20
                            Color.clear.onChange(of: width, initial: true) { pageWidth = width }
                        })
                    trackRows(page)
                    ForEach(page.otherShelves) { ShelfView(shelf: $0).listChrome(top: 28) }
                    Color.clear.frame(height: PageInsets.bottom).listChrome()
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
            } else if let error {
                ErrorView(message: error) { self.error = nil; reload += 1 }
            } else { LoadingView() }
        }
        .task(id: "\(browseId)#\(reload)") { await load() }
        .navigationTitle(page?.title ?? "")
        .confirmationDialog("Delete “\(page?.title ?? "")”?", isPresented: $confirmDelete) {
            Button("Delete Playlist", role: .destructive) { deletePlaylist() }
        } message: {
            Text("It's removed from your YouTube Music account. This can't be undone.")
        }
    }

    private func show(_ p: CollectionPage) { page = p; tracks = p.tracks; continuation = p.continuation; saved = p.isSaved }

    private func load() async {
        if page == nil, let kept: CollectionPage = KeptPages.find(browseId) { show(kept) }
        do {
            let p = try await InnerTube.shared.collection(browseId)
            KeptPages.keep(browseId, p)
            // The same songs as the kept copy: leave them, with any that were loaded since.
            if let page, page.title == p.title, tracks.prefix(p.tracks.count).map(\.videoId) == p.tracks.map(\.videoId) { saved = p.isSaved } else { show(p) }
            error = nil
            if browseId == "VLLM" { LikeStore.shared.seedLiked(p.tracks.compactMap(\.videoId)) }
        } catch is CancellationError {
        } catch { if page == nil { self.error = error.localizedDescription } }
    }

    /// The page with everything loaded so far (and where the rest continues).
    private func current(_ p: CollectionPage) -> CollectionPage {
        guard !loadingMore else { return p }   // a part is on its way: start over from the first
        var now = p
        now.tracks = tracks
        now.continuation = continuation
        return now
    }

    /// Runs `action` with every song, also the ones this page hasn't loaded yet.
    private func withAllTracks(_ p: CollectionPage, _ action: @escaping ([Track]) -> Void) {
        let p = current(p)
        Task { action((p.tracks + (await InnerTube.shared.remainingTracks(of: p))).compactMap(\.track)) }
    }

    /// Header adapts to the page width: side-by-side when there's room,
    /// stacked (cover above details) when the window or pane is narrow.
    private func themedPage(_ p: CollectionPage) -> some View {
        ThemedFeed(key: browseId, canLoadMore: continuation != nil, onNearEnd: { loadMore() }) { d, w, h in
            let shown = filter.isEmpty ? tracks : tracks.filter { $0.title.localizedCaseInsensitiveContains(filter) || $0.artistLine.localizedCaseInsensitiveContains(filter) }
            let more = p.otherShelves.map { PageMaker.section($0) }
            var rows: [PageRow]
            if p.isAlbum {
                rows = d.album(AlbumContent(top: themedTop(p), tracks: shown, sections: more), w, h)
            } else {
                let context = p.playlistId.map { id in PlaylistContext(id: id, editable: p.isEditable) { item in
                    tracks.removeAll { $0.id == item.id }
                    page?.tracks.removeAll { $0.id == item.id }
                } }
                rows = d.listing(p.title, sub: PageMaker.plain(p.secondSubtitle), right: AnyView(EmptyView()), top: themedTop(p),
                                 [PageSection(id: "tracks", title: "", kind: .songs, items: shown, playlist: context)] + more, w, h)
            }
            // What the playlist is about, and a field to find a song in a long list.
            if !(p.description ?? "").isEmpty || tracks.count > 24 {
                let t = d.t, songs = rows.firstIndex { $0.id.hasPrefix("tracks") }
                var place = songs ?? (rows.firstIndex { $0.id == "head" } ?? 0) + 1
                // On an album the words go under the cover. Some themes draw the cover and the songs as one piece: then under that.
                if p.isAlbum, tracks.count <= 24 {
                    place = (rows.firstIndex { $0.id == "top" || $0.id == "cards" } ?? songs ?? 0) + 1
                }
                rows.insert(d.extra(PageRow("about", 38, gap: 22) {
                    HStack(alignment: .top, spacing: 16) {
                        Text(p.description ?? "").letters(14).foregroundStyle(t.dim).lineLimit(2).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                        if tracks.count > 24 { FilterPill(text: $filter, t: t, w: 210) }
                    }
                    .padding(.horizontal, 28).frame(maxWidth: .infinity)
                }, w, h), at: min(place, rows.count))
            }
            return rows
        }
        .environment(\.playSong) { item in
            guard filter.isEmpty, let i = tracks.filter({ $0.track != nil }).firstIndex(where: { $0.id == item.id }) else { return false }
            Task { await player.play(current(p), startAt: i) }
            return true
        }
    }

    private func themedTop(_ p: CollectionPage) -> TopContent {
        let canSave = !p.isEditable && browseId != "VLLM" && !(p.playlistId ?? "").hasPrefix("RD") && p.playlistId != nil
        // The line above the title says "Album" or "Playlist" already.
        let kind = p.subtitle.replacingOccurrences(of: "^(Album|Playlist)( • |$)", with: "", options: .regularExpression)
        let note = PageMaker.plain([kind, p.secondSubtitle].filter { !$0.isEmpty }.joined(separator: " • "))
        return TopContent(small: p.isAlbum ? "Album by " + p.artists.map(\.name).joined(separator: ", ") : browseId == "VLLM" ? "Your library" : "Playlist", title: p.title, sub: note,
                          url: p.thumbnail.map { Thumbs.upscale($0, size: 900) },
                          actions: PageActions(play: { Task { await player.play(current(p)) } }, shuffle: { Task { await player.play(current(p), shuffle: true) } },
                                               named: p.radioPlaylistId.map { r in ("Radio", { Task { await player.playPlaylist(r) } }) },
                                               like: canSave ? saved.map { ($0, { toggleSaved(p) }) } : nil, more: AnyView(moreMenu(p))))
    }

    @ViewBuilder private func header(_ p: CollectionPage) -> some View {
        let compact = pageWidth < 700
        // Fixed cover size (it used to jump between 220 and 260 as the page width
        // changed, e.g. when the sidebar or queue opened).
        let side: CGFloat = compact ? 168 : 240
        let cover = Artwork(url: p.thumbnail.map { Thumbs.upscale($0, size: 600) }, cornerRadius: 16, aspect: 1, size: side)
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.3), radius: 18, y: 10)
        if compact {
            VStack(alignment: .leading, spacing: 16) {
                cover
                details(p, compact: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            // A definite width for the details: the list sizes this row from it, so
            // wrapped text can't be measured at another width and leave a tall gap.
            // Explicit height (the cover's): the native list otherwise sizes this row
            // ~46 pt taller than its content, leaving a gap above the songs.
            HStack(alignment: .bottom, spacing: 26) {
                cover
                details(p, compact: false)
                    .frame(width: max(240, pageWidth - side - 26), alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: side, alignment: .bottom)
        }
    }

    @ViewBuilder private func details(_ p: CollectionPage, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(p.title)
                .font(.system(size: compact ? 24 : 30, weight: .bold))
                .lineLimit(2).minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if !p.artists.isEmpty {
                ArtistLinks(artists: p.artists)
                    .font(.system(size: compact ? 16 : 19, weight: .semibold))
                    .foregroundStyle(Color.accentColor).lineLimit(1)
            }
            let meta = [p.subtitle, p.secondSubtitle].filter { !$0.isEmpty }.joined(separator: " · ")
            if !meta.isEmpty {
                Text(meta).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            if let d = p.description, !d.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d).font(.system(size: 12.5)).foregroundStyle(.secondary)
                        .lineLimit(descExpanded ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if d.count > 120 {
                        Button(descExpanded ? "Less" : "More") { withAnimation(.spring(duration: 0.3)) { descExpanded.toggle() } }
                            .buttonStyle(.plain).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.accentColor)
                    }
                }
                .frame(maxWidth: 620, alignment: .leading)
            }
            // Full labels when they fit, icon-only buttons when they don't; the song
            // filter sits at the end of the same row (long lists only).
            HStack(spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    actionButtons(p, labels: true)
                    actionButtons(p, labels: false)
                }
                Spacer(minLength: 0)
                if tracks.count > 15 {
                    FilterField(text: $filter)
                        .frame(width: compact ? 170 : 210)
                        .padding(.trailing, 10)   // lines up with the rows' ⋯ column
                }
            }
            .padding(.top, 8)
        }
    }

    @ViewBuilder private func actionButtons(_ p: CollectionPage, labels: Bool) -> some View {
        HStack(spacing: 10) {
            Button { Task { await player.play(current(p)) } } label: {
                Label("Play", systemImage: "play.fill").frame(minWidth: labels ? 84 : nil)
            }
            .glassButton(prominent: true).controlSize(.large)
            Button { Task { await player.play(current(p), shuffle: true) } } label: {
                if labels { Label("Shuffle", systemImage: "shuffle").frame(minWidth: 84) } else { Image(systemName: "shuffle") }
            }
            .glassButton().controlSize(.large).help("Shuffle")
            if let radio = p.radioPlaylistId {
                Button { Task { await player.playPlaylist(radio) } } label: {
                    if labels { Label("Radio", systemImage: "dot.radiowaves.left.and.right") } else { Image(systemName: "dot.radiowaves.left.and.right") }
                }
                .glassButton().controlSize(.large).help("Start Radio")
            }
            if !p.isEditable, browseId != "VLLM", !(p.playlistId ?? "").hasPrefix("RD"), p.playlistId != nil, let s = saved {
                Button { toggleSaved(p) } label: { Image(systemName: s ? "checkmark" : "plus") }
                    .glassButton().controlSize(.large).help(s ? "Remove from Library" : "Add to Library")
            }
            Menu { moreMenu(p) } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 30)
                .accessibilityLabel("More")
        }
        .fixedSize()
    }

    private func toggleSaved(_ p: CollectionPage) {
        guard let pid = p.playlistId, let s = saved else { return }
        saved = !s
        Task {
            do {
                try await InnerTube.shared.ratePlaylist(playlistId: pid, saved: !s)
                model.flash(!s ? "Added to Library" : "Removed from Library")
                model.refreshPlaylists()
            } catch {
                saved = s
                model.flash("Couldn't change your library. \(error.localizedDescription)")
            }
        }
    }

    @ViewBuilder private func moreMenu(_ p: CollectionPage) -> some View {
                Button("Play Next") { withAllTracks(p) { player.playNext($0); model.flash("Playing Next") } }
                Button("Add to Queue") { withAllTracks(p) { player.addToQueue($0); model.flash("Added to Queue") } }
                Divider()
                Menu("Add All to Playlist") {
                    ForEach(model.playlists) { pl in Button(pl.title) { withAllTracks(p) { model.addToPlaylist(pl, videoIds: $0.map(\.videoId)) } } }
                }
                Button("Copy Link") {
                    model.copyLink(p.playlistId.map { URL(string: "https://music.youtube.com/playlist?list=\($0)")! })
                }
                if p.isEditable, p.playlistId != nil {
                    Divider()
                    Button("Delete Playlist…", role: .destructive) { confirmDelete = true }
                }
    }

    @ViewBuilder private func trackRows(_ p: CollectionPage) -> some View {
        let shown = filter.isEmpty ? tracks : tracks.filter {
            $0.title.localizedCaseInsensitiveContains(filter) || $0.artistLine.localizedCaseInsensitiveContains(filter)
        }
        ForEach(Array(shown.enumerated()), id: \.element.id) { i, item in
            TrackRow(item: item, index: i + 1, showArtwork: !p.isAlbum, showAlbum: !p.isAlbum && pageWidth > 760,
                     playlistContext: p.playlistId.map { ($0, p.isEditable) },
                     onRemoved: {
                         tracks.removeAll { $0.id == item.id }
                         page?.tracks.removeAll { $0.id == item.id }
                     }) {
                let list = shown.filter { $0.track != nil }
                let start = list.firstIndex { $0.id == item.id } ?? 0
                if filter.isEmpty {
                    Task { await player.play(current(p), startAt: start) }
                } else {
                    player.play(tracks: list.compactMap(\.track), startAt: start)
                }
            }
            .listChrome(top: 1, bottom: 1)
            .staggerIn(i, stagger)
        }
        if continuation != nil {
            ProgressView().frame(maxWidth: .infinity).padding().onAppear { loadMore() }.listChrome()
        }
        if !tracks.isEmpty {
            let total = tracks.compactMap(\.duration).reduce(0, +)
            Text("\(tracks.count) songs\(total > 0 ? ", \(Int(total / 60)) minutes" : "")")
                .font(.system(size: 12)).foregroundStyle(.secondary).listChrome(top: 12)
        }
    }

    private func deletePlaylist() {
        guard let pid = page?.playlistId else { return }
        Task {
            do {
                try await InnerTube.shared.deletePlaylist(playlistId: pid)
                model.refreshPlaylists()
                model.selection = .home
            } catch { model.flash("Couldn't delete it. \(error.localizedDescription)") }
        }
    }

    private func loadMore() {
        guard let token = continuation else { return }
        continuation = nil
        loadingMore = true
        Task {
            defer { loadingMore = false }
            if let (more, next) = try? await InnerTube.shared.collectionContinuation(token) {
                loadFailures = 0
                tracks += more.filter { $0.videoId != nil }
                if browseId == "VLLM" { LikeStore.shared.seedLiked(more.compactMap(\.videoId)) }
                continuation = more.isEmpty ? nil : next
            } else if loadFailures < 3 {
                // Try again shortly (the spinner reappears and asks again), so one
                // failed request doesn't silently cut a long playlist short.
                loadFailures += 1
                try? await Task.sleep(nanoseconds: UInt64(loadFailures) * 2_000_000_000)
                continuation = token
            }
        }
    }
}
