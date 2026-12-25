// The frame around the themed pages: the slim sidebar at the left and the glass player bar at the bottom.

import SwiftUI

// MARK: - Sidebar

/// The slim sidebar: Search, Home, Explore and Library with their pages in a small menu beside them, your pins, your account.
struct SlimSidebar: View {
    static let width: CGFloat = 84
    let h: CGFloat
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var store = SidebarStore.shared
    @ObservedObject private var stats = PlayStats.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @StateObject private var hover = HoverMenu()
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let t = look.tones(scheme)
        VStack(spacing: 0) {
            Color.clear.frame(height: 66)   // the window buttons
            VStack(spacing: 4) {
                entry("find", "Search", on: model.selection == .search && model.path.isEmpty, t) { model.selection = .search; model.focusSearch = true }
                entry("home", "Home", on: model.selection == .home, t) { model.goHome() }
                entry("grid", "Explore", on: explore.contains { $0.item == model.selection }, t, menu: explore) { model.selection = .explore }
                entry("lib", "Library", on: model.selection == .libraryHome || library.contains { $0.item == model.selection }, t, menu: library) { model.selection = .libraryHome }
            }
            .zIndex(1)
            let covers = covers(max(0, Int((h - 430) / 52)))
            if !covers.isEmpty {
                Rectangle().fill(t.line).frame(width: 28, height: 1).padding(.vertical, 12)
                VStack(spacing: 8) { ForEach(covers) { item in cover(item) } }
            }
            Spacer(minLength: 0)
            avatar(t)
        }
        .padding(.bottom, 18).frame(width: Self.width, height: h)
        .letters(14).foregroundStyle(t.ink)
        .background(WindowDragArea())
        .background(PointerProbe(menu: hover))
        .coordinateSpace(name: "sidebar")
    }

    // The pages in the small menus: what's switched on in Edit Sidebar, in its order.
    private var explore: [BuiltinDestination] { shown(.music).filter { $0.key != "home" } }
    private var library: [BuiltinDestination] { shown(.library) }
    private func shown(_ s: SidebarSection) -> [BuiltinDestination] { store.entries(s).filter { !$0.hidden }.compactMap { $0.builtin.flatMap(BuiltinDestination.find) } }

    /// What fills the rest of the sidebar: your pins, then your playlists, then the songs you played last.
    private func covers(_ n: Int) -> [MediaItem] {
        let pinned = store.entries(.pinned).compactMap(\.item)
        let more = model.playlists.filter { !store.config.hiddenPlaylists.contains($0.id) } + stats.recent(n).map(\.asItem)
        var have = Set<String>()
        return Array((pinned + more).filter { have.insert($0.id).inserted }.prefix(n))
    }

    private func entry(_ icon: String, _ name: String, on: Bool, _ t: Tones, menu: [BuiltinDestination] = [], action: @escaping () -> Void) -> some View {
        Button { hover.close(); model.showNowPlaying = false; action() } label: {
            VStack(spacing: 4) {
                Icon(icon).foregroundStyle(on ? Color.ink : t.ink).frame(width: 52, height: 32).background(on ? t.pill.color : .clear, in: Capsule())
                Text(name).letters(12, .semibold)
            }
            .padding(.vertical, 6).frame(width: Self.width).contentShape(Rectangle())
        }
        .buttonStyle(Lively()).accessibilityAddTraits(on ? .isSelected : [])
        .onHover { if !menu.isEmpty { hover.point(at: name, $0) } }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("sidebar")) } action: { if !menu.isEmpty { hover.entries[name] = $0 } }
        .overlay(alignment: .topLeading) {
            if hover.open == name {
                VStack(spacing: 0) {
                    ForEach(menu, id: \.key) { b in
                        MenuLine(icon: Self.icons[b.key] ?? "list", title: b.title, on: b.item == model.selection, t: t) { hover.close(); model.showNowPlaying = false; model.selection = b.item }
                    }
                    Rectangle().fill(t.line).frame(height: 1).padding(.vertical, 5).padding(.horizontal, 10)
                    MenuLine(icon: "General", title: "Edit sidebar", on: false, t: t) { hover.close(); model.editingSidebar = true }
                }
                .padding(8).frame(width: 190)
                .background(t.dark ? t.pageLow.color : .white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(t.line, lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 20, y: 14)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("sidebar")) } action: { hover.menu = $0 }
                .offset(x: 76, y: name == "Library" ? -60 : 0)
                .transition(calm ? .opacity : .opacity.combined(with: .offset(x: -8)).combined(with: .scale(scale: 0.97, anchor: .topLeading)))
            }
        }
        .zIndex(hover.open == name ? 1 : 0)
    }

    static let icons = ["home": "home", "explore": "grid", "charts": "chart", "moods": "mood", "new": "spark", "liked": "like", "lib.Playlists": "list", "lib.Songs": "note", "lib.Albums": "album",
                        "lib.Artists": "mic", "lib.Subscriptions": "mood", "lib.Podcasts": "vol", "lib.Uploads": "up", "lib.History": "clock"]

    private func cover(_ item: MediaItem) -> some View {
        Button {
            if let pinned = store.entries(.pinned).first(where: { $0.item?.id == item.id }) { model.open(entry: pinned) }
            else if item.videoId != nil { model.open(item) }
            else { model.showNowPlaying = false; model.selection = .playlist(item.browseId ?? "VL" + (item.playlistId ?? ""), item.title) }
        } label: { Cover(item.thumbnail, 44, radius: item.kind == .artist ? 22 : 12) }
            .buttonStyle(Lively(grows: 1.05)).hoverTip(item.title, edge: .bottom)
            .contextMenu { ItemMenu(item: item) }
            .accessibilityLabel(item.title)
    }

    private func avatar(_ t: Tones) -> some View {
        Button { Panels.shared.account.toggle() } label: {
            Group {
                if let url = model.account?.avatar { Cover(url, 36, radius: 18, symbol: "person.fill") }
                else { Text(model.account?.name.prefix(1).uppercased() ?? "E").letters(15, .bold).foregroundStyle(t.page.color).frame(width: 36, height: 36).background(t.ink, in: Circle()) }
            }
            .overlay { if model.selection == .settings { Circle().strokeBorder(t.pill.color, lineWidth: 3).padding(-6) } }
        }
        .buttonStyle(Lively(grows: 1.05)).accessibilityLabel("Account and settings")
    }
}

