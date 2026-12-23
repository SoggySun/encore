// The sidebar and its "Customise" sheet.

import SwiftUI

// MARK: - Sidebar

/// The sidebar's natural content height, reported up to ResizableSidebar.
struct SidebarContentHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct SidebarView: View {
    /// Height of the "Customise" bar under the list.
    static let footerHeight: CGFloat = 40
    @EnvironmentObject var model: AppModel
    @StateObject private var store = SidebarStore.shared

    var body: some View {
        Group {
            if model.selection == .settings {
                SettingsSidebar()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        if !model.submittedSearch.isEmpty {
                            SidebarRow(title: "Search Results", symbol: "magnifyingglass", selected: model.selection == .search) {
                                model.showNowPlaying = false; model.selection = .search
                            }
                        }
                        ForEach(store.config.sectionOrder) { section in sectionView(section) }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    // Natural height (+ the Customise bar below) so the panel can hug it.
                    .background(GeometryReader { g in
                        Color.clear.preference(key: SidebarContentHeight.self, value: g.size.height + SidebarView.footerHeight)
                    })
                }
                // In a short window the list scrolls; fade it out above the Customise bar
                // instead of running underneath it.
                .mask {
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(gradient: .easedFade(.black, opacity: 0...1, reversed: true), startPoint: .top, endPoint: .bottom)
                            .frame(height: SidebarView.footerHeight + 6)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    HStack {
                        Button { model.editingSidebar = true } label: {
                            Label("Customise", systemImage: "slider.horizontal.3").font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .hoverTip("Show, hide and reorder sidebar items")
                        Spacer()
                    }
                    .padding(.horizontal, 18).padding(.vertical, 10)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.selection == .settings)
    }

    @ViewBuilder private func sectionView(_ section: SidebarSection) -> some View {
        let collapsed = store.config.collapsed.contains(section)
        let entries = store.entries(section).filter { !$0.hidden }
        let playlists = model.playlists.filter { !store.config.hiddenPlaylists.contains($0.id) }
        let hasContent = section == .playlists ? !playlists.isEmpty || true : !entries.isEmpty
        if hasContent {
            HStack {
                Text(section.rawValue).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                if section == .playlists {
                    Button { model.newPlaylistFor = [] } label: {
                        Image(systemName: "plus").frame(width: 24, height: 22).contentShape(Rectangle())
                    }
                        .buttonStyle(.plain).foregroundStyle(.secondary).help("New Playlist")
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold)).foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(collapsed ? -90 : 0))
            }
            .padding(.horizontal, 8).padding(.top, 14).padding(.bottom, 4)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.spring(duration: 0.3)) { store.toggleCollapsed(section) } }
            .contextMenu { Button("Edit Sidebar…") { model.editingSidebar = true } }

