import SwiftUI

// MARK: - Context menu shared by every item

struct ItemMenu: View {
    let item: MediaItem
    var playlistContext: (playlistId: String, editable: Bool)? = nil
    var onRemoved: (() -> Void)? = nil
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }

    var body: some View {
        Button { player.play(item) } label: { Label("Play", systemImage: "play") }
        if item.kind.isCollection || item.kind == .artist {
            Button { player.play(item, shuffle: true) } label: { Label("Shuffle", systemImage: "shuffle") }
        }
        Button { player.playNext(item) } label: { Label("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") }
            .disabled(item.kind == .artist)
        Button { player.addToQueue(item) } label: { Label("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward") }
            .disabled(item.kind == .artist)
        Button { player.startRadio(item) } label: { Label("Start Radio", systemImage: "dot.radiowaves.left.and.right") }
        Divider()
        if let vid = item.videoId {
            if LikeStore.shared.liked.contains(vid) {
                Button { player.setLike(.indifferent, for: vid); model.flash("Removed from Liked Music") } label: { Label("Remove Like", systemImage: "hand.thumbsup.fill") }
            } else {
                Button { player.setLike(.like, for: vid); model.flash("Added to Liked Music") } label: { Label("Like", systemImage: "hand.thumbsup") }
            }
            Menu {
                Button("New Playlist…") { model.newPlaylistFor = [vid] }
                Divider()
                ForEach(model.playlists) { pl in Button(pl.title) { model.addToPlaylist(pl, videoIds: [vid]) } }
            } label: { Label("Add to Playlist", systemImage: "text.badge.plus") }
            if let ctx = playlistContext, ctx.editable, let set = item.setVideoId {
                Button(role: .destructive) {
                    Task {
                        do {
                            try await InnerTube.shared.removeFromPlaylist(playlistId: ctx.playlistId, videoId: vid, setVideoId: set)
                            onRemoved?()
                        } catch { model.flash("Couldn't remove it. \(error.localizedDescription)") }
                    }
                } label: { Label("Remove from Playlist", systemImage: "minus.circle") }
            }
        }
        if let album = item.album, album.browseId != nil {
            Button { model.openAlbum(album) } label: { Label("Go to Album", systemImage: "square.stack") }
        }
        if let artist = item.artists.first(where: { $0.browseId != nil }) {
            Button { model.openArtist(artist) } label: { Label("Go to Artist", systemImage: "music.mic") }
        }
        if item.kind.isCollection || item.kind == .artist {
            Button { model.open(item) } label: { Label("Open", systemImage: "arrow.up.forward.square") }
        }
        Divider()
        let dial = SpeedDialStore.shared
        Button { dial.toggle(item); model.flash(dial.contains(item) ? "Added to Speed Dial" : "Removed from Speed Dial") } label: {
            Label(dial.contains(item) ? "Remove from Speed Dial" : "Add to Speed Dial", systemImage: "square.grid.3x3.topleft.filled")
        }
        if item.kind != .song && item.kind != .video && item.kind != .episode {
            let sb = SidebarStore.shared
            if sb.isPinned(item) {
                Button { sb.unpin(item.id) } label: { Label("Unpin from Sidebar", systemImage: "pin.slash") }
            } else {
                Button { sb.pin(item); model.flash("Pinned to Sidebar") } label: { Label("Pin to Sidebar", systemImage: "pin") }
            }
        }
        Divider()
        Button { model.copyLink(item.shareURL) } label: { Label("Copy Link", systemImage: "link") }
        if let url = item.shareURL {
            ShareLink(item: url) { Label("Share…", systemImage: "square.and.arrow.up") }
        }
    }
}

// MARK: - Card (album / playlist / artist / video tile)

struct CardView: View {
    let item: MediaItem
    var width: CGFloat = 180
    @State private var hover = false
    private var player: PlayerController { .shared }
    private var model: AppModel { .shared }

    private var isRound: Bool { item.kind == .artist }
    private var aspect: CGFloat { item.kind == .video ? 16 / 9 : 1 }
    /// Title (13 pt, one line) + 2 pt + subtitle (12 pt, up to two lines).
    static let textHeight: CGFloat = 50

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .bottomTrailing) {
                Artwork(url: item.thumbnail, cornerRadius: isRound ? width / 2 : 12, aspect: aspect,
                        symbol: isRound ? "person.fill" : "music.note", size: width)
                    .frame(width: width)
                    // Hover reads at a glance: the cover lifts and brightens a touch.
                    .brightness(hover ? 0.05 : 0)
                    .shadow(color: .black.opacity(hover ? 0.35 : 0), radius: 12, y: 6)
                    .scaleEffect(hover ? 1.03 : 1)
                if hover && item.kind != .artist {
                    Button { player.play(item) } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Color.accentColor, in: Circle())
                            .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            VStack(alignment: isRound ? .center : .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    if item.isExplicit { ExplicitBadge() }
                }
                if !item.subtitle.isEmpty {
                    Text(item.subtitle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .frame(width: width, alignment: isRound ? .center : .leading)
        }
        // A fixed size (cover + room for a title and a two-line subtitle), so a
        // carousel never has to measure its cards — on every frame of a window resize
        // or while scrolling that measuring was the main cost.
        .frame(width: width, height: width / aspect + 6 + Self.textHeight, alignment: .top)
        .contentShape(Rectangle())
        .onHover { h in
            // Ignore hover changes caused by content scrolling under a still pointer.
            // When it leaves while scrolling, drop it instantly (no spring animations
            // started mid-scroll); a real pointer move animates as before.
            if ScrollActivity.isScrolling {
                if h { return }
                if hover { hover = false }
                return
            }
            withAnimation(.spring(duration: 0.25, bounce: 0)) { hover = h }
        }
        .onTapGesture { model.open(item) }
        .contextMenu { ItemMenu(item: item) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([item.title, item.subtitle].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.open(item) }
    }
}

struct ExplicitBadge: View {
    var body: some View {
        Text("E")
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.background)
            .frame(width: 11, height: 11)
            .background(.secondary, in: RoundedRectangle(cornerRadius: 2))
    }
}

