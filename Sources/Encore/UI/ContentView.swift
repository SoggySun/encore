import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var model: AppModel
    @ObservedObject private var sidebarState = SidebarState.shared
    @ObservedObject private var search = SearchController.shared
    @Environment(\.openWindow) private var openWindow
    @State private var sidebarWidth: CGFloat = Prefs.shared.sidebarWidth

    static let panelGap: CGFloat = 10
    static let topBarHeight: CGFloat = 52

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                AmbientBackground(artwork: player.current?.largeArtwork, dim: 0.46)

                // Pages run the full height of the window and scroll underneath the
                // floating glass top bar and player bar, so the glass shows them through it.
                //
                // Sidebar and queue are always mounted and slide in/out with a GPU-only
                // offset (no re-creation). The page re-lays out with the sidebar.
                DetailPane()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Content fades out softly as it scrolls up under the top bar (no band, no border).
                    .mask {
                        VStack(spacing: 0) {
                            Color.clear.frame(height: Self.topBarHeight - 8)
                            LinearGradient(gradient: .easedFade(.black, opacity: 0...1), startPoint: .top, endPoint: .bottom)
                                .frame(height: 26)
                            Color.black
                        }
                    }
                    // The page takes its new width at once, then slides from its old spot
                    // in step with the sidebar as one GPU transform (no per-frame layout,
                    // which SwiftUI can't do at 120 fps for a page this rich). Controls on
                    // the right edge counter-slide (`pinnedToTrailingEdge`), and carousels
                    // run wide for the duration, so the right side never lags or shows a gap.
                    .padding(.leading, model.sidebarVisible ? sidebarWidth + Self.panelGap : 0)
                    // The queue floats on top as its own rounded panel; the page stays full
                    // width underneath (only the panel's shape covers it).
                    .padding(.horizontal, Self.panelGap)
                    .animation(nil, value: model.sidebarVisible)
                    .environment(\.pageSlide, PageSlide(shown: model.sidebarVisible, distance: sidebarWidth + Self.panelGap))
                    .modifier(PanelNudge(progress: model.sidebarVisible ? 1 : 0,
                                         shown: model.sidebarVisible,
                                         distance: sidebarWidth + Self.panelGap))
                    // VoiceOver skips what's out of sight (here: under Now Playing).
                    .accessibilityHidden(model.showNowPlaying)

                ResizableSidebar()
                    .padding(.top, Self.topBarHeight + 6)
                    .padding(.bottom, PlayerBar.height + Self.panelGap * 2)
                    .padding(.leading, Self.panelGap)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .offset(x: model.sidebarVisible ? 0 : -(sidebarWidth + Self.panelGap * 3))
                    .allowsHitTesting(model.sidebarVisible)
                    .accessibilityHidden(!model.sidebarVisible || model.showNowPlaying)
                    .onPreferenceChange(SidebarWidthKey.self) { w in
                        if abs(w - sidebarWidth) > 0.5 { sidebarWidth = w }
                    }

                // Hugs its content (a short queue gets a short panel), up to the space
                // available. Above Now Playing when that's open.
                QueueView(maxHeight: geo.size.height - (Self.topBarHeight + 6) - (PlayerBar.height + Self.panelGap * 2))
                    .frame(width: 320)
                    .readablePanel(20)
                    .padding(.top, Self.topBarHeight + 6)
                    .padding(.bottom, PlayerBar.height + Self.panelGap * 2)
                    .padding(.trailing, Self.panelGap)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    // Fades rather than slides: moving the queue's native list moves every
                    // row view each frame (AppKit layout per frame); a fade changes no
                    // geometry at all, so it stays smooth.
                    .opacity(model.showQueue ? 1 : 0)
                    .allowsHitTesting(model.showQueue)
                    .accessibilityHidden(!model.showQueue)
                    .zIndex(model.showNowPlaying ? 1.5 : 0.25)

                VStack {
                    TopBar(compact: geo.size.width < 760)
                        .frame(height: Self.topBarHeight)
                        .background(WindowDragArea())
                    Spacer()
                }
                .zIndex(0.3)

                // Video mode: the song's artwork glow behind a 16:9 video with soft
                // corners and a shadow, rather than a black box.
                let showVideo = model.showNowPlaying && player.videoMode
                if showVideo {
                    AmbientBackground(artwork: player.current?.largeArtwork, dim: 0.5, parallax: 0.6)
                        .transition(.opacity.animation(.easeInOut(duration: 0.4)))
                        .allowsHitTesting(false)
                        .zIndex(0.4)
                }
                // Music-video surface: always mounted (so the player never moves).
                VideoHost()
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.55), radius: 40, y: 18)
                    .padding(.horizontal, 48).padding(.top, 70)
                    .padding(.bottom, PlayerBar.height + 40)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(showVideo ? 1 : 0)
                    .scaleEffect(showVideo ? 1 : 0.96)
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.4), value: showVideo)
                    .zIndex(0.5)

                if model.showNowPlaying {
                    NowPlayingView()
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .move(edge: .bottom).combined(with: .opacity).animation(.easeIn(duration: 0.22))))
                        .zIndex(1)
                }

                PlayerBar()
                    .padding(.horizontal, Self.panelGap)
                    .padding(.bottom, Self.panelGap)
                    .zIndex(2)

                if search.visible {
                    // Click anywhere else to dismiss.
                    Color.black.opacity(0.001)
                        .onTapGesture { search.visible = false }
                        .zIndex(4)
                }

                if model.showCommandMenu {
                    Color.black.opacity(0.18)
                        .onTapGesture { model.showCommandMenu = false }
                        .transition(.opacity)
                        .zIndex(4.5)
                    VStack { CommandPalette().padding(.top, 90); Spacer() }
                        .transition(Motion.popover())
                        .zIndex(4.6)
                }

                if let toast = model.toast {
                    HStack(spacing: 14) {
                        Text(toast)
                        if model.toastUndo != nil {
                            Button("Undo") { model.undoToast() }
                                .buttonStyle(.plain).foregroundStyle(Color.accentColor)
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .glassPanel(20)
                    .padding(.bottom, PlayerBar.height + 26)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                            removal: .opacity.animation(.easeIn(duration: 0.15))))
                    .zIndex(3)
                }
            }
            // The suggestions panel hangs off the field's own bounds, resolved in the same
            // layout pass (an anchor), so it's never placed from a stale position.
            .overlayPreferenceValue(SearchFieldAnchorKey.self) { anchor in
                GeometryReader { proxy in
                    ZStack(alignment: .topLeading) {
                        Color.clear
                        if search.visible, let anchor {
                            let field = proxy[anchor]
                            // As wide as the field (never cramped), kept inside the window.
                            let width = min(max(field.width, 340), proxy.size.width - 24)
                            let x = max(12, min(field.minX, proxy.size.width - width - 12))
                            // Stops above the player bar.
                            SearchPanel(maxHeight: max(120, proxy.size.height - field.maxY - 6 - PlayerBar.height - Self.panelGap * 2 - 8))
                                .frame(width: width)
                                .alignmentGuide(.leading) { _ in -x }
                                .alignmentGuide(.top) { _ in -(field.maxY + 6) }
                                .transition(Motion.popover())
                        }
                    }
                }
            }
            .onContinuousHover(coordinateSpace: .local) { phase in
                if case .active(let p) = phase { PointerTracker.shared.update(p, in: geo.size) }
            }
            .onChange(of: geo.size.width < 760, initial: true) { _, narrow in SidebarState.shared.fit(narrow: narrow) }
        }
        .ignoresSafeArea()
        .background(WindowConfigurator())
        // Calm ease rather than a spring: no overshoot, so the page doesn't wobble as it resizes.
        .animation(.easeInOut(duration: 0.3), value: model.sidebarVisible)
        .animation(.easeInOut(duration: 0.3), value: model.showQueue)
        .animation(.spring(duration: 0.35), value: model.toast)
        .onReceive(NotificationCenter.default.publisher(for: .openMiniPlayer)) { _ in MiniPlayer.toggle(openWindow) }
        .onAppear { WindowOpener.open = openWindow }
        .animation(Motion.snappy, value: search.visible)
        .animation(Motion.snappy, value: model.showCommandMenu)
        .sheet(isPresented: $model.showSignIn) { SignInView().appAccent() }
        .sheet(isPresented: $model.editingSidebar) { EditSidebarView().appAccent() }
        .sheet(isPresented: Binding(get: { model.newPlaylistFor != nil }, set: { if !$0 { model.newPlaylistFor = nil } })) {
            NewPlaylistSheet(videoIds: model.newPlaylistFor ?? []).appAccent()
        }
        .overlay {
            // Waits for the launch screen, so it arrives as the next step rather than out of nowhere.
            // (Not while measuring scrolling: the page behind it is what's measured.)
            if model.signedIn == false && !model.showSignIn && !model.launching && !PerfMonitor.enabled { SignInPrompt() }
        }
        .overlay {
            if model.launching { LaunchScreen().transition(.opacity) }
        }
    }
}

