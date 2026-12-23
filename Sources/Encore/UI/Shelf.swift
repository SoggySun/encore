// A titled row of cards you scroll sideways, and the grids of cards.

import SwiftUI

// MARK: - Shelves

struct ShelfView: View {
    let shelf: Shelf
    var hideable = false
    @State private var headerHover = false
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }
    /// Only changes when an arrow is clicked (never while scrolling), so swiping a
    /// carousel doesn't re-render the shelf every frame.
    @State private var pageIndex = 0
    @State private var scrollRequest: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            switch shelf.style {
            case .cards: cards
            case .quickPicks: quickPicks
            case .list: list
            case .moods: moods
            }
        }
    }

    private var header: some View {
        headerContent
            .contentShape(Rectangle())
            .onHover { h in withAnimation(.easeOut(duration: 0.15)) { headerHover = h } }
            .contextMenu {
                if hideable && !shelf.title.isEmpty {
                    Button("Hide “\(shelf.title)” from Home") { Prefs.shared.hideHomeSection(shelf.title) }
                }
            }
    }

    private var headerContent: some View {
        HStack(alignment: .center) {
            if let thumb = shelf.thumbnail {
                Artwork(url: thumb, cornerRadius: 20, aspect: 1, size: 40).frame(width: 40, height: 40)
            }
            VStack(alignment: .leading, spacing: 1) {
                if let s = shelf.strapline { Text(s).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary) }
                if !shelf.title.isEmpty {
                    Text(shelf.title).font(.system(size: 22, weight: .bold)).lineLimit(1)
                }
            }
            Spacer()
            HStack(spacing: 2) {
                if hideable && !shelf.title.isEmpty {
                    Button { withAnimation(.easeInOut(duration: 0.3)) { Prefs.shared.hideHomeSection(shelf.title) } } label: {
                        Image(systemName: "eye.slash")
                    }
                    .buttonStyle(BarIconStyle(size: 12))
                    .hoverTip("Hide section")
                    .opacity(headerHover ? 1 : 0)
                }
                if let more = shelf.moreBrowseId {
                    Button { model.push(more.hasPrefix("VL") || more.hasPrefix("MPRE") ? .collection(more) : .browse(more, shelf.moreParams, shelf.title)) } label: {
                        HStack(spacing: 3) { Text("See All"); Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)) }
                    }
                    .buttonStyle(TextLinkStyle())
                }
                if shelf.style == .cards || shelf.style == .quickPicks {
                    Button { page(-1) } label: { Image(systemName: "chevron.left") }.hoverTip("Previous")
                    Button { page(1) } label: { Image(systemName: "chevron.right") }.hoverTip("Next")
                }
            }
            .buttonStyle(BarIconStyle(size: 12))
            .pinnedToTrailingEdge()
        }
    }

    private func page(_ dir: Int) {
        let step = shelf.style == .quickPicks ? 1 : 4
        let maxIndex = shelf.style == .quickPicks ? max(0, (shelf.items.count - 1) / 4) : max(0, shelf.items.count - 1)
        pageIndex = min(max(0, pageIndex + dir * step), maxIndex)
        scrollRequest = pageIndex
    }

    private var cards: some View {
        CarouselLayout(key: [shelf.items.count, Int(Prefs.shared.cardWidth)]) { ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                // Not lazy: a shelf holds 10–25 cards, built ahead of time by the feed.
                // A lazy stack only creates the cards visible at layout time, which left
                // empty space on the right while the page slid after hiding the sidebar
                // (and building cards mid-scroll measured slower).
                HStack(alignment: .top, spacing: 18) {
                    ForEach(Array(shelf.items.enumerated()), id: \.element.id) { i, item in
                        CardView(item: item, width: item.kind == .video ? Prefs.shared.cardWidth * 1.66 : Prefs.shared.cardWidth).id(i)
                    }
                }
                .padding(.vertical, 4)
                .environment(\.pageSlide, nil)
            }
            // Scroll edge-to-edge inside the panel; cards start aligned with the page text.
            .contentMargins(.horizontal, 28, for: .scrollContent)
            .padding(.horizontal, -28)
            .onChange(of: scrollRequest) {
                guard let r = scrollRequest else { return }
                withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3)) { proxy.scrollTo(r, anchor: .leading) }
                scrollRequest = nil
            }
        } }
    }

    private var quickPicks: some View {
        let columns = stride(from: 0, to: shelf.items.count, by: 4).map { Array(shelf.items[$0..<min($0 + 4, shelf.items.count)]) }
        return CarouselLayout(key: shelf.items.count) { ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Array(columns.enumerated()), id: \.offset) { ci, col in
                        VStack(spacing: 2) {
                            ForEach(col) { item in
                                TrackRow(item: item, showAlbum: false) { player.play(item) }
                                    .frame(width: 380)
                            }
                        }
                        .id(ci)
                    }
                }
                .environment(\.pageSlide, nil)
            }
            .contentMargins(.horizontal, 28, for: .scrollContent)
            .padding(.horizontal, -28)
            .onChange(of: scrollRequest) {
                guard let r = scrollRequest else { return }
                withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3)) { proxy.scrollTo(r, anchor: .leading) }
                scrollRequest = nil
            }
        } }
    }

    private var list: some View {
        let tracks = shelf.items
        return VStack(spacing: 0) {
            ForEach(Array(tracks.prefix(8).enumerated()), id: \.element.id) { i, item in
                if item.videoId != nil {
                    TrackRow(item: item) {
                        let playable = tracks.compactMap(\.track)
                        let idx = playable.firstIndex { $0.videoId == item.videoId } ?? 0
                        player.play(tracks: playable, startAt: idx)
                    }
                } else {
                    CollectionRow(item: item)
                }
            }
        }
    }

    private var moods: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
            // Fewer choices to scan; See All has the rest.
            ForEach(shelf.moreBrowseId == nil ? shelf.items : Array(shelf.items.prefix(15))) { item in MoodTile(item: item) }
        }
    }
}

