import SwiftUI

/// Drives the search field + suggestion panel (recent searches when empty,
/// live suggestions and rich results while typing, keyboard navigation).
@MainActor
final class SearchController: ObservableObject {
    static let shared = SearchController()

    @Published var visible = false
    /// The search field's frame in window coordinates, so the dropdown can match it.
    @Published private(set) var suggestions: [String] = []
    @Published private(set) var items: [MediaItem] = []
    @Published private(set) var loading = false
    @Published var highlighted: Int? = nil
    @Published private(set) var recents: [String] = Persist.load("recentSearches", as: [String].self) ?? []

    private var task: Task<Void, Never>?
    private var model: AppModel { .shared }

    enum Entry: Identifiable, Hashable {
        case recent(String), suggestion(String), item(MediaItem)
        var id: String {
            switch self {
            case .recent(let s): return "r:" + s
            case .suggestion(let s): return "s:" + s
            case .item(let i): return "i:" + i.id
            }
        }
    }

    /// Everything currently shown, in order, for keyboard navigation.
    var entries: [Entry] {
        if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty { return recents.map(Entry.recent) }
        if !Prefs.shared.look.isClassic { return recents.prefix(3).map(Entry.recent) + suggestions.prefix(3).map(Entry.suggestion) + items.prefix(5).map(Entry.item) }
        return suggestions.prefix(6).map(Entry.suggestion) + items.prefix(5).map(Entry.item)
    }

    #if DEBUG
    /// Shows suggestions without asking YouTube or saving anything, for the pictures Snapshot.swift takes.
    func pretend(recents r: [String], suggestions s: [String], items i: [MediaItem], highlighted n: Int?) { recents = r; suggestions = s; items = i; highlighted = n }
    #endif

    func queryChanged(_ q: String) {
        highlighted = nil
        task?.cancel()
        let text = q.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { suggestions = []; items = []; loading = false; return }
        loading = true
        task = Task {
            try? await Task.sleep(nanoseconds: 140_000_000)   // debounce while typing
            guard !Task.isCancelled else { return }
            let result = try? await InnerTube.shared.suggestions(text)
            guard !Task.isCancelled, text == model.searchText.trimmingCharacters(in: .whitespaces) else { return }
            withAnimation(.easeOut(duration: 0.15)) {
                suggestions = result?.0 ?? []
                items = result?.1 ?? []
                loading = false
            }
        }
    }

    func move(_ delta: Int) {
        let n = entries.count
        guard n > 0 else { return }
        if let h = highlighted { highlighted = (h + delta + n) % n } else { highlighted = delta > 0 ? 0 : n - 1 }
    }

    /// Return key: chosen entry if one is highlighted, otherwise search the text.
    func commit() {
        if let h = highlighted, h < entries.count { choose(entries[h]) } else { submit(model.searchText) }
    }

    func choose(_ e: Entry) {
        switch e {
        case .recent(let s), .suggestion(let s): submit(s)
        case .item(let item):
            visible = false
            remember(model.searchText)
            model.open(item)
        }
    }

    func submit(_ text: String) {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        if openYouTubeLink(q) { return }
        model.searchText = q
        model.submittedSearch = q
        model.showNowPlaying = false
        model.selection = .search
        remember(q)
        visible = false
        highlighted = nil
    }

    /// A pasted YouTube or YouTube Music link opens what it points to. False if `text` isn't one.
    private func openYouTubeLink(_ text: String) -> Bool {
        guard let link = URLComponents(string: text), ["http", "https"].contains(link.scheme ?? ""),
              let host = link.host?.lowercased() else { return false }
        let parts = link.path.split(separator: "/").map(String.init)
        func query(_ name: String) -> String? { link.queryItems?.first { $0.name == name }?.value }

        var video: String?
        if host == "youtu.be" { video = parts.first }
        else if host == "youtube.com" || host.hasSuffix(".youtube.com") { video = query("v") }
        else { return false }

        if let video {
            Task { await PlayerController.shared.playPlaylist(query("list") ?? "RDAMVM" + video, startVideoId: video) }
        } else if let list = query("list") {
            model.push(.collection("VL" + list))
        } else if parts.count == 2, parts[0] == "channel" {
            model.push(.artist(parts[1]))
        } else if parts.count == 2, parts[0] == "browse" {
            model.push(parts[1].hasPrefix("UC") ? .artist(parts[1]) : .collection(parts[1]))
        } else { return false }
        model.searchText = ""
        visible = false
        highlighted = nil
        return true
    }