            if !collapsed {
                if section == .playlists {
                    ForEach(playlists) { pl in
                        let route = SidebarItem.playlist(pl.browseId ?? "VL" + (pl.playlistId ?? ""), pl.title)
                        SidebarRow(title: pl.title, artwork: pl.thumbnail, selected: model.selection == route) {
                            model.showNowPlaying = false; model.selection = route
                        }
                        .contextMenu {
                            ItemMenu(item: pl)
                            Divider()
                            Button("Hide from Sidebar") { store.config.hiddenPlaylists.insert(pl.id) }
                        }
                    }
                } else {
                    ForEach(entries) { e in
                        row(e, section: section)
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ e: SidebarEntry, section: SidebarSection) -> some View {
        if let key = e.builtin, let b = BuiltinDestination.find(key) {
            SidebarRow(title: b.title, symbol: b.symbol, selected: model.selection == b.item) { model.open(entry: e) }
                .contextMenu { entryMenu(e, section: section) }
        } else if let item = e.item {
            SidebarRow(title: item.title, artwork: item.thumbnail, round: item.kind == .artist,
                       selected: { if case .pinned(_, let id) = model.selection { return id == item.id }; return false }()) {
                model.open(entry: e)
            }
            .contextMenu {
                ItemMenu(item: item)
                Divider()
                entryMenu(e, section: section)
            }
        }
    }

    @ViewBuilder private func entryMenu(_ e: SidebarEntry, section: SidebarSection) -> some View {
        Button("Move Up") { withAnimation { store.moveEntry(e.id, in: section, by: -1) } }
        Button("Move Down") { withAnimation { store.moveEntry(e.id, in: section, by: 1) } }
        if section == .pinned {
            Button("Remove from Sidebar") { withAnimation { store.unpin(e.id) } }
        } else {
            Button("Hide") { withAnimation { store.setHidden(e.id, in: section, true) } }
        }
        Divider()
        Button("Edit Sidebar…") { model.editingSidebar = true }
    }
}

struct SidebarRow: View {
    let title: String
    var symbol: String? = nil
    var artwork: URL? = nil
    var round = false
    /// Taller rows with more breathing room (Settings has few entries).
    var roomy = false
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    @State private var pressed = false

    var body: some View {
        HStack(spacing: roomy ? 12 : 10) {
            if let symbol {
                // Selected: the filled version of the icon (when one exists), in the accent colour.
                Image(systemName: selected ? symbol.filledSymbol : symbol)
                    .font(.system(size: roomy ? 14 : 13, weight: .medium))
                    .frame(width: 20)
                    .foregroundStyle(selected ? Color.accentColor : .primary.opacity(0.8))
            } else {
                Artwork(url: artwork, cornerRadius: round ? 10 : 4, size: 20).frame(width: 20, height: 20)
            }
            Text(title).font(.system(size: roomy ? 13.5 : 13, weight: selected ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, roomy ? 10 : 8).padding(.vertical, roomy ? 9 : 6)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(selected ? Color.primary.opacity(0.15) : (pressed ? Color.primary.opacity(0.12) : (hover ? Color.primary.opacity(0.07) : .clear)))
        }
        .scaleEffect(pressed ? 0.97 : 1)
        .animation(.spring(duration: 0.18, bounce: 0), value: pressed)
        .animation(.easeOut(duration: 0.12), value: hover)
        .animation(.easeOut(duration: 0.15), value: selected)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        // Fires on mouse-down → acts on the first click, with press feedback.
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !pressed { pressed = true } }
            .onEnded { v in
                pressed = false
                if abs(v.translation.width) < 6 && abs(v.translation.height) < 6 { action() }
            })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { action() }
    }
}

// MARK: - Edit Sidebar

/// Sidebar editor: System Settings–style rows with coloured icons, a short
/// description for each page, show/hide switches and drag-to-reorder.
struct EditSidebarView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var store = SidebarStore.shared
    @Environment(\.dismiss) var dismiss
    @State private var tab: Tab = .pages

    enum Tab: String, CaseIterable, Identifiable {
        case pages = "Pages", pinned = "Pinned", playlists = "Playlists", order = "Section Order"
        var id: String { rawValue }
    }

    static let descriptions: [String: String] = [
        "home": "Your personalised mixes, Speed Dial and recommendations",
        "explore": "New albums, trending songs and music videos",
        "charts": "Top songs, videos and artists by country",
        "moods": "Playlists for every mood, activity and genre",
        "new": "The latest albums and singles",
        "liked": "Every song you've given a thumbs up",
        "lib.Playlists": "Playlists you made or saved",
        "lib.Songs": "Songs saved to your library",
        "lib.Albums": "Albums saved to your library",
        "lib.Artists": "Artists in your library",
        "lib.Subscriptions": "Artists and channels you subscribe to",
        "lib.Podcasts": "Shows you follow",
        "lib.History": "Everything you've played recently",
    ]
    static let colors: [String: Color] = [
        "home": .pink, "explore": .orange, "charts": .green, "moods": .purple, "new": .yellow,
        "liked": .red, "lib.Playlists": .blue, "lib.Songs": .pink, "lib.Albums": .indigo,
        "lib.Artists": .teal, "lib.Subscriptions": .mint, "lib.Podcasts": .brown, "lib.History": .gray,
    ]