/// One line of a small menu.
struct MenuLine: View {
    let icon: String, title: String
    var keys = ""
    let on: Bool
    let t: Tones
    var h: CGFloat = 34
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Icon(icon)
                Text(title).letters(14, on ? .bold : .medium).lineLimit(1)
                Spacer(minLength: 0)
                if !keys.isEmpty { Text(keys).letters(13).opacity(0.9) }
            }
            .padding(.horizontal, 10).frame(height: h).foregroundStyle(on ? Color.ink : t.ink)
            .background(on ? t.pill.color : hover ? t.soft : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hover = $0 }
    }
}

/// Beside the window buttons, in one pill: hide the sidebar, back and forward. The page's title follows on the same line.
struct WindowPill: View {
    /// Where it starts, and the middle of its line, from the window's top left.
    static let x: CGFloat = 112, middle: CGFloat = 37
    static let size = CGSize(width: 96, height: 30)
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var state = SidebarState.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let t = look.tones(scheme)
        HStack(spacing: 0) {
            RoundButton(icon: "side", label: state.visible ? "Hide sidebar" : "Show sidebar", size: 30, glyph: 17, tip: .bottom, keys: .toggleSidebar) {
                withAnimation(Motion.panel) { model.sidebarVisible.toggle() }
            }
            RoundButton(icon: "back", label: "Back", size: 30, glyph: 17, tip: .bottom, keys: .back) { model.goBack() }.disabled(!model.canGoBack)
            RoundButton(icon: "fwd", label: "Forward", size: 30, glyph: 17, tip: .bottom, keys: .forward) { model.goForward() }.disabled(!model.canGoForward)
        }
        .foregroundStyle(t.ink).frame(width: Self.size.width, height: Self.size.height)
        .background((t.dark ? t.page.color : .white).opacity(0.28), in: Capsule()).liquidGlass(15, t, tint: 0)
        .padding(.leading, Self.x).padding(.top, Self.middle - Self.size.height / 2)
    }
}