    func remember(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        recents.removeAll { $0.caseInsensitiveCompare(t) == .orderedSame }
        recents.insert(t, at: 0)
        if recents.count > 12 { recents.removeLast(recents.count - 12) }
        Persist.save(recents, "recentSearches")
    }

    func forget(_ q: String) { recents.removeAll { $0 == q }; Persist.save(recents, "recentSearches") }
    func clearRecents() { recents = []; Persist.save(recents, "recentSearches") }
}

struct SearchField: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var search = SearchController.shared
    @FocusState private var focused: Bool
    @State private var appearedAt = Date()
    private var active: Bool { focused || search.visible || !model.searchText.isEmpty }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.system(size: 12.5, weight: .semibold))
            TextField("Songs, artists, lyrics…", text: $model.searchText)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { search.commit() }
                .onKeyPress(.downArrow) { search.visible = true; search.move(1); return .handled }
                .onKeyPress(.upArrow) { search.move(-1); return .handled }
                .onKeyPress(.escape) {
                    if search.visible { search.visible = false } else { model.searchText = ""; focused = false }
                    return .handled
                }
            if search.loading {
                ProgressView().controlSize(.mini)
            } else if !model.searchText.isEmpty {
                Button { model.searchText = ""; focused = true } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.tertiary)
                    .accessibilityLabel("Clear search")
            } else if !active {
                Text("⌘F").font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 14).padding(.vertical, 8)
        // The whole pill takes the click (icon, padding, edges), not only the text.
        .contentShape(Capsule())
        .anchorPreference(key: SearchFieldAnchorKey.self, value: .bounds) { $0 }
        .background(Capsule().fill(Color.primary.opacity(focused ? 0.13 : 0.08)))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(focused ? 0.22 : 0.07), lineWidth: 0.8))
        .shadow(color: .black.opacity(focused ? 0.25 : 0), radius: 10, y: 4)
        .animation(.easeOut(duration: 0.15), value: focused)
        .onChange(of: model.focusSearch) { if model.focusSearch { focused = true; search.visible = true; model.focusSearch = false } }
        // macOS focuses the first text field when the window opens; only a real
        // click/⌘F should open the panel, so ignore focus in the first moments.
        .onAppear { appearedAt = Date(); DispatchQueue.main.async { focused = false } }
        // Opening the panel takes a click in the field, ⌘F or typing. macOS also
        // re-focuses this field whenever the window becomes active (e.g. after
        // clicking the menu-bar player), and that alone must not pop the panel.
        .simultaneousGesture(TapGesture().onEnded { focused = true; search.visible = true })
        .onChange(of: model.searchText) {
            search.queryChanged(model.searchText)
            if focused && model.searchText != model.submittedSearch { search.visible = true }
        }
        .onChange(of: search.visible) { if !search.visible { focused = false } }
    }
}

/// The floating suggestions panel under the search field.
struct SearchPanel: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var search = SearchController.shared

    /// Room left in the window under the field; past it, the list scrolls.
    var maxHeight: CGFloat = .infinity
    /// Themes: how wide the panel is.
    var width: CGFloat = 548
    @State private var contentHeight: CGFloat = 0
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View { if look.isClassic { classic } else { themed } }

    /// On the theme's panel, in the colour of the song that plays.
    private var themed: some View {
        ThemedPanel(width: width) {
            ScrollView(showsIndicators: false) {
                themedRows.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollDisabled(contentHeight <= maxHeight)
            .frame(height: min(max(contentHeight, 1), maxHeight), alignment: .top)
        }
    }

    private var themedRows: some View {
        let t = look.tones(scheme), entries = search.entries, typed = !model.searchText.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            if case .recent = entries.first {
                HStack {
                    Text("Recent searches").letters(12.5, .bold); Spacer()
                    if !typed { Button("Clear") { search.clearRecents() }.buttonStyle(Lively()).letters(12.5, .bold) }
                }
                .foregroundStyle(t.dim).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 5)
            } else if entries.isEmpty, !typed || !search.loading {
                Text(typed ? "No suggestions" : "Search songs, artists, albums, playlists and podcasts.").letters(13).foregroundStyle(t.dim).padding(12)
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                if i > 0, Self.group(entries[i - 1]) != Self.group(e) { PanelRule(t: t) }
                ThemedSearchRow(entry: e, query: model.searchText, on: search.highlighted == i).onHover { if $0 { search.highlighted = i } }
            }
        }
        .padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 12)
    }

    private static func group(_ e: SearchController.Entry) -> Int {
        switch e { case .recent: return 0; case .suggestion: return 1; case .item: return 2 }
    }

    private var classic: some View {
        // Its natural height when that fits, otherwise capped and scrolling,
        // so it never runs past the player bar or the window's bottom edge.
        // Sized to the measured rows: ViewThatFits could fall back to the greedy
        // ScrollView and stretch to maxHeight, leaving the rows floating mid-panel.
        ScrollView {
            rows.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollIndicators(.never)
        .scrollDisabled(contentHeight <= maxHeight)
        .frame(height: min(max(contentHeight, 1), maxHeight), alignment: .top)
        // Frosted glass, the same width as the search field above it.
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 0.7))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 28, y: 14)
    }

    @ViewBuilder private var rows: some View {
        let entries = search.entries
        VStack(alignment: .leading, spacing: 2) {
            if model.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                HStack {
                    Text("Recent Searches").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if !search.recents.isEmpty {
                        Button("Clear") { search.clearRecents() }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10).padding(.top, 6).padding(.bottom, 2)
                if search.recents.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "sparkle.magnifyingglass").font(.system(size: 22)).foregroundStyle(.secondary)
                        Text("Search songs, artists, albums, playlists and podcasts.")
                            .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(18)
                }
            } else if entries.isEmpty && !search.loading {
                Text("No suggestions").font(.system(size: 12)).foregroundStyle(.secondary).padding(12)
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                if case .item = e, i > 0, case .suggestion = entries[i - 1] {
                    Divider().padding(.vertical, 4).padding(.horizontal, 8)
                }
                SearchEntryRow(entry: e, query: model.searchText, highlighted: search.highlighted == i)
                    .onHover { if $0 { search.highlighted = i } }
            }
        }
        .padding(8)
    }
}

