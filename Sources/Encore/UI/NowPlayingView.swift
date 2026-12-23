import SwiftUI
import AppKit
import Combine

struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var model: AppModel
    @StateObject private var lyrics = LyricsService.shared
    @ObservedObject private var prefs = Prefs.shared
    /// How far Now Playing is being dragged down (it follows the pointer, then closes or springs back).
    @State private var dragY: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The Artwork view: just the cover, big, where the lyrics (or Up Next) would be.
    /// The Lyrics view is the cover beside the lyrics, or beside Up Next for a song
    /// without lyrics. Switched at the top of Now Playing (and in Settings › Lyrics).
    private var artworkOnly: Bool { prefs.nowPlayingLayout == .artwork }
    /// The artwork view moves gently (unless turned off, or Reduce Motion is on).
    private var artworkMoves: Bool { artworkOnly && prefs.artworkMotion && !reduceMotion }

    var body: some View {
        ZStack {
            if player.videoMode {
                // The video surface lives underneath (always mounted in ContentView);
                // keep this layer transparent apart from the controls.
                Color.clear
            } else {
                AmbientBackground(artwork: player.current?.largeArtwork, dim: 0.3, parallax: 1.5,
                                  energy: artworkMoves ? 1.7 : 1)
                content
            }
            VStack { topBar; Spacer() }
        }
        .environment(\.colorScheme, .dark)
        .offset(y: dragY)
        .gesture(DragGesture(minimumDistance: 20).onChanged { v in
            guard prefs.swipeGestures, v.translation.height > abs(v.translation.width) else { return }
            dragY = max(0, v.translation.height)
        }.onEnded { v in
            let close = prefs.swipeGestures && (v.translation.height > 140 || v.predictedEndTranslation.height > 320)
            withAnimation(.spring(duration: 0.3)) {
                if close { model.showNowPlaying = false }
                dragY = 0
            }
        })
        .onAppear { reloadLyrics() }
        .onChange(of: player.current?.videoId) { reloadLyrics() }
        .onChange(of: player.lyricsBrowseId) { reloadLyrics() }
    }

    private func reloadLyrics() { lyrics.load(for: player.current, ytLyricsBrowseId: player.lyricsBrowseId) }

    private var topBar: some View {
        HStack {
            Button { withAnimation(.spring(duration: 0.3)) { model.showNowPlaying = false } } label: {
                Image(systemName: "chevron.down")
            }
            // The button is the whole glass circle, so its hover fill covers it.
            .buttonStyle(BarIconStyle(size: 14, diameter: 36))
            .glassPanel(18)
            .hoverTip("Close", edge: .bottom)
            .padding(.leading, 76)  // clear of the window buttons
            Spacer()
            NowPlayingPill(layout: $prefs.nowPlayingLayout, showLayout: !player.videoMode,
                           queueOpen: model.showQueue,
                           toggleQueue: { withAnimation(Motion.panel) { model.showQueue.toggle() } },
                           item: currentItem)
        }
        // Song / Video stays in the middle of the window, whatever sits either side.
        .overlay {
            PillPicker(selection: Binding(get: { player.videoMode }, set: { player.setVideoMode($0) }),
                       options: [(false, "Song", "music.note"), (true, "Video", "play.rectangle")], onGlass: true)
                .glassPanel(18)
        }
        .padding(.horizontal, 20)
        // Row centre at half the top-bar height, level with the window buttons.
        .frame(height: ContentView.topBarHeight)
        .background(WindowDragArea())
    }

    private var currentItem: MediaItem? {
        guard let t = player.current else { return nil }
        return MediaItem(id: t.videoId, kind: .song, title: t.title, thumbnail: t.thumbnail, videoId: t.videoId,
                         artists: t.artists, album: t.album, duration: t.duration)
    }

    private var content: some View {
        GeometryReader { g in
            let wide = g.size.width > 880 && !artworkOnly
            if wide {
                HStack(spacing: 64) {
                    artworkColumn(maxSide: min(g.size.width * 0.34, g.size.height - 285))
                        .frame(maxWidth: g.size.width * 0.38)
                    LyricsPane(state: lyrics.state)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
                .padding(.horizontal, 70)
                .padding(.top, 60)
                .padding(.bottom, PlayerBar.height + 24)
            } else if !artworkOnly {
                // Narrow window: compact song header on top, lyrics below.
                VStack(alignment: .leading, spacing: 18) {
                    if let t = player.current {
                        HStack(spacing: 14) {
                            Artwork(url: t.largeArtwork, cornerRadius: 10, size: 72)
                                .frame(width: 72, height: 72)
                                .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(t.title).font(.system(size: 18, weight: .bold)).lineLimit(2)
                                ArtistLinks(artists: t.artists).font(.system(size: 14)).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(.white)
                    }
                    LyricsPane(state: lyrics.state)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 36)
                .padding(.top, 64)
                .padding(.bottom, PlayerBar.height + 24)
            } else {
                HStack {
                    Spacer(minLength: 0)
                    artworkColumn(maxSide: min(g.size.width * 0.42, (g.size.height - 320) * 0.86, 520))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 40)
                .padding(.top, 60)
                .padding(.bottom, PlayerBar.height + 24)
            }
        }
    }

    private func artworkColumn(maxSide: CGFloat) -> some View {
        let side = max(maxSide, 200)
        return VStack(alignment: .leading, spacing: 22) {
            Spacer(minLength: 0)
            TiltingArtwork(url: player.current?.largeArtwork, side: side, breathing: artworkMoves && player.isPlaying)
                .scaleEffect(player.isPlaying ? 1 : 0.92)
                .animation(.spring(duration: 0.6, bounce: 0), value: player.isPlaying)
            if let t = player.current {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(t.title).font(.system(size: 28, weight: .bold)).lineLimit(2)
                        if t.isExplicit { ExplicitBadge() }
                    }
                    ArtistLinks(artists: t.artists).font(.system(size: 20, weight: .medium)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                    if let a = t.album {
                        Text(a.name).font(.system(size: 15)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                            .underlineOnHover().onTapGesture { model.openAlbum(a) }
                    }
                }
                .frame(width: side, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
    }
}

// MARK: - Video surface

/// Hosts the player web view inside the main window for its whole lifetime,
/// so switching to Video never moves it (moving it could pause playback).
struct VideoHost: NSViewRepresentable {
    final class Container: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }   // never steal clicks
    }
    func makeNSView(context: Context) -> NSView {
        let v = Container()
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.black.cgColor
        DispatchQueue.main.async { WebHost.shared.adopt(into: v) }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
    static func dismantleNSView(_ nsView: NSView, coordinator: ()) {
        DispatchQueue.main.async { WebHost.shared.park() }
    }
}

/// Shown where lyrics would be when a song has none: what's playing next.
struct UpNextPanel: View {
    @EnvironmentObject var player: PlayerController
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("Up Next").font(.system(size: 26, weight: .bold))
                Spacer()
                Text("No lyrics for this song").font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.45))
            }
            if player.upNext.isEmpty {
                Text(player.autoplay ? "Similar music will play next." : "Nothing queued.")
                    .font(.system(size: 14)).foregroundStyle(.white.opacity(0.55))
            }
            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(Array(player.upNext.prefix(12))) { t in
                        UpNextRow(track: t)
                    }
                }
            }
        }
        .padding(.top, 40)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct UpNextRow: View {
    let track: Track
    @State private var hover = false
    var body: some View {
        HStack(spacing: 14) {
            Artwork(url: track.thumbnail, cornerRadius: 8, size: 52).frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text(track.artistLine).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            }
            Spacer()
            if let d = track.duration { Text(formatTime(d)).font(.system(size: 12).monospacedDigit()).foregroundStyle(.white.opacity(0.5)) }
            Image(systemName: "play.fill").font(.system(size: 12)).opacity(hover ? 1 : 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(hover ? 0.1 : 0)))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { PlayerController.shared.jump(to: track) }
    }
}