// MARK: - Detail area

struct DetailPane: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            NavigationStack(path: $model.path) {
                // Pages are transparent (the artwork background shows through), so a
                // page under a pushed one would show through it. Only the top page is
                // drawn or hit-tested.
                root
                    .id(model.refreshToken)
                    .opacity(model.path.isEmpty ? 1 : 0)
                    .allowsHitTesting(model.path.isEmpty)
                    .navigationDestination(for: Route.self) { route in
                        let top = model.path.last == route
                        page(for: route)
                            .id(model.openedPageToken)
                            .opacity(top ? 1 : 0)
                            .allowsHitTesting(top)
                            .toolbar(.hidden, for: .windowToolbar)
                    }
                    .toolbar(.hidden, for: .windowToolbar)
            }
            .scrollContentBackground(.hidden)
            // Scroll bars appear only while scrolling (thin overlay style), never a boxed track.
            .scrollIndicators(.never)
        }
    }

    @ViewBuilder func page(for route: Route) -> some View {
        switch route {
        case .collection(let id): CollectionView(browseId: id)
        case .artist(let id): ArtistView(browseId: id)
        case .browse(let id, let params, let title): BrowseView(title: title, browseId: id, params: params)
        }
    }

    @ViewBuilder private var root: some View {
        switch model.selection {
        case .home: HomeView().id("home")
        case .explore:
            ShelvesPage(title: "Explore", id: "explore", loader: { _ in try await InnerTube.shared.explore() })
        case .charts:
            ShelvesPage(title: "Charts", id: "charts", loader: { _ in try await InnerTube.shared.charts() })
        case .moods:
            ShelvesPage(title: "Moods & Genres", id: "moods", loader: { _ in try await InnerTube.shared.moodsAndGenres() })
        case .newReleases:
            ShelvesPage(title: "New Releases", id: "new", loader: { _ in try await InnerTube.shared.newReleases() })
        case .search: SearchView(query: model.submittedSearch)
        case .liked: CollectionView(browseId: "VLLM").id("liked")
        case .library(let s): LibraryView(section: s).id(s.rawValue)
        case .playlist(let id, _): CollectionView(browseId: id).id(id)
        case .pinned(let route, let id): page(for: route).id(id)
        case .settings: SettingsView()
        }
    }
}