struct SearchEntryRow: View {
    let entry: SearchController.Entry
    let query: String
    let highlighted: Bool
    @ObservedObject private var search = SearchController.shared

    var body: some View {
        HStack(spacing: 10) {
            switch entry {
            case .recent(let s):
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary).frame(width: 22)
                Text(s).lineLimit(1)
                Spacer()
                if highlighted {
                    Button { search.forget(s) } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)) }
                        .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove")
                }
            case .suggestion(let s):
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).frame(width: 22)
                Text(bolded(s)).lineLimit(1)
                Spacer()
                Image(systemName: "arrow.up.left").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            case .item(let item):
                Artwork(url: item.thumbnail, cornerRadius: item.kind == .artist ? 16 : 6, symbol: item.kind == .artist ? "person.fill" : "music.note", size: 32)
                    .frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Text(Self.subtitle(item)).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if item.kind.isPlayable {
                    Image(systemName: "play.fill").font(.system(size: 11)).foregroundStyle(highlighted ? .primary : .tertiary)
                } else {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                }
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(highlighted ? Color.accentColor.opacity(0.28) : .clear))
        .contentShape(Rectangle())
        .onTapGesture { search.choose(entry) }
    }

    static func subtitle(_ item: MediaItem) -> String {
        let kind = item.kind == .unknown ? "" : item.kind.rawValue.capitalized
        let rest = item.kind == .artist ? "" : item.artistLine
        return [kind, rest].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Typed part normal, YouTube-style completion in bold.
    private func bolded(_ s: String) -> AttributedString {
        var a = AttributedString(s)
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty, s.lowercased().hasPrefix(q), q.count < s.count {
            let start = a.characters.index(a.startIndex, offsetBy: q.count)
            a[start..<a.endIndex].font = .system(size: 13, weight: .bold)
        } else {
            a.font = .system(size: 13, weight: .semibold)
        }
        return a
    }
}

/// One suggestion of the themes: an earlier search, a completion, or a song, album or artist.
private struct ThemedSearchRow: View {
    let entry: SearchController.Entry
    let query: String
    let on: Bool
    private var search: SearchController { .shared }

    var body: some View {
        switch entry {
        case .recent(let s):
            PanelLine(icon: "clock", title: Text(s), on: on) { search.choose(entry) } right: { RoundButton(icon: "x", label: "Remove", size: 24, glyph: 14) { search.forget(s) }.padding(.trailing, -5) }
        case .suggestion(let s):
            PanelLine(icon: "find", title: Text(s), on: on) { search.choose(entry) } right: { EmptyView() }
        case .item(let item):
            Button { search.choose(entry) } label: {
                PanelSong(item: item, sub: item.kind == .song ? item.artistLine : SearchEntryRow.subtitle(item), on: on) { if item.duration != nil { Length(item: item) } }
            }
            .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}

/// Where the search field is, for placing its suggestions panel.
struct SearchFieldAnchorKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension View {
    /// Says that there's no search field in here, so the window doesn't look through all of it for one each time something moves.
    func noSearchField() -> some View { preference(key: SearchFieldAnchorKey.self, value: nil) }
}
