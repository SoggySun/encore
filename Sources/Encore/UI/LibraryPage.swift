// The Library pages: playlists, songs, albums, artists, history.

import SwiftUI

// MARK: - Library

struct LibraryView: View {
    let section: InnerTube.LibrarySection
    private var player: PlayerController { .shared }
    /// Items after the first part, loaded in the background.
    @State private var extra: [MediaItem] = []

    var body: some View {
        if section == .uploads { UploadsView() } else { libraryPage }
    }

    private var libraryPage: some View {
        AsyncPage(id: section.rawValue, load: { try await InnerTube.shared.library(section) }) { page, _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(section.rawValue).font(.system(size: 30, weight: .bold))
                    let items = (page.shelves.flatMap(\.items) + extra).filter { $0.browseId != nil || $0.videoId != nil }
                    if items.isEmpty {
                        ContentUnavailableView("Nothing Here Yet", systemImage: section.symbol,
                                               description: Text("Items you add to your YouTube Music library appear here."))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                    } else if section == .history {
                        ForEach(page.shelves) { shelf in
                            Text(shelf.title).font(.system(size: 17, weight: .semibold)).padding(.top, 8)
                            trackList(shelf.items)
                        }
                    } else if items.allSatisfy({ $0.videoId != nil }) {
                        HStack {
                            Button { player.play(tracks: items.compactMap(\.track)) } label: { Label("Play", systemImage: "play.fill") }
                                .glassButton(prominent: true)
                            Button { player.play(tracks: items.compactMap(\.track), shuffle: true) } label: { Label("Shuffle", systemImage: "shuffle") }
                                .glassButton()
                        }
                        trackList(items)
                    } else if section == .artists || section == .subscriptions {
                        LazyVStack(spacing: 0) { ForEach(items) { CollectionRow(item: $0) } }
                    } else {
                        CardGrid(items: items)
                    }
                }
                // Full width, so the title stays on the left (like every other page)
                // even when the page is empty.
                .frame(maxWidth: .infinity, alignment: .leading)
                .pagePadding()
            }
            .task(id: page.continuation) { await loadRest(from: page.continuation) }
        }
    }

    private func loadRest(from first: String?) async {
        extra = []
        var token = first
        while let t = token, extra.count < 5000, !Task.isCancelled {
            guard let (more, next) = try? await InnerTube.shared.collectionContinuation(t), !more.isEmpty else { break }
            extra += more
            token = next == t ? nil : next
        }
    }

    private func trackList(_ items: [MediaItem]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(items) { item in
                TrackRow(item: item, showAlbum: true) {
                    let list = items.compactMap(\.track)
                    player.play(tracks: list, startAt: list.firstIndex { $0.videoId == item.videoId } ?? 0)
                }
            }
        }
    }
}
