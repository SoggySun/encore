// The small windows of the themes: account, Edit sidebar, Edit Speed Dial, New playlist, the command palette and messages.
// They lie inside the main window, on the theme's own panel (`design.panel`). Classic keeps its sheets.

import SwiftUI

/// Which small window is open, for the ones AppModel doesn't know about.
@MainActor
final class Panels: ObservableObject {
    static let shared = Panels()
    @Published var account = false
    @Published var speedDial = false
}

/// Everything that can open above a themed page. ContentView puts it on top of the window.
struct ThemedPanels: View {
    let w: CGFloat, h: CGFloat
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var panels = Panels.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let toast = model.toast { Toast(text: toast, w: w).at(0, 0, w: w, h: max(0, h - 118), .bottom).transition(.opacity).zIndex(1) }
            if panels.account { AccountCard(h: h).transition(.opacity).zIndex(2) }
            if panels.speedDial { PanelLayer(w: w, h: h, width: 480, close: { panels.speedDial = false }) { EditSpeedDialCard(h: h) }.transition(.opacity).zIndex(3) }
            if model.editingSidebar { PanelLayer(w: w, h: h, width: 460, close: { model.editingSidebar = false }) { EditSidebarCard(h: h) }.transition(.opacity).zIndex(3) }
            if let songs = model.newPlaylistFor { PanelLayer(w: w, h: h, width: 520, close: { model.newPlaylistFor = nil }) { NewPlaylistCard(songs: songs) }.transition(.opacity).zIndex(4) }
            if model.showCommandMenu { PanelLayer(w: w, h: h, width: 580, top: h * 0.16, close: { model.showCommandMenu = false }) { CommandPalette(maxHeight: h * 0.84 - 91) }.transition(.opacity).zIndex(5) }
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .animation(Motion.snappy, value: [panels.account, panels.speedDial, model.editingSidebar, model.newPlaylistFor != nil, model.showCommandMenu])
    }
}

/// A theme's panel in the colour of the song that plays.
struct ThemedPanel<Content: View>: View {
    let width: CGFloat
    @ViewBuilder let content: () -> Content
    @EnvironmentObject private var player: PlayerController
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        WithCover(player.current?.thumbnail) { cover in look.design(scheme).panel(width, cover, content().letters(14).any()) }
    }
}

/// A panel over the darkened window. A click beside it or Escape closes it.
struct PanelLayer<Content: View>: View {
    let w: CGFloat, h: CGFloat
    let width: CGFloat
    /// How far from the top; nil: in the middle.
    var top: CGFloat? = nil
    let close: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(scheme == .dark ? 0.55 : 0.36).contentShape(Rectangle()).onTapGesture(perform: close)
            EscapeKey(action: close)
            ThemedPanel(width: min(width, w - 40), content: content)
                .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
                .padding(.top, top ?? 0).frame(height: h, alignment: top == nil ? .center : .top)
        }
        .frame(width: w, height: h)
    }
}

/// Lets the Escape key close something.
private struct EscapeKey: View {
    let action: () -> Void
    var body: some View { Button("Close", action: action).keyboardShortcut(.cancelAction).buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
}

// MARK: - Parts of a panel

/// One line of a panel: an icon, words, and something small at the right.
struct PanelLine<Right: View>: View {
    let icon: String
    let title: Text
    var on = false
    let action: () -> Void
    @ViewBuilder let right: () -> Right
    @State private var hover = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let d = look.design(scheme), shape = RoundedRectangle(cornerRadius: min(d.round, 19), style: .continuous)
        HStack(spacing: 12) {
            Button(action: action) {
                HStack(spacing: 12) { Icon(icon); title.letters(14, .semibold).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading) }.frame(height: 38).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            right().letters(13).fixedSize()
        }
        .padding(.horizontal, 12).foregroundStyle(on ? Color.ink : d.t.ink)
        .background(on ? d.t.pill.color : hover ? d.t.soft : .clear, in: shape).onHover { hover = $0 }
    }
}

/// A song, album or artist on a panel.
struct PanelSong<Right: View>: View {
    let item: MediaItem
    var sub: String? = nil
    var on = false
    @ViewBuilder let right: () -> Right
    @State private var hover = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let d = look.design(scheme), under = sub ?? (item.kind.isPlayable ? item.artistLine : item.subtitle.isEmpty ? item.kind.rawValue.capitalized : item.subtitle)
        HStack(spacing: 12) {
            Cover(item.thumbnail, 38, radius: min(d.round, item.kind == .artist ? 19 : 10), symbol: item.kind == .artist ? "person.fill" : "music.note")
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title).letters(14, .semibold).lineLimit(1)
                if !under.isEmpty { Text(under).letters(13).opacity(0.94).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            right().fixedSize()
        }
        .padding(.horizontal, 12).frame(height: 50).foregroundStyle(on ? Color.ink : d.t.ink)
        .background(on ? d.t.pill.color : hover ? d.t.soft : .clear, in: RoundedRectangle(cornerRadius: min(d.round, 14), style: .continuous))
        .contentShape(Rectangle()).onHover { hover = $0 }
    }
}

