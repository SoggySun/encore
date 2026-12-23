// An artist: header, top songs, albums, videos.

import SwiftUI

// MARK: - Artist

struct ArtistView: View {
    let browseId: String
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    @State private var subscribed: Bool?

    var body: some View {
        AsyncPage(id: browseId, load: { try await InnerTube.shared.artist(browseId) }) { page, _ in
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
                            let toggle = {
                                withAnimation(.easeInOut(duration: 0.2)) { subscribed = !isSub }
                                Task {
                                    do {
                                        try await InnerTube.shared.subscribe(channelId: cid, !isSub)
                                        model.flash(isSub ? "Unsubscribed" : "Subscribed")
                                    } catch {
                                        subscribed = isSub
                                        model.flash("Couldn't change your subscription. \(error.localizedDescription)")
                                    }
                                }
                            }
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
