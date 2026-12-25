import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var model: AppModel
    @ObservedObject private var sidebarState = SidebarState.shared
    @ObservedObject private var search = SearchController.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.look) private var look
    @ObservedObject private var screen = PlayerScreen.shared
    @Environment(\.colorScheme) private var scheme
    @State private var sidebarWidth: CGFloat = Prefs.shared.sidebarWidth
    /// The full player covers the page. Set once its animation is over: telling a whole page costs a few frames.
    @State private var covered = false
    /// The room the sidebar takes from the page.
    private var sideWidth: CGFloat { look.isClassic ? sidebarWidth + Self.panelGap : SlimSidebar.width }

    static let panelGap: CGFloat = 10
    static let topBarHeight: CGFloat = 52

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                if look.isClassic {
                    AmbientBackground(artwork: player.current?.largeArtwork, dim: 0.46)
                } else {
                    PageBackground(t: look.tones(scheme)).ignoresSafeArea()
                }
                let themed = !look.isClassic

                // Pages run the full height of the window and scroll underneath the
                // floating glass top bar and player bar, so the glass shows them through it.
                //
                // Sidebar and queue are always mounted and slide in/out with a GPU-only
                // offset (no re-creation). The page re-lays out with the sidebar.
                DetailPane()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Content fades out softly as it scrolls up under the top bar (no band, no border).
                    .mask {
                        if themed { Color.black } else { VStack(spacing: 0) {
                            Color.clear.frame(height: Self.topBarHeight - 8)
                            LinearGradient(gradient: .easedFade(.black, opacity: 0...1), startPoint: .top, endPoint: .bottom)
                                .frame(height: 26)
                            Color.black
                        } }
                    }
                    // The page takes its new width at once, then slides from its old spot
                    // in step with the sidebar as one GPU transform (no per-frame layout,
                    // which SwiftUI can't do at 120 fps for a page this rich). Controls on
                    // the right edge counter-slide (`pinnedToTrailingEdge`), and carousels
                    // run wide for the duration, so the right side never lags or shows a gap.
                    .padding(.leading, model.sidebarVisible ? sideWidth : 0)
                    // The queue floats on top as its own rounded panel; the page stays full
                    // width underneath (only the panel's shape covers it).
                    .padding(.horizontal, themed ? 0 : Self.panelGap)
                    .animation(nil, value: model.sidebarVisible)
                    .environment(\.pageSlide, PageSlide(shown: model.sidebarVisible, distance: sideWidth))
                    .modifier(PanelNudge(progress: model.sidebarVisible ? 1 : 0,
                                         shown: model.sidebarVisible,
                                         distance: sideWidth))
                    // VoiceOver skips what's out of sight (here: under Now Playing).
                    .accessibilityHidden(covered)
                    .task(id: model.showNowPlaying) {
                        try? await Task.sleep(for: .seconds(0.6))
                        if !Task.isCancelled { covered = model.showNowPlaying }
                    }

                if themed { themedFrame(geo.size) } else {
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
                }

                // Video mode: the song's artwork glow behind a 16:9 video with soft
                // corners and a shadow, rather than a black box.
                let showVideo = model.showNowPlaying && player.videoMode
                let place = VideoControls.place(geo.size.width, geo.size.height)
                if showVideo, themed {
                    let d = look.design(scheme)
                    ZStack(alignment: .topLeading) { PageBackground(t: d.t); d.frame(place.width, place.height, AnyView(Color.black)).offset(x: place.minX, y: place.minY) }.zIndex(0.4)
                } else if showVideo {
                    AmbientBackground(artwork: player.current?.largeArtwork, dim: 0.5, parallax: 0.6)
                        .transition(.opacity.animation(.easeInOut(duration: 0.4)))
                        .allowsHitTesting(false)
                        .zIndex(0.4)
                }
                // Music-video surface: always mounted (so the player never moves).
                VideoHost()
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: themed ? look.design(scheme).videoRadius : 22, style: .continuous))
                    .shadow(color: .black.opacity(themed ? 0 : 0.55), radius: 40, y: 18)
                    .padding(.horizontal, themed ? place.minX : 48).padding(.top, themed ? place.minY : 70)
                    .padding(.bottom, themed ? geo.size.height - place.maxY : PlayerBar.height + 40)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(showVideo ? 1 : 0)
                    .scaleEffect(showVideo ? 1 : 0.96)
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.4), value: showVideo)
                    .zIndex(0.5)

                if model.showNowPlaying {
                    Group { if themed { ThemedPlayer() } else { NowPlayingView() } }.noSearchField()
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .move(edge: .bottom).combined(with: .opacity).animation(.easeIn(duration: 0.22))))
                        .zIndex(1)
                }

                if !themed {
                    PlayerBar()
                        .padding(.horizontal, Self.panelGap)
                        .padding(.bottom, Self.panelGap)
                        .zIndex(2)
                } else if !model.showNowPlaying || screen.view != .playing && !player.videoMode {
                    // Under the page; under the whole window in the player's Lyrics and Up next.
                    let left = model.sidebarVisible && !model.showNowPlaying ? sideWidth : 0
                    GlassBar(w: geo.size.width - left).padding(.leading, left).padding(.bottom, 18)
                        .transition(.opacity).zIndex(2)
                }

                if search.visible {
                    // Click anywhere else to dismiss.
                    Color.black.opacity(0.001)
                        .onTapGesture { search.visible = false }
                        .zIndex(4)
                }

                // Themes: toast, account, Edit sidebar, Edit Speed Dial, New playlist and the command menu, drawn by the design.
                if themed { ThemedPanels(w: geo.size.width, h: geo.size.height).zIndex(4.6) }

                if model.showCommandMenu, !themed {
                    Color.black.opacity(0.18)
                        .onTapGesture { model.showCommandMenu = false }
                        .transition(.opacity)
                        .zIndex(4.5)
                    VStack { CommandPalette().padding(.top, 90); Spacer() }
                        .transition(Motion.popover())
                        .zIndex(4.6)
                }

                if let toast = model.toast, !themed {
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
                            let width = look.isClassic ? min(max(field.width, 340), proxy.size.width - 24) : min(548, proxy.size.width - field.minX - 28)
                            let x = max(12, min(field.minX, proxy.size.width - width - 12)), under: CGFloat = look.isClassic ? 6 : 10
                            // Stops above the player bar.
                            SearchPanel(maxHeight: max(120, proxy.size.height - field.maxY - under - PlayerBar.height - Self.panelGap * 2 - 8), width: width)
                                .frame(width: width)
                                .alignmentGuide(.leading) { _ in -x }
                                .alignmentGuide(.top) { _ in -(field.maxY + under) }
                                .transition(Motion.popover())
                        }
                    }
                }
            }
            .onContinuousHover(coordinateSpace: .local) { phase in
                if case .active(let p) = phase { PointerTracker.shared.update(p, in: geo.size) }
            }
            .onChange(of: geo.size.width < 760, initial: true) { _, narrow in if look.isClassic { SidebarState.shared.fit(narrow: narrow) } }
            .onChange(of: model.showQueue) { if model.showQueue, !look.isClassic { model.showQueue = false; screen.toggle(.queue) } }
            .onChange(of: model.focusSearch) { if model.focusSearch, !look.isClassic { model.showNowPlaying = false; model.selection = .search } }
            .onChange(of: "\(look.isClassic)\(model.sidebarVisible)\(model.showNowPlaying)", initial: true) {
                WindowConfigurator.TrafficLights.size(slim: !look.isClassic, left: look.isClassic ? 20 : model.showNowPlaying ? 22 : 15)
                if !look.isClassic { WindowConfigurator.TrafficLights.align(toRowMidY: model.showNowPlaying ? 32 : WindowPill.middle) }
            }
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
        .sheet(isPresented: Binding(get: { look.isClassic && model.editingSidebar }, set: { model.editingSidebar = $0 })) { EditSidebarView().appAccent() }
        .sheet(isPresented: Binding(get: { look.isClassic && model.newPlaylistFor != nil }, set: { if !$0 { model.newPlaylistFor = nil } })) {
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

extension ContentView {
    /// The frame of the themes: the page fades out at the bottom, the slim sidebar stands at the left.
    @ViewBuilder fileprivate func themedFrame(_ size: CGSize) -> some View {
        let t = look.tones(scheme)
        LinearGradient(stops: [.init(color: t.pageLow.color.opacity(0), location: 0), .init(color: t.pageLow.color.opacity(0.8), location: 0.9)], startPoint: .top, endPoint: .bottom)
            .frame(height: 120).padding(.leading, model.sidebarVisible ? sideWidth : 0).allowsHitTesting(false).zIndex(0.2)
        // The window can be dragged by its top edge, above the page.
        VStack { WindowDragArea().frame(height: 14); Spacer() }.zIndex(0.25)
        Group {
            if model.sidebarVisible { SlimSidebar(h: size.height).transition(.move(edge: .leading)) } else { HiddenSidebar(h: size.height) }
            WindowPill()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(model.showNowPlaying).zIndex(0.3)
    }
}

// MARK: - Detail area

struct DetailPane: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        DetailPages(selection: model.selection, path: model.path, tokens: [model.refreshToken, model.openedPageToken], search: model.submittedSearch).equatable()
    }
}