/// A thin line between two groups.
struct PanelRule: View {
    let t: Tones
    var body: some View { Rectangle().fill(t.line).frame(height: 1).padding(.vertical, 7).padding(.horizontal, 12) }
}

/// The big heading of a panel, with its button.
private struct PanelHead: View {
    let title: String
    let t: Tones
    var done: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 12) {
            FitText(text: title, size: 34, colour: t.ink).frame(maxWidth: .infinity, alignment: .leading).frame(height: 36).accessibilityAddTraits(.isHeader)
            if let done { Pill(title: "Done", fill: t.ink, text: t.page.color, small: true, action: done).keyboardShortcut(.defaultAction) }
        }
        .padding(.bottom, 14)
    }
}

// MARK: - Messages

/// A short message at the bottom of the window, sometimes with Undo.
struct Toast: View {
    let text: String
    let w: CGFloat
    @EnvironmentObject private var model: AppModel
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = look.tones(scheme)
        HStack(spacing: 10) {
            Icon("ok")
            Text(text).lineLimit(1)
            if model.toastUndo != nil {
                Button { model.undoToast() } label: { Text("Undo").opacity(0.75).padding(.leading, 14).frame(height: 24).contentShape(Rectangle()) }
                    .buttonStyle(Lively()).overlay(alignment: .leading) { Rectangle().fill(t.page.color.opacity(0.4)).frame(width: 1, height: 18) }.padding(.leading, 8).fixedSize()
            }
        }
        .letters(14, .semibold).foregroundStyle(t.page.color).padding(.horizontal, 20).frame(height: 46).background(t.ink, in: Capsule())
        .shadow(color: .black.opacity(0.3), radius: 13, y: 10).frame(maxWidth: min(560, w - 40))
    }
}

// MARK: - Account

/// Who is signed in, and the way to Settings. It opens above the round button at the bottom of the sidebar.
struct AccountCard: View {
    let h: CGFloat
    @EnvironmentObject private var model: AppModel
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    private func close() { Panels.shared.account = false }

    var body: some View {
        let t = look.tones(scheme)
        ZStack(alignment: .bottomLeading) {
            Color.black.opacity(0.001).onTapGesture(perform: close)
            EscapeKey(action: close)
            ThemedPanel(width: 286) {
                VStack(alignment: .leading, spacing: 0) {
                    who(t).padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 10)
                    lines(t).padding(.horizontal, 8).padding(.bottom, 10)
                }
            }
            .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
            .padding(.leading, 76).padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity).frame(height: h)
    }

    private func who(_ t: Tones) -> some View {
        HStack(spacing: 13) {
            if let url = model.account?.avatar { Cover(url, 48, radius: 24, symbol: "person.fill") }
            else if let name = model.account?.name { Text(name.prefix(1).uppercased()).letters(20, .bold).foregroundStyle(t.page.color).frame(width: 48, height: 48).background(t.ink, in: Circle()) }
            else { Icon("Account & Privacy", 28).frame(width: 48, height: 48).background(t.soft, in: Circle()) }
            VStack(alignment: .leading, spacing: 1) {
                Text(model.account?.name ?? "Not signed in").letters(16, .bold).lineLimit(1)
                Text(model.account.map { $0.handle ?? "Signed in with Google" } ?? "Sign in to see your library").letters(14).foregroundStyle(t.dim).lineLimit(1)
            }
        }
    }

    private func lines(_ t: Tones) -> some View {
        VStack(spacing: 0) {
            PanelRule(t: t)
            line("General", "Settings", keys: ShortcutStore.shared.combo(.settings)?.display ?? "", on: model.selection == .settings) { model.selection = .settings }
            line("clock", "History") { model.selection = .library(.history) }
            line("rep", "Refresh") { model.refresh() }
            line("Keyboard Shortcuts", "Keyboard shortcuts") { model.settingsSection = .shortcuts; model.selection = .settings }
            line("About", "About Encore") { model.settingsSection = .about; model.selection = .settings }
            PanelRule(t: t)
            if model.account == nil { line("Account & Privacy", "Sign in") { model.showSignIn = true } }
            else { line("out", "Sign out") { Task { await WebBridge.shared.signOut(); model.account = nil; model.playlists = []; model.signedIn = false } } }
        }
    }

    private func line(_ icon: String, _ title: String, keys: String = "", on: Bool = false, _ action: @escaping () -> Void) -> some View {
        PanelLine(icon: icon, title: Text(title), on: on) { close(); model.showNowPlaying = false; action() } right: { Text(keys).opacity(0.94) }
    }
}