    var body: some View {
        ZStack {
            // Same living artwork background as the main window, a bit darker.
            AmbientBackground(artwork: PlayerController.shared.current?.largeArtwork, dim: 0.62, parallax: 0.5)
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Customise Sidebar").font(.system(size: 22, weight: .bold))
                        Text("Show, hide and reorder what's in your sidebar.")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .buttonStyle(BarIconStyle(size: 12))
                        .glassPanel(17, interactive: true)
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 16)

                PillPicker(selection: $tab, options: [(.pages, "Pages", "square.grid.2x2"), (.pinned, "Pinned", "pin"),
                                                      (.playlists, "Playlists", "music.note.list"), (.order, "Order", "arrow.up.arrow.down")])
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24).padding(.bottom, 12)

                List {
                    switch tab {
                    case .pages:
                        ForEach([SidebarSection.music, .library]) { section in
                            Section {
                                sectionHeader(section.rawValue)
                                ForEach(store.entries(section)) { e in builtinRow(e, section: section).editRow() }
                                    .onMove { store.move(section, from: $0, to: $1) }
                            }
                        }
                    case .pinned:
                        Section {
                            sectionHeader("Pinned")
                            if store.entries(.pinned).isEmpty {
                                emptyState("pin", "Nothing pinned yet",
                                           "Right-click any album, playlist, artist or mood and choose “Pin to Sidebar”.").editRow()
                            }
                            ForEach(store.entries(.pinned)) { e in
                                if let item = e.item {
                                    HStack(spacing: 12) {
                                        Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                                        Artwork(url: item.thumbnail, cornerRadius: item.kind == .artist ? 16 : 7, size: 32).frame(width: 32, height: 32)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                            Text(item.kind.rawValue.capitalized).font(.system(size: 11)).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button { withAnimation { store.unpin(e.id) } } label: { Image(systemName: "minus") }
                                            .buttonStyle(BarIconStyle(size: 11)).help("Unpin")
                                    }
                                    .editRow()
                                }
                            }
                            .onMove { store.move(.pinned, from: $0, to: $1) }
                        }
                    case .playlists:
                        Section {
                            sectionHeader("Show in sidebar")
                            if model.playlists.isEmpty { emptyState("music.note.list", "No playlists", "Playlists from your library appear here.").editRow() }
                            ForEach(model.playlists) { pl in
                                HStack(spacing: 12) {
                                    Artwork(url: pl.thumbnail, cornerRadius: 7, size: 32).frame(width: 32, height: 32)
                                    Text(pl.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                    Spacer()
                                    Toggle("", isOn: Binding(get: { !store.config.hiddenPlaylists.contains(pl.id) },
                                                             set: { if $0 { store.config.hiddenPlaylists.remove(pl.id) } else { store.config.hiddenPlaylists.insert(pl.id) } }))
                                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                                }
                                .editRow()
                            }
                        }
                    case .order:
                        Section {
                            sectionHeader("Drag to reorder sections")
                            ForEach(store.config.sectionOrder) { s in
                                HStack(spacing: 12) {
                                    Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                                    Text(s.rawValue).font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    Text(sectionHint(s)).font(.system(size: 11)).foregroundStyle(.secondary)
                                }
                                .editRow()
                            }
                            .onMove { store.moveSection(from: $0, to: $1) }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
                .padding(.horizontal, 12)

                HStack {
                    Button { withAnimation { store.reset() } } label: { Label("Reset to Default", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.plain).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    Spacer()
                    Button { dismiss() } label: { Text("Done").frame(width: 70) }
                        .glassButton(prominent: true).controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 24).padding(.vertical, 16)
            }
        }
        .environment(\.colorScheme, .dark)
        // Never taller than the window it's attached to.
        .frame(width: 580, height: max(420, min(680, (NSApp.mainWindow?.frame.height ?? 800) - 50)))
    }

    /// Section label as a plain row (system section headers draw a grey strip).
    private func sectionHeader(_ t: String) -> some View {
        Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.leading, 8).padding(.top, 10).padding(.bottom, 2)
            .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    @ViewBuilder private func builtinRow(_ e: SidebarEntry, section: SidebarSection) -> some View {
        if let key = e.builtin, let b = BuiltinDestination.find(key) {
            HStack(spacing: 12) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                Image(systemName: b.symbol)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(b.title).font(.system(size: 13, weight: .semibold))
                    Text(Self.descriptions[key] ?? "").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { !e.hidden }, set: { v in withAnimation { store.setHidden(e.id, in: section, !v) } }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.small)
            }
            .opacity(e.hidden ? 0.5 : 1)
        }
    }