// MARK: - Animated "now playing" bars

/// "Now playing" bars, animated by Core Animation (no per-frame app work).
struct PlayingBars: NSViewRepresentable {
    var animating: Bool

    final class BarsView: NSView {
        let bars = (0..<3).map { _ in CALayer() }
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            bars.forEach { $0.anchorPoint = CGPoint(x: 0.5, y: 0); $0.cornerRadius = 1; layer?.addSublayer($0) }
        }
        required init?(coder: NSCoder) { fatalError() }
        override var intrinsicContentSize: NSSize { NSSize(width: 12, height: 12) }
        override var isFlipped: Bool { false }
        func update(color: CGColor, animating: Bool) {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            for (i, b) in bars.enumerated() {
                b.backgroundColor = color
                b.bounds = CGRect(x: 0, y: 0, width: 2.5, height: 4)
                b.position = CGPoint(x: 1.25 + CGFloat(i) * 4, y: 0)
                if animating {
                    if b.animation(forKey: "h") == nil {
                        let a = CABasicAnimation(keyPath: "bounds.size.height")
                        a.fromValue = 3; a.toValue = 12
                        a.duration = 0.32 + Double(i) * 0.11
                        a.autoreverses = true; a.repeatCount = .infinity
                        a.timeOffset = Double(i) * 0.13
                        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                        b.add(a, forKey: "h")
                    }
                } else {
                    b.removeAnimation(forKey: "h")
                }
            }
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> BarsView { BarsView() }
    func updateNSView(_ v: BarsView, context: Context) {
        v.update(color: NSColor(Prefs.shared.accentColor).cgColor, animating: animating)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: BarsView, context: Context) -> CGSize? { CGSize(width: 12, height: 12) }
}

// MARK: - Loading / error states

/// A still outline of a page (a shelf, then rows) shown while it loads, so the
/// layout doesn't jump from a lone spinner. Appears after a beat so quick loads don't flash.
struct LoadingView: View {
    /// Off when the parent already pads the page (title + LoadingView inside `.pagePadding()`).
    var inset = true
    @State private var shown = false
    var body: some View {
        let block = Color.primary.opacity(0.06)
        VStack(alignment: .leading, spacing: 14) {
            RoundedRectangle(cornerRadius: 5).fill(block).frame(width: 180, height: 18)
            HStack(spacing: 16) {
                ForEach(0..<5, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(block).aspectRatio(1, contentMode: .fit)
                        RoundedRectangle(cornerRadius: 4).fill(block).frame(height: 11).padding(.trailing, 30)
                    }
                }
            }
            .padding(.bottom, 18)
            RoundedRectangle(cornerRadius: 5).fill(block).frame(width: 140, height: 18)
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 6).fill(block).frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 4).fill(block).frame(width: 220, height: 11)
                        RoundedRectangle(cornerRadius: 4).fill(block).frame(width: 140, height: 10)
                    }
                    Spacer()
                }
            }
        }
        .padding(.horizontal, inset ? 28 : 0).padding(.top, inset ? PageInsets.top : 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(shown ? 1 : 0)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.2)) { shown = true }
        }
        .accessibilityLabel("Loading")
    }
}

struct ErrorView: View {
    let message: String
    let retry: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label("Couldn't Load", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Try Again", action: retry).buttonStyle(.borderedProminent)
        }
        .padding(60)
    }
}

/// Generic async page loader with retry.
/// The last pages you opened, so opening one again shows it at once while a fresh copy loads.
@MainActor
enum KeptPages {
    private static var pages: [(id: String, page: Any)] = []
    /// Signed in or not, the same page can differ.
    private static func key(_ id: String) -> String { "\(AppModel.shared.signedIn == true)|\(id)" }
    static func find<T>(_ id: String) -> T? { pages.first { $0.id == key(id) }?.page as? T }
    static func keep(_ id: String, _ page: Any) {
        pages.removeAll { $0.id == key(id) }
        pages.append((key(id), page))
        if pages.count > 20 { pages.removeFirst() }
    }
}

struct AsyncPage<T, Content: View>: View {
    let id: String
    let load: () async throws -> T
    @ViewBuilder let content: (T, @escaping () -> Void) -> Content
    @State private var value: T?
    @State private var error: String?
    @State private var reloadToken = 0

    var body: some View {
        Group {
            if let value { content(value, { reloadToken += 1 }) }
            else if let error { ErrorView(message: error) { self.error = nil; reloadToken += 1 } }
            else { LoadingView() }
        }
        .task(id: "\(id)#\(reloadToken)") {
            if value == nil { value = KeptPages.find(id) }
            do { let v = try await load(); value = v; error = nil; KeptPages.keep(id, v) }
            catch is CancellationError {}
            catch { if value == nil { self.error = error.localizedDescription } }
        }
    }
}

/// Quiet text action (e.g. "See All"): secondary text that brightens, with a
/// soft rounded highlight and sheen on hover.
struct TextLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { LinkBody(configuration: configuration) }
    private struct LinkBody: View {
        let configuration: ButtonStyleConfiguration
        @State private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(hover ? .primary : .secondary)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(configuration.isPressed ? 0.2 : (hover ? 0.12 : 0))))
                .cursorSheen(RoundedRectangle(cornerRadius: 8, style: .continuous), strength: 0.14)
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .animation(.easeOut(duration: 0.15), value: hover)
                .onHover { hover = $0 }
        }
    }
}