// MARK: - Edit sidebar

/// Shows, hides and reorders what's in the sidebar: pages first, then pins, playlists and the order of the sections.
struct EditSidebarCard: View {
    let h: CGFloat
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var store = SidebarStore.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = look.tones(scheme)
        VStack(alignment: .leading, spacing: 0) {
            PanelHead(title: "Edit sidebar", t: t) { model.editingSidebar = false }
            List {
                ForEach([SidebarSection.music, .library]) { section in
                    ForEach(store.entries(section)) { e in page(e, section, t) }.onMove { store.move(section, from: $0, to: $1) }
                }
                pins(t)
                playlists(t)
                caption("Order of the sections", t)
                ForEach(store.config.sectionOrder) { s in line(t) { Text(s.rawValue).lineLimit(1); Spacer(minLength: 0) } }.onMove { store.moveSection(from: $0, to: $1) }
            }
            .panelList().frame(height: max(120, min(h - 226, 460)))
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            Pill(title: "Reset to default", icon: "rep", fill: t.soft, text: t.ink, small: true) { withAnimation { store.reset() } }.padding(.top, 14)
        }
        .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 18)
    }

    /// One row: a grip to drag it by (when it can move), then what's in it.
    private func line<C: View>(_ t: Tones, grip: Bool = true, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 13) { if grip { Icon("grip", 17).foregroundStyle(t.dim) }; content() }
            .letters(14, .semibold).frame(height: 46).frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }.panelRow()
    }

    private func caption(_ text: String, _ t: Tones) -> some View {
        Text(text).letters(12.5, .bold).foregroundStyle(t.dim).padding(.top, 16).padding(.bottom, 6).panelRow().accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func page(_ e: SidebarEntry, _ section: SidebarSection, _ t: Tones) -> some View {
        if let key = e.builtin, let b = BuiltinDestination.find(key) {
            line(t) {
                Icon(SlimSidebar.icons[key] ?? "list", 19)
                Text(b.title).lineLimit(1); Spacer(minLength: 0)
                Toggle(b.title, isOn: Binding(get: { !e.hidden }, set: { v in withAnimation { store.setHidden(e.id, in: section, !v) } })).toggleStyle(ThemedSwitch(scale: 0.82))
            }
            .help(EditSidebarView.descriptions[key] ?? "")
        }
    }

    @ViewBuilder private func pins(_ t: Tones) -> some View {
        caption("Pinned", t)
        let entries = store.entries(.pinned)
        if entries.isEmpty { hint("Right-click any album, playlist, artist or mood and choose “Pin to Sidebar”.", t) }
        ForEach(entries) { e in
            if let item = e.item {
                line(t) {
                    Cover(item.thumbnail, 30, radius: item.kind == .artist ? 15 : 8)
                    Text(item.title).lineLimit(1); Spacer(minLength: 0)
                    RoundButton(icon: "x", label: "Unpin", size: 28, glyph: 15) { withAnimation { store.unpin(e.id) } }
                }
            }
        }
        .onMove { store.move(.pinned, from: $0, to: $1) }
    }

    @ViewBuilder private func playlists(_ t: Tones) -> some View {
        caption("Playlists", t)
        if model.playlists.isEmpty { hint("Playlists from your library appear here.", t) }
        ForEach(model.playlists) { p in
            line(t, grip: false) {
                Cover(p.thumbnail, 30, radius: 8)
                Text(p.title).lineLimit(1); Spacer(minLength: 0)
                Toggle(p.title, isOn: Binding(get: { !store.config.hiddenPlaylists.contains(p.id) },
                                              set: { if $0 { store.config.hiddenPlaylists.remove(p.id) } else { store.config.hiddenPlaylists.insert(p.id) } })).toggleStyle(ThemedSwitch(scale: 0.82))
            }
        }
    }

    private func hint(_ text: String, _ t: Tones) -> some View { Text(text).letters(13).foregroundStyle(t.dim).padding(.bottom, 8).panelRow() }
}

extension View {
    /// A list that keeps drag to reorder, without any of the system's own look.
    fileprivate func panelList() -> some View { listStyle(.plain).scrollContentBackground(.hidden).scrollIndicators(.never).environment(\.defaultMinListRowHeight, 1) }
    fileprivate func panelRow() -> some View { listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear) }
}

// MARK: - Edit Speed Dial