struct NewPlaylistSheet: View {
    let videoIds: [String]
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) var dismiss
    @State private var title = ""
    @State private var privacy = "PRIVATE"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Playlist").font(.title2.bold())
            TextField("Title", text: $title).textFieldStyle(.roundedBorder)
            PillPicker(selection: $privacy, options: [("PRIVATE", "Private", "lock.fill"), ("UNLISTED", "Unlisted", "link"), ("PUBLIC", "Public", "globe")])
            if !videoIds.isEmpty { Text("\(videoIds.count) song\(videoIds.count == 1 ? "" : "s") will be added.").foregroundStyle(.secondary) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Create") {
                    model.createPlaylist(title: title, privacy: privacy, videoIds: videoIds)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 380)
    }
}

extension String {
    /// "house" → "house.fill" when that SF Symbol exists; otherwise unchanged.
    var filledSymbol: String {
        if hasSuffix(".fill") { return self }
        let f = self + ".fill"
        return NSImage(systemSymbolName: f, accessibilityDescription: nil) != nil ? f : self
    }
}

/// The sidebar's live width, so the page can make room for it.
struct SidebarWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Slides the page from where it was to where it now is, as a GPU transform only
/// (no layout), in step with the sidebar animation. `progress` animates 0↔1;
/// `shown` is the new state, applied instantly.
struct PanelNudge: GeometryEffect {
    var progress: CGFloat
    var shown: Bool
    var distance: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    static func offset(progress: CGFloat, shown: Bool, distance: CGFloat) -> CGFloat {
        shown ? -distance * (1 - progress) : distance * progress
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: Self.offset(progress: progress, shown: shown, distance: distance), y: 0))
    }
}

/// The page's sidebar slide, for views that must stay put against the window edge.
struct PageSlide: Equatable {
    var shown = true
    var distance: CGFloat = 0
}

private struct PageSlideKey: EnvironmentKey { static let defaultValue: PageSlide? = nil }

extension EnvironmentValues {
    var pageSlide: PageSlide? {
        get { self[PageSlideKey.self] }
        set { self[PageSlideKey.self] = newValue }
    }
}

/// Undoes the page slide (same animation, opposite direction), so a control laid out
/// at the page's right edge stays at the window's right edge while the page slides.
private struct CounterNudge: GeometryEffect {
    var progress: CGFloat
    var shown: Bool
    var distance: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: -PanelNudge.offset(progress: progress, shown: shown, distance: distance), y: 0))
    }
}

private struct PinnedToTrailingEdge: ViewModifier {
    @Environment(\.pageSlide) private var slide
    func body(content: Content) -> some View {
        if let slide {
            content.modifier(CounterNudge(progress: slide.shown ? 1 : 0, shown: slide.shown, distance: slide.distance))
        } else {
            content
        }
    }
}

extension View {
    /// Keeps a right-edge control fixed to the window edge while the sidebar slides.
    func pinnedToTrailingEdge() -> some View { modifier(PinnedToTrailingEdge()) }
}