/// The page itself. It's only drawn again when one of these changes, not for everything in the app
/// model: opening the player used to refresh every card on the page under it.
private struct DetailPages: View, Equatable {
    let selection: SidebarItem
    let path: [Route]
    let tokens: [Int]
    let search: String
    nonisolated static func == (a: Self, b: Self) -> Bool { a.selection == b.selection && a.path == b.path && a.tokens == b.tokens && a.search == b.search }

    var body: some View {
        VStack(spacing: 0) {
            NavigationStack(path: Binding(get: { AppModel.shared.path }, set: { AppModel.shared.path = $0 })) {
                // Pages are transparent (the artwork background shows through), so a
                // page under a pushed one would show through it. Only the top page is
                // drawn or hit-tested.
                root
                    .id(tokens[0])
                    .opacity(path.isEmpty ? 1 : 0)
                    .allowsHitTesting(path.isEmpty)
                    .navigationDestination(for: Route.self) { route in
                        let top = path.last == route
                        page(for: route).noSearchField()
                            .id(tokens[1])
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
        if selection == .search { SearchView(query: search) } else { entry.noSearchField() }
    }

    @ViewBuilder private var entry: some View {
        switch selection {
        case .home: HomeView().id("home")
        case .explore:
            ShelvesPage(title: "Explore", id: "explore", loader: { _ in try await InnerTube.shared.explore() })
        case .charts:
            ShelvesPage(title: "Charts", id: "charts", loader: { _ in try await InnerTube.shared.charts() })
        case .moods:
            ShelvesPage(title: "Moods & Genres", id: "moods", loader: { _ in try await InnerTube.shared.moodsAndGenres() })
        case .newReleases:
            ShelvesPage(title: "New Releases", id: "new", loader: { _ in try await InnerTube.shared.newReleases() })
        case .search: EmptyView()
        case .liked: CollectionView(browseId: "VLLM").id("liked")
        case .library(let s): LibraryView(section: s).id(s.rawValue)
        case .libraryHome: LibraryHome()
        case .speedDial: SpeedDialPage()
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
