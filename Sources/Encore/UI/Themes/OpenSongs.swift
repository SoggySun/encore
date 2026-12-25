// The songs of an album or playlist that stands open on a page, such as Accordion's open card.

import SwiftUI

/// Asks YouTube Music for them once, when the card opens, and keeps them until Encore quits.
@MainActor
final class OpenSongs: ObservableObject {
    static let shared = OpenSongs()
    @Published private(set) var lists: [String: [MediaItem]] = [:]
    private var asked = Set<String>()
    /// Long playlists come in parts: these have more songs than the ones here.
    private var longer = Set<String>()

    func songs(of item: MediaItem?) -> [MediaItem] { item?.browseId.flatMap { lists[$0] } ?? [] }

    /// "All 12 songs"
    func words(for item: MediaItem?) -> String {
        let n = songs(of: item).count
        return n < 2 || longer.contains(item?.browseId ?? "") ? "All songs" : "All \(n) songs"
    }

    func load(_ item: MediaItem?) async {
        guard let item, item.kind.isCollection, let id = item.browseId, lists[id] == nil, asked.insert(id).inserted else { return }
        // Without an answer the card stays as it is, and asks again the next time it opens.
        guard let page = try? await InnerTube.shared.collection(id) else { asked.remove(id); return }
        if page.continuation != nil { longer.insert(id) }
        // An album's songs have no cover of their own.
        lists[id] = page.tracks.map { var t = $0; t.thumbnail = t.thumbnail ?? item.thumbnail; return t }
    }

    #if DEBUG
    /// Sample songs, for the pictures of `-snapshot`.
    func sample(_ songs: [MediaItem], of id: String) { lists[id] = songs }
    #endif
}