/// Moves the title at the top of a page to the right, so it starts after the pill.
private struct BesidePill: ViewModifier {
    @Environment(\.topOfPage) private var top
    @ObservedObject private var state = SidebarState.shared
    func body(content: Content) -> some View {
        content.padding(.leading, top ? WindowPill.x + WindowPill.size.width + 16 - 28 - (state.visible ? SlimSidebar.width : 0) : 0)
    }
}

extension View {
    /// For the title row of a page: leaves room for the pill when the row is the first one.
    func besidePill() -> some View { modifier(BesidePill()) }
}

private struct TopOfPageKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Whether this row stands at the very top of the page, beside the window buttons.
    var topOfPage: Bool { get { self[TopOfPageKey.self] } set { self[TopOfPageKey.self] = newValue } }
}

/// With the sidebar hidden, it comes back over the page while the pointer is at the left edge.
struct HiddenSidebar: View {
    let h: CGFloat
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @State private var peeks = false
    var body: some View {
        let t = look.tones(scheme)
        ZStack(alignment: .topLeading) {
            SlimSidebar(h: h)
                .background(t.dark ? t.pageLow.color : .white, in: UnevenRoundedRectangle(bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(peeks ? 0.35 : 0), radius: 25)
                .offset(x: peeks ? 0 : -SlimSidebar.width * 1.3)
            Color.clear.frame(width: peeks ? SlimSidebar.width : 14, height: h).contentShape(Rectangle())
                .onHover { inside in if inside { withAnimation(.easeOut(duration: 0.22)) { peeks = true } } }
                .allowsHitTesting(!peeks)
        }
        .onContinuousHover { phase in
            if case .active(let p) = phase, p.x < SlimSidebar.width + 210 { return }
            if peeks { withAnimation(.easeOut(duration: 0.22)) { peeks = false } }
        }
    }
}

// MARK: - Player bar

/// The player: a pill of clear glass, centred under the page.
struct GlassBar: View {
    static let height: CGFloat = 68
    /// The room it is centred in.
    let w: CGFloat
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var screen = PlayerScreen.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let t = look.tones(scheme), b = min(820, w - 32), full = b > 660
        HStack(spacing: 14) {
            if full { PlayerButton(job: .shuffle, size: 18, on: t.accent) }
            PlayerButton(job: .previous, size: 18)
            PlayDisc(size: 42, fill: t.ink, sign: t.page.color)
            PlayerButton(job: .next, size: 18)
            if full { PlayerButton(job: .repeats, size: 18, on: t.accent) }
            HStack(spacing: 12) {
                Button { withAnimation(.spring(duration: 0.35, bounce: 0)) { screen.view = .playing; model.showNowPlaying = true } } label: { Cover(player.current?.thumbnail, 46, radius: 10) }
                    .buttonStyle(Lively(grows: 1.05)).accessibilityLabel("Open the full-screen player").help("Open the full-screen player")
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 16) {
                        FitText(text: player.current?.title ?? "Nothing playing", size: 13.5, letters: .plain(.bold), colour: t.ink)
                        Text(player.current?.artistLine ?? "").letters(13.5).foregroundStyle(t.dim).lineLimit(1).frame(minWidth: 60, alignment: .leading).layoutPriority(-1)
                        Spacer(minLength: 0).layoutPriority(-2)
                    }
                    HStack(spacing: 9) { SongTime(); TimeLine(h: 4, knob: 10, faint: 0.16); SongTime(left: true) }.font(.system(size: 12)).foregroundStyle(t.dim).paint(t.ink)
                }
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 4)
            .contextMenu {
                if let i = player.current?.asItem { ItemMenu(item: i); Divider() }
                Button("Mini Player") { MiniPlayer.toggle(openWindow) }
            }
            PlayerButton(job: .like, size: 38, fill: t.soft, on: t.accent)
            if full { PlayerButton(job: .lyrics, size: 18, on: t.accent) }
            PlayerButton(job: .queue, size: 18, on: t.accent)
            if full { Loudness(h: 4, glyph: 18, gap: 14, faint: 0.16).frame(width: 86) }
        }
        .padding(.leading, 20).padding(.trailing, 24)
        .frame(width: b, height: Self.height)
        .paint(t.ink)
        // Clicks between the buttons stay with the bar, not with the page under the glass.
        .background { Capsule().fill(.black.opacity(0.001)).onTapGesture {}.onHover { _ in } }
        .liquidGlass(34, t)
    }
}