/// Row for albums / artists / playlists in list-style search results.
struct CollectionRow: View {
    let item: MediaItem
    private var model: AppModel { .shared }
    @State private var hover = false
    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: item.thumbnail, cornerRadius: item.kind == .artist ? 20 : 6, aspect: 1,
                    symbol: item.kind == .artist ? "person.fill" : "music.note", size: 40)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.system(size: 13)).lineLimit(1)
                Text(item.subtitle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6).fill(hover ? Color.primary.opacity(0.06) : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { model.open(item) }
        .contextMenu { ItemMenu(item: item) }
    }
}

struct MoodTile: View {
    let item: MediaItem
    private var model: AppModel { .shared }
    @State private var hover = false
    var color: Color {
        guard let c = item.tileColor else { return .accentColor }
        return Color(red: Double((c >> 16) & 0xFF) / 255, green: Double((c >> 8) & 0xFF) / 255, blue: Double(c & 0xFF) / 255)
    }
    var body: some View {
        // YouTube's colour for the mood as a muted wash over the whole tile.
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .background(shape.fill(Color.primary.opacity(0.05)))
            .background(shape.fill(color.opacity(hover ? 0.26 : 0.14)))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5))
            .contentShape(shape)
            .animation(.easeOut(duration: 0.15), value: hover)
        .contextMenu { ItemMenu(item: item) }
        .onHover { hover = $0 }
        .onTapGesture { model.open(item) }
    }
}

// MARK: - Carousel layout

/// Wraps a horizontal carousel. Its height never depends on the width it's offered
/// (cards and columns have fixed widths), so it's measured once per `key` and reused
/// for every width: re-measuring sized every card in every carousel on each layout of
/// a window resize, snap or sidebar slide, which was most of each of those frames.
struct CarouselLayout: Layout {
    /// Anything that changes the carousel's height (items, card size).
    var key: AnyHashable

    /// One size per height asked for: a layout pass asks with several (nil, ∞, exact).
    struct Cache { var key: AnyHashable?; var sizes: [CGFloat: CGSize] = [:] }
    func makeCache(subviews: Subviews) -> Cache { Cache() }
    /// SwiftUI calls this whenever the shelf re-renders; keep the sizes (`key` decides).
    func updateCache(_ cache: inout Cache, subviews: Subviews) {}

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard let child = subviews.first else { return .zero }
        if cache.key != key { cache = Cache(key: key) }
        let h = proposal.height ?? -1
        let size = cache.sizes[h] ?? child.sizeThatFits(proposal)
        cache.sizes[h] = size
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

// MARK: - Left-packed grids

/// Items in rows of fixed-width columns, packed from the left so the first column
/// lines up with the page title, with as many columns as fit. (An adaptive grid centres
/// its columns and splits the leftover space between both sides.)
struct LeadingGrid<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    var columnWidth: CGFloat
    var spacing: CGFloat = 20
    var rowSpacing: CGFloat = 26
    @ViewBuilder let cell: (Item) -> Cell
    @State private var width: CGFloat = 0

    var body: some View {
        let columns = max(1, Int((width + spacing) / (columnWidth + spacing)))
        let gridWidth = CGFloat(columns) * columnWidth + CGFloat(columns - 1) * spacing
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(columnWidth), spacing: spacing, alignment: .top), count: columns),
                  alignment: .leading, spacing: rowSpacing) {
            ForEach(items) { cell($0) }
        }
        // Exactly as wide as its columns (so none of the leftover space ends up on the
        // left), inside a frame that takes whatever width is offered and never asks for
        // more (minWidth 0), so the grid can't widen the page.
        .frame(width: gridWidth, alignment: .leading)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .background(GeometryReader { g in
            Color.clear
                .onAppear { width = g.size.width }
                .onChange(of: g.size.width) { _, w in width = w }
        })
    }
}

/// Album / playlist / artist cards in a left-packed grid.
struct CardGrid: View {
    let items: [MediaItem]
    var cardWidth: CGFloat = 170
    var body: some View {
        LeadingGrid(items: items, columnWidth: cardWidth) { CardView(item: $0, width: cardWidth) }
    }
}