/// Now Playing's top-right controls as one glass capsule: Lyrics · Artwork, then
/// Queue · More. Every highlight is a capsule 2 pt inside the glass, the same as the
/// Song / Video switch, so the fills follow the shape exactly.
private struct NowPlayingPill: View {
    @Binding var layout: Prefs.NowPlayingLayout
    let showLayout: Bool
    let queueOpen: Bool
    let toggleQueue: () -> Void
    let item: MediaItem?
    @Namespace private var ns
    @State private var hovered: String?

    private static let itemSize = CGSize(width: 42, height: 32)

    var body: some View {
        HStack(spacing: 0) {
            if showLayout {
                segment("lyrics", "Lyrics", "quote.bubble", on: layout == .lyrics) {
                    withAnimation(.spring(duration: 0.32, bounce: 0)) { layout = .lyrics }
                }
                segment("artwork", "Artwork", "photo", on: layout == .artwork) {
                    withAnimation(.spring(duration: 0.32, bounce: 0)) { layout = .artwork }
                }
                Rectangle().fill(Color.primary.opacity(0.16)).frame(width: 1, height: 16).padding(.horizontal, 3)
            }
            segment("queue", "Queue", "list.bullet", on: queueOpen, slides: false, action: toggleQueue)
            Menu {
                if let item { ItemMenu(item: item) }
            } label: {
                icon("ellipsis", on: false, id: "more")
            }
            .menuStyle(.button).menuIndicator(.hidden)
            .buttonStyle(PillSegmentStyle())
            .hoverTip("More", edge: .bottom)
        }
        .padding(2)
        .fixedSize()
        .glassPanel(18)
        .animation(.easeOut(duration: 0.2), value: showLayout)
    }

    private func segment(_ id: String, _ title: String, _ symbol: String, on: Bool, slides: Bool = true,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) { icon(symbol, on: on, id: id, slides: slides) }
            .buttonStyle(PillSegmentStyle())
            .accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
            .hoverTip(title, edge: .bottom)
    }

    private func icon(_ symbol: String, on: Bool, id: String, slides: Bool = true) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .symbolVariant(on ? .fill : .none)
            .foregroundStyle(on ? Color.primary : Color.primary.opacity(0.78))
            .frame(width: Self.itemSize.width, height: Self.itemSize.height)
            .background {
                if on {
                    // Lyrics / Artwork share one sliding highlight; Queue has its own.
                    if slides {
                        Capsule().fill(Color.primary.opacity(0.18))
                            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                            .matchedGeometryEffect(id: "layout", in: ns)
                    } else {
                        Capsule().fill(Color.primary.opacity(0.18))
                    }
                } else if hovered == id {
                    Capsule().fill(Color.primary.opacity(0.08))
                }
            }
            .contentShape(Capsule())
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { if h { hovered = id } else if hovered == id { hovered = nil } } }
    }
}

private struct PillSegmentStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}
