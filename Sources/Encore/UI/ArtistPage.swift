// An artist: header, top songs, albums, videos.

import SwiftUI

// MARK: - Artist

struct ArtistView: View {
    let browseId: String
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    @State private var subscribed: Bool?
    @Environment(\.look) private var look

    var body: some View {
        AsyncPage(id: browseId, load: { try await InnerTube.shared.artist(browseId) }) { page, _ in
            if !look.isClassic { themedPage(page) } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    hero(page).padding(.top, ContentView.topBarHeight + 8)
                    VStack(alignment: .leading, spacing: 34) {
                        ForEach(page.shelves) { ShelfView(shelf: $0) }
                        if let d = page.description, !d.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("About").font(.system(size: 22, weight: .bold))
                                Text(d).font(.system(size: 13)).foregroundStyle(.secondary).frame(maxWidth: 760, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    // Room for the floating player bar, like every other page.
                    .padding(.horizontal, pageInset).padding(.bottom, PageInsets.bottom)
                }
            }
            .navigationTitle(page.name)
            }
        }
    }

    private func themedPage(_ page: ArtistPage) -> some View {
        ThemedFeed(key: browseId) { d, w, h in
            var shelves = page.shelves.filter { !$0.items.isEmpty }
            func take(_ match: (Shelf) -> Bool) -> Shelf? { shelves.firstIndex(where: match).map { shelves.remove(at: $0) } }
            let songs = take { PageSection.kind(of: $0.items, style: $0.style) == .songs }.map { PageMaker.section($0) }
            let albums = take { $0.items.contains { $0.kind == .album } }.map { PageMaker.section($0) }
            let subscribed = subscribed ?? page.isSubscribed
            let mix = page.shufflePlaylistId ?? page.radioPlaylistId
            let top = TopContent(small: page.subscribersText ?? "Artist", title: page.name, sub: "",
                                 url: page.thumbnail.map { Thumbs.upscale($0, size: 1600) }, round: true,
                                 actions: PageActions(play: { if let mix { Task { await player.playPlaylist(mix) } } },
                                                      shuffle: page.radioPlaylistId.map { r in { Task { await player.playPlaylist(r) } } },
                                                      named: page.channelId.map { id in (subscribed ? "Subscribed" : "Subscribe", { toggleSubscribed(id, subscribed) }) }),
                                 shuffleLabel: "Radio")
            return d.artist(ArtistContent(top: top, songs: songs, albums: albums, sections: shelves.map { PageMaker.section($0) }, about: page.description), w, h)
                + ((page.description ?? "").isEmpty ? [] : [PageRow("about", 120) {
                    VStack(alignment: .leading, spacing: 12) { d.title("About"); Text(page.description ?? "").letters(14).lineSpacing(4).frame(maxWidth: 760, alignment: .leading).textSelection(.enabled) }
                        .padding(.horizontal, 28)
                }])
        }
        .navigationTitle(page.name)
    }

    private func toggleSubscribed(_ channel: String, _ was: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) { subscribed = !was }
        Task {
            do {
                try await InnerTube.shared.subscribe(channelId: channel, !was)
                model.flash(was ? "Unsubscribed" : "Subscribed")
            } catch {
                subscribed = was
                model.flash("Couldn't change your subscription. \(error.localizedDescription)")
            }
        }
    }

    @ViewBuilder private func hero(_ page: ArtistPage) -> some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { g in
                Artwork(url: page.thumbnail.map { Thumbs.upscale($0, size: 1600) }, cornerRadius: 0, aspect: 16 / 7, symbol: "person.fill", size: 1200)
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
            }
            .frame(height: 380)
            LinearGradient(gradient: .easedFade(.black, opacity: 0...0.75, over: 0.35...1),
                           startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 14) {
                    // Big display name that shrinks to fit long names / narrow windows.
                    Text(page.name)
                        .font(.system(size: 92, weight: .bold))
                        .tracking(-1.5)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
                    HStack(spacing: 10) {
                        if let s = page.shufflePlaylistId {
                            Button { Task { await player.playPlaylist(s) } } label: { Label("Shuffle", systemImage: "shuffle").frame(width: 90) }
                                .glassButton(prominent: true).controlSize(.large)
                        }
                        if let r = page.radioPlaylistId {
                            Button { Task { await player.playPlaylist(r) } } label: { Label("Radio", systemImage: "dot.radiowaves.left.and.right") }
                                .glassButton().controlSize(.large)
                        }
                        if let cid = page.channelId {
                            // Subscribe: bright, solid call to action. Subscribed: quiet
                            // glass with a checkmark (tap to unsubscribe).
                            let isSub = subscribed ?? page.isSubscribed
                            let toggle = { toggleSubscribed(cid, isSub) }
                            if isSub {
                                Button(action: toggle) {
                                    Label { Text("Subscribed") + Text(page.subscribers.map { "  \($0)" } ?? "").foregroundColor(.secondary) }
                                          icon: { Image(systemName: "checkmark") }
                                }
                                .glassButton().controlSize(.large)
                                .help("Unsubscribe")
                            } else {
                                Button(action: toggle) {
                                    Label { Text("Subscribe") + Text(page.subscribers.map { "  \($0)" } ?? "").foregroundColor(.black.opacity(0.55)) }
                                          icon: { Image(systemName: "plus") }
                                }
                                .buttonStyle(SolidPillStyle())
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            // Anchored to the photo's bottom edge (no page-level insets here).
            .padding(.horizontal, 32)
            .padding(.bottom, 28)
        }
        .frame(height: 380)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