    private func sectionHint(_ s: SidebarSection) -> String {
        switch s {
        case .music: return "Home, Explore, Charts…"
        case .library: return "Liked Music, Albums…"
        case .pinned: return "Your pinned items"
        case .playlists: return "Your playlists"
        }
    }

    private func emptyState(_ symbol: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 26)).foregroundStyle(.secondary)
            Text(title).font(.system(size: 13, weight: .semibold))
            Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 24)
    }
}

extension View {
    /// A row in the sidebar editor: glassy card on the app's background.
    func editRow() -> some View {
        self.padding(.horizontal, 4).padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5) }
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// The sidebar panel with drag handles: right edge sets the width, bottom edge
/// the height. Sizes are remembered.
struct ResizableSidebar: View {
    // Width: dragged by the user. Read once; NOT observed. The live width is local
    // state while dragging and the preference is written once when the drag ends
    // (writing Prefs on every drag event re-rendered every glass panel: lag).
    // Height: follows the sidebar's content, up to the space available.
    @State private var width: Double = Prefs.shared.sidebarWidth
    @State private var startWidth: Double?
    // Remembered across hide/show, so a re-shown sidebar appears at its real
    // height at once instead of briefly at full height.
    private static var lastContentHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = ResizableSidebar.lastContentHeight

    var body: some View {
        GeometryReader { g in
            let height = contentHeight > 0 ? min(g.size.height, max(160, contentHeight)) : g.size.height
            SidebarView()
                .frame(width: width, height: height)
                .glassPanel(20, bar: true)
                .overlay(alignment: .trailing) {
                    ResizeHandle(cursor: .resizeLeftRight)
                        .frame(width: 18)
                        .offset(x: 9)
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .onChanged { v in
                                if startWidth == nil { startWidth = width }
                                var t = Transaction(); t.disablesAnimations = true
                                withTransaction(t) { width = min(380, max(190, (startWidth ?? 236) + v.translation.width)) }
                            }
                            .onEnded { _ in startWidth = nil; Prefs.shared.sidebarWidth = width })
                }
                .animation(.easeInOut(duration: 0.25), value: height)
        }
        .frame(width: width)
        .preference(key: SidebarWidthKey.self, value: width)
        .onPreferenceChange(SidebarContentHeight.self) { h in
            if abs(h - contentHeight) > 0.5 { contentHeight = h; ResizableSidebar.lastContentHeight = h }
        }
    }
}

/// Generous drag strip that shows a resize cursor and a subtle grip line on hover.
struct ResizeHandle: View {
    let cursor: NSCursor
    @State private var hover = false
    var body: some View {
        ZStack {
            Color.clear
            Capsule()
                .fill(Color.primary.opacity(hover ? 0.35 : 0))
                .frame(width: cursor == .resizeUpDown ? 44 : 3, height: cursor == .resizeUpDown ? 3 : 44)
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active: if !hover { withAnimation(.easeOut(duration: 0.15)) { hover = true } }; cursor.set()
            case .ended: withAnimation(.easeOut(duration: 0.2)) { hover = false }; NSCursor.arrow.set()
            }
        }
    }
}