/// What Speed Dial shows, and the order of your pins.
struct EditSpeedDialCard: View {
    let h: CGFloat
    /// Shown instead of your own pins, for the pictures Snapshot.swift takes.
    var sample: [MediaItem]? = nil
    @ObservedObject private var store = SpeedDialStore.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = look.tones(scheme), pinned = sample ?? store.pinned
        VStack(alignment: .leading, spacing: 0) {
            PanelHead(title: "Edit Speed Dial", t: t) { Panels.shared.speedDial = false }
            choice("Show Speed Dial on Home", $store.visible, t)
            choice("Also show my last 3 played songs", $store.autoFill, t)
            Text("Pinned, drag to reorder").letters(14, .bold).padding(.top, 14).padding(.bottom, 4).frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }
            if pinned.isEmpty { Text("Right-click anything and choose “Add to Speed Dial”.").letters(13).foregroundStyle(t.dim).padding(.vertical, 12) }
            else {
                List { ForEach(pinned) { row($0) }.onMove { store.move(from: $0, to: $1) } }
                    .panelList().frame(height: max(100, min(h - 330, 300, CGFloat(pinned.count) * 50))).padding(.horizontal, -12)
            }
            HStack(spacing: 10) {
                Text("Play counts are kept only on this Mac.").foregroundStyle(t.dim)
                Spacer(minLength: 0)
                Button { PlayStats.shared.clear() } label: { Text("Clear them").underline().contentShape(Rectangle()) }.buttonStyle(Lively()).accessibilityLabel("Clear Listening Stats")
            }
            .letters(13).padding(.top, 10)
        }
        .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 18)
    }

    private func choice(_ name: String, _ on: Binding<Bool>, _ t: Tones) -> some View {
        HStack { Text(name).letters(14, .semibold).lineLimit(1); Spacer(); Toggle(name, isOn: on).toggleStyle(ThemedSwitch(scale: 0.82)) }
            .frame(height: 46).overlay(alignment: .top) { Rectangle().fill(t.line).frame(height: 1) }
    }

    private func row(_ item: MediaItem) -> some View {
        PanelSong(item: item) {
            HStack(spacing: 8) {
                RoundButton(icon: "x", label: "Remove \(item.title)", size: 28, glyph: 16) { withAnimation { store.remove(item) } }
                Icon("grip", 17)
            }
            .opacity(0.75)
        }
        .panelRow()
    }
}

// MARK: - New playlist

/// Names a new playlist and says who can see it.
struct NewPlaylistCard: View {
    /// The songs that go in at once.
    let songs: [String]
    @State var title = ""
    @State private var privacy = "PRIVATE"
    @FocusState private var typing: Bool
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var player: PlayerController
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    private var first: Track? { player.queue.first { $0.videoId == songs.first } }
    private var name: String { title.trimmingCharacters(in: .whitespaces) }
    /// The cover of the first song. YouTube has one for every song, also for those not in the queue.
    private var cover: URL? { first?.thumbnail ?? songs.first.flatMap { URL(string: "https://i.ytimg.com/vi/\($0)/hqdefault.jpg") } }
    private var note: String {
        if songs.isEmpty { return "Add songs to it from their menu" }
        if songs.count > 1 { return "\(songs.count) songs go in first" }
        return (first?.title ?? "Your song") + " goes in first"
    }

    private func create() {
        guard !name.isEmpty else { return }
        model.createPlaylist(title: title, privacy: privacy, videoIds: songs)
        model.newPlaylistFor = nil
    }

    var body: some View {
        let d = look.design(scheme), t = d.t, shape = RoundedRectangle(cornerRadius: min(d.round, 16), style: .continuous)
        HStack(spacing: 24) {
            d.sleeve(cover, 146).frame(width: 168).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                PanelHead(title: "New playlist", t: t)
                TextField("Title", text: $title).textFieldStyle(.plain).letters(16, .semibold).focused($typing).onSubmit(create)
                    .padding(.horizontal, 16).frame(height: 46).background(t.soft, in: shape).overlay(shape.strokeBorder(t.pill.color, lineWidth: 2.5).padding(-2.5))
                Text(note).letters(13).foregroundStyle(t.dim).lineLimit(1).padding(.top, 10).padding(.bottom, 18)
                HStack(spacing: 9) {
                    Pill(title: "Create", fill: t.ink, text: t.page.color, small: true, action: create).keyboardShortcut(.defaultAction).disabled(name.isEmpty)
                    Pill(title: "Cancel", fill: t.soft, text: t.ink, small: true) { model.newPlaylistFor = nil }
                    Spacer(minLength: 0)
                    ThemedMenu(chosen: $privacy, options: [("PRIVATE", "Private"), ("UNLISTED", "Unlisted"), ("PUBLIC", "Public")]).accessibilityLabel("Who can see it")
                }
            }
        }
        .padding(24)
        .task { try? await Task.sleep(nanoseconds: 50_000_000); typing = true }
    }
}
