// Draws the themes' pages to pictures, so they can be held next to the mock-ups. Only in debug builds.
//
//   Encore -snapshot <folder> -data <folder with data.json and covers> -themes headliner,vinyl -pages home,album
//          -modes dark,light -size 1512x949 [-full]
//
// Nothing plays, nothing is loaded from YouTube, and the settings of the real app aren't touched.

#if DEBUG
import SwiftUI

@MainActor
enum Snapshot {
    private static func argument(_ name: String) -> String? {
        let a = CommandLine.arguments
        return a.firstIndex(of: "-" + name).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    }

    static func run() -> Never {
        // A small check of the settings' sliders: on the nearest step, and never outside the range.
        assert(ThemedSlider.value(at: 0.52, in: 0...10, step: 1) == 5 && ThemedSlider.value(at: 1.4, in: 0...10, step: 3) == 9 && ThemedSlider.value(at: -1, in: 2...4, step: nil) == 2)
        // The sidebar's menus: straight across and diagonally down to the last line stay open, straight down doesn't.
        let menu = CGRect(x: 76, y: 100, width: 190, height: 240), from = CGPoint(x: 40, y: 120)
        assert(HoverMenu.isHeading(CGPoint(x: 70, y: 122), from: from, to: menu) && HoverMenu.isHeading(CGPoint(x: 60, y: 210), from: from, to: menu) && !HoverMenu.isHeading(CGPoint(x: 42, y: 190), from: from, to: menu))
        let app = NSApplication.shared
        // macOS draws clear glass only in the program in front. -front asks for that (and takes the keyboard for a moment).
        app.setActivationPolicy(CommandLine.arguments.contains("-front") ? .accessory : .prohibited)
        let out = URL(fileURLWithPath: argument("snapshot") ?? ".")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        Samples.load(URL(fileURLWithPath: argument("data") ?? "."))
        let size = (argument("size") ?? "1512x949").split(separator: "x").compactMap { Double($0) }
        let themes = (argument("themes") ?? "headliner").split(separator: ",").compactMap { n in AppTheme.allCases.first { "\($0)" == n.lowercased() } }
        let pages = (argument("pages") ?? "home").split(separator: ",").map(String.init)
        let modes = (argument("modes") ?? "dark").split(separator: ",").map(String.init)
        Task { @MainActor in
            for theme in themes { for mode in modes { for page in pages {
                await draw(theme, page, dark: mode == "dark", w: size[0], h: size[1], full: CommandLine.arguments.contains("-full"),
                           to: out.appendingPathComponent("\(theme.rawValue)-\(page)-\(mode).png"))
            } } }
            exit(0)
        }
        app.run()
        exit(0)
    }

    private final class Window: NSWindow {
        override func constrainFrameRect(_ r: NSRect, to screen: NSScreen?) -> NSRect { r }
        override var canBecomeKey: Bool { CommandLine.arguments.contains("-front") }
    }

    private static func draw(_ theme: AppTheme, _ page: String, dark: Bool, w: CGFloat, h: CGFloat, full: Bool, to file: URL) async {
        let look = ThemeLook(theme: theme, palette: theme.colours)
        let stage = Stage(page: page, w: w, h: h, full: full).environment(\.look, look)
            .environmentObject(PlayerController.shared).environmentObject(PlayerController.shared.clock).environmentObject(AppModel.shared)
        Samples.open(page)
        AppModel.shared.selection = Samples.places[Samples.below[page] ?? page] ?? (page.hasPrefix("settings") ? .settings : .home)
        Samples.play(["playing", "lyrics", "queue", "video", "small"].contains(page) ? 1 : 0, view: page == "lyrics" ? .lyrics : page == "queue" ? .queue : .playing)
        let host = NSHostingView(rootView: stage)
        let height = full ? max(h, host.fittingSize.height) : h
        let window = Window(contentRect: NSRect(x: -20000, y: 0, width: w, height: height), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.isReleasedWhenClosed = false; window.isOpaque = true
        window.contentView = host
        window.orderFrontRegardless()
        if CommandLine.arguments.contains("-front") { NSApp.activate(ignoringOtherApps: true); window.makeKey() }
        // -wait: more seconds, for pictures that take their time.
        try? await Task.sleep(nanoseconds: (full ? 1_600_000_000 : 1_100_000_000) + UInt64((Double(argument("wait") ?? "0") ?? 0) * 1e9))
        if let img = capture(window) {
            let rep = NSBitmapImageRep(cgImage: img)
            try? rep.representation(using: .png, properties: [:])?.write(to: file)
            print(file.lastPathComponent, img.width, img.height)
        } else { print("no picture of", file.lastPathComponent) }
        window.orderOut(nil); window.contentView = nil
    }

    /// The window as the screen would show it, glass included. The function is hidden from Swift in new versions of macOS.
    private static func capture(_ window: NSWindow) -> CGImage? {
        typealias Take = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        // 8: this window only. 1 | 8: without the shadow, at the screen's own sharpness.
        return unsafeBitCast(f, to: Take.self)(.null, 8, UInt32(window.windowNumber), 1 | 8)?.takeRetainedValue()
    }

    /// The window around one page, as ContentView has it, without the parts that go online.
    private struct Stage: View {
        let page: String
        let w: CGFloat, h: CGFloat
        let full: Bool
        @Environment(\.look) private var look
        @Environment(\.colorScheme) private var scheme
        /// The page behind an open panel.
        private var below: String { Samples.below[page] ?? page }

        var body: some View {
            let d = look.design(scheme), t = d.t
            ZStack(alignment: .topLeading) {
                PageBackground(t: t)
                if let whole = Samples.whole(page, d, w, h) {
                    whole.frame(width: w, height: h)
                    if page == "lyrics" || page == "queue" { GlassBar(w: w).padding(.bottom, 18).frame(width: w, height: h, alignment: .bottom) }
                } else {
                    let rail = SlimSidebar.width, room = w - rail
                    Color.clear.frame(width: 1, height: h)
                    pageBody(d, room).frame(width: room, height: full ? nil : h, alignment: .top).clipped().padding(.leading, rail)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        ZStack(alignment: .bottom) {
                            LinearGradient(stops: [.init(color: t.pageLow.color.opacity(0), location: 0), .init(color: t.pageLow.color.opacity(0.8), location: 0.9)], startPoint: .top, endPoint: .bottom).frame(height: 120)
                            GlassBar(w: room).padding(.bottom, 18)
                        }
                    }
                    .frame(width: room).padding(.leading, rail)
                    SlimSidebar(h: h)
                    WindowPill()
                    HStack(spacing: 8) { ForEach(["#ff5f57", "#febc2e", "#28c840"], id: \.self) { Circle().fill(Color(hex: $0)!).frame(width: 12, height: 12) } }.at(16, 31)
                    Samples.above(page, w, h)
                }
            }
            .frame(width: w).letters(14).foregroundStyle(t.ink).environment(\.paint, t.ink)
        }

        private func pageBody(_ d: ThemeDesign, _ room: CGFloat) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                if let part = Samples.settingsPart(page) { SettingsView().frame(width: room, height: h).onAppear { AppModel.shared.settingsSection = part } } else {
                    let rows = Samples.page(below, d, room, h)
                    ForEach(rows) { r in r.content.fixedSize(horizontal: false, vertical: true).environment(\.topOfPage, r.id == rows.first?.id).padding(.bottom, r.id == rows.last?.id ? 0 : r.gap) }
                }
                Color.clear.frame(height: ThemedFeed.end)
            }
        }
    }
}

/// The songs, albums and people of the mock-ups.
@MainActor
enum Samples {
    private struct Row: Decodable { var i: Int; var t: String; var a: String?; var k: String?; var l: String?; var n: String?
        enum Keys: String, CodingKey { case i, t, a, k, l, n }
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: Keys.self)
            i = try c.decode(Int.self, forKey: .i); t = try c.decode(String.self, forKey: .t)
            a = try? c.decode(String.self, forKey: .a); k = try? c.decode(String.self, forKey: .k); l = try? c.decode(String.self, forKey: .l); n = try? c.decode(String.self, forKey: .n)
        }
    }
    private static var folder = URL(fileURLWithPath: "/")
    private static var json: [String: Any] = [:]
    private static var K: [String: String] = [:]

    static func cover(_ i: Int) -> URL { folder.appendingPathComponent("covers/\(i).jpg") }
    static func colour(_ i: Int) -> NSColor { NSColor(hex: K["\(i)"] ?? "#444444") }

    static func load(_ dir: URL) {
        folder = dir
        json = (try? JSONSerialization.jsonObject(with: Data(contentsOf: dir.appendingPathComponent("data.json")))) as? [String: Any] ?? [:]
        K = json["K"] as? [String: String] ?? [:]
        for i in 0...40 where K["\(i)"] != nil { CoverColours.pretend(cover(i), colour(i)) }
        let model = AppModel.shared
        model.launching = false
        let shown = [18, 16, 5, 13, 9, 2, 6, 17, 7, 3, 8, 0, 15, 18, 12, 16, 4, 11, 1, 14, 13, 7, 2, 5]
        let all = ["X", "PLAYLISTS", "ALBUMS", "NEW", "AR", "MANY"].flatMap { items($0) }
        model.welcomeArt = shown.map { cover($0) }
        model.welcomeItems = shown.compactMap { i in all.first { $0.thumbnail == cover(i) } }
        for (mood, i) in json["MOODPIC"] as? [String: Int] ?? [:] { model.moodCovers[mood.lowercased()] = cover(i) }
        // The songs of the albums that can stand open, by cover.
        let open = json["OPEN"] as? [String: Any] ?? [:]
        for i in ["X", "NEW", "PLAYLISTS", "AGAIN"].flatMap(items) {
            if let id = i.browseId, let number = i.thumbnail?.deletingPathExtension().lastPathComponent { OpenSongs.shared.sample(decode(open[number]), of: id) }
        }
        OpenSongs.shared.sample(decode(open["7"]), of: "VLLM")
        model.playlists = [1, 16, 8, 14, 17].map { MediaItem(id: "pin\($0)", kind: .playlist, title: "Playlist \($0)", thumbnail: cover($0)) }
        let words = (json["WORDS"] as? [[String: Any]] ?? []).compactMap { $0["t"] as? String }
        // The fourth line is being sung, 60% through.
        LyricsService.shared.pretend(Lyrics(lines: words.enumerated().map { n, line in
            let from = 91.6 + Double(n - 3) * 4, parts = line.split(separator: " ").map(String.init), sung = Int(ceil(Double(parts.count) * 0.6))
            return LyricLine(id: n, start: n == 3 ? 90 : from, end: from + 4, text: line,
                             words: parts.enumerated().map { LyricWord(text: $0.element + ($0.offset < parts.count - 1 ? " " : ""), start: $0.offset < sung ? 90 : 93, end: 94) }, exactWords: true)
        }, synced: true, source: "sample"))
    }

    /// Song 1 plays in the bar, song 2 in the full-screen player, as in the mock-ups, with their queue behind it.
    static func play(_ i: Int, view: PlayerScreen.View) {
        var tracks = (Array(items("SG").prefix(2)) + items("QUEUE")).compactMap(\.track)
        if AppModel.shared.searchText == "frank ocean", let nights = decode((json["FOUND"] as? [String: Any])?["songs"]).first?.track { tracks[0] = nights }
        tracks[1].album = AlbumRef(name: "Dreamland", browseId: nil)
        PlayerController.shared.pretend(queue: tracks, at: i, time: 91, duration: 238)
        PlayerScreen.shared.view = view
    }

    static let places: [String: SidebarItem] = ["explore": .explore, "library": .libraryHome, "search": .search, "settings": .settings, "charts": .charts, "moods": .moods, "newrel": .newReleases, "liked": .liked,
        "playlists": .library(.playlists), "songs": .library(.songs), "albums": .library(.albums), "artists": .library(.artists), "subs": .library(.subscriptions), "podcasts": .library(.podcasts),
        "history": .library(.history), "uploads": .library(.uploads), "speed": .speedDial]

    static func items(_ key: String) -> [MediaItem] { decode(json[key]) }
    private static func decode(_ any: Any?) -> [MediaItem] {
        guard let any, let data = try? JSONSerialization.data(withJSONObject: any), let rows = try? JSONDecoder().decode([Row].self, from: data) else { return [] }
        return rows.enumerated().map { n, r in
            let kinds: [String: ItemKind] = ["Album": .album, "Playlist": .playlist, "Artist": .artist, "Single": .single, "Podcast": .podcast, "Radio": .playlist, "Mix": .playlist]
            let song = r.k == nil || r.k == "Song" || r.k == "Upload" || r.k == "Video"
            let kind: ItemKind = r.k == "Video" ? .video : song ? .song : kinds[r.k!] ?? .playlist
            let parts = (r.l ?? "").split(separator: ":").compactMap { Double($0) }
            return MediaItem(id: "\(r.t)#\(r.i)#\(n)", kind: kind, title: r.t, subtitle: song ? "" : r.a ?? "", thumbnail: cover(r.i), videoId: song ? "\(r.t)#\(r.i)" : nil,
                             browseId: song ? nil : "\(r.t)", artists: r.a.map { [ArtistRef(name: $0, browseId: nil)] } ?? [], duration: parts.count == 2 ? parts[0] * 60 + parts[1] : nil)
        }
    }

    private static func people(_ key: String) -> [MediaItem] {
        items(key).map { var i = $0; i.kind = .artist; i.videoId = nil; i.browseId = i.title; return i }
    }
    private static var moods: [MediaItem] {
        (json["MOODS"] as? [[String]] ?? []).map { m in MediaItem(id: m[0], kind: .mood, title: m[0], browseId: "mood", tileColor: UInt32(m[1].dropFirst(), radix: 16)) }
    }
    private static func top(_ i: Int, _ small: String, _ title: String, _ sub: String, play: String = "Play", other: String = "Shuffle", named: String? = nil, more: Bool = false) -> TopContent {
        TopContent(small: small, title: title, sub: sub, url: cover(i),
                   actions: PageActions(play: {}, shuffle: {}, named: named.map { ($0, {}) }, like: more && named == nil ? (false, {}) : nil, more: more ? AnyView(Text("More")) : nil), playLabel: play, shuffleLabel: other, item: (items("NEW") + items("X")).first { $0.title == title })
    }
    private static func part(_ id: String, _ title: String, _ kind: PageSection.Kind, _ items: [MediaItem], rows: Int? = 2, ranked: Bool = false) -> PageSection {
        PageSection(id: id, title: title, kind: kind, items: items, more: {}, ranked: ranked, rows: rows)
    }

    static func page(_ name: String, _ d: ThemeDesign, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let X = items("X"), SG = items("SG"), NEW = items("NEW"), t = d.t
        func pill(_ s: String, _ icon: String? = nil, strong: Bool = false) -> some View { Pill(title: s, icon: icon, fill: strong ? t.ink : t.soft, text: strong ? t.page.color : t.ink, small: true) {} }
        let sorted = AnyView(HStack(spacing: 8) { if w > 720 { FilterPill(text: .constant(""), t: t) }; pill("Recently added", "down") })
        func list(_ name: String, _ sub: String, _ right: AnyView = AnyView(EmptyView()), top: TopContent? = nil, _ parts: [PageSection]) -> [PageRow] {
            d.listing(name, sub: sub, right: right, top: top, parts.map { var p = $0; p.more = nil; return p }, w, h)
        }
        switch name {
        case "home":
            return d.home(HomeContent(lead: top(18, "Pick up where you left off", X[0].title, "Glass Animals", play: "Resume, 2:14 left", other: "Start a mix"),
                                      first: part("first", "Made for you", .cards, Array(X[1..<8])), again: part("again", "Play it again", .cards, items("AGAIN")),
                                      feature: top(4, "Out this week", X[4].title, X[4].subtitle), quick: part("quick", "Quick picks", .songs, SG), moods: part("moods", "In the mood for", .moods, moods),
                                      sections: [part("also", "Also on the bill", .cards, Array(NEW.dropFirst()), rows: 1)]), w, h)
        case "explore":
            return d.explore(ExploreContent(lead: top(4, "New this week", X[4].title, X[4].subtitle), new: part("new", "New releases", .cards, NEW, rows: 1),
                                            charts: part("charts", "Top of the charts", .songs, SG, ranked: true), moods: part("moods", "Moods and genres", .moods, moods), sections: []), w, h)
        case "library":
            return d.library(LibraryContent(liked: top(7, "Your library", "Liked Music", "428 songs, 27 hr"), covers: [7, 16, 3, 18, 5, 13, 1, 8].map { cover($0) },
                                            playlists: part("lists", "Playlists", .cards, items("PLAYLISTS")), artists: part("artists", "Artists you follow", .people, people("AR"), rows: 1),
                                            uploads: part("uploads", "Uploaded songs", .songs, items("UPLOADS")), tabs: AnyView(LibraryTabs(chosen: nil, w: w, t: t)), newPlaylist: {}), w, h)
        case "album":
            return d.album(AlbumContent(top: top(18, "Album by Glass Animals", "Dreamland", "2020, 16 songs, 52 min", more: true), tracks: items("TRACKS").map { var i = $0; i.videoId = i.title == "Tangerine" ? items("SG").first?.videoId : i.videoId; return i },
                                        sections: [part("by", "More from Glass Animals", .cards, items("MOREBY") + NEW.dropFirst(), rows: 1), part("with", "Goes well with this", .cards, items("AGAIN"))]), w, h)
        case "artist":
            return d.artist(ArtistContent(top: top(11, "38M subscribers", "The Weeknd", "", named: "Subscribed", more: true), songs: part("hits", "Most played", .songs, items("HITS"), ranked: true),
                                          albums: part("records", "Albums", .cards, items("RECORDS"), rows: 1), sections: [part("alike", "Fans also play", .people, people("ALIKE"), rows: 1)], about: nil), w, h)
        case "search":
            let f = json["FOUND"] as? [String: Any] ?? [:], tops = decode(f["top"].map { [$0] })
            let field = AnyView(SearchBar(w: d.room(w, search: true), t: t) { Choices(options: ["All", "Songs", "Albums", "Artists", "Playlists", "Videos", "Uploads"].prefix(d.room(w, search: true) > 1000 ? 7 : 2).map { ($0, $0) }, chosen: "All", t: t) { _ in } })
            return d.search(SearchContent(field: field, top: top(7, "Best match", "Frank Ocean", "Artist, 14M subscribers"), topItem: tops.first, songs: part("songs", "Songs", .songs, Array(decode(f["songs"]).prefix(8))),
                                          sections: [part("albums", "Albums", .cards, decode(f["albums"]) + decode(f["lists"]), rows: 1), part("lists", "Playlists with this artist", .cards, decode(f["lists"]).map { var i = $0; i.kind = .playlist; return i }, rows: 2), part("alike", "Similar artists", .people, people("ALIKE"), rows: 1)]), w, h)
        case "speed": return list("Speed Dial", "One click away", AnyView(pill("Edit")), [part("a", "", .cards, Array(items("PLAYLISTS").prefix(8))), part("b", "Last played", .songs, Array(SG.prefix(3))), part("c", "Artists you pinned", .people, Array(people("AR").prefix(6)))])
        case "charts":
            return list("Charts", "Updated today", AnyView(Choices(options: ["Global", "United States", "Bangladesh", "Japan", "More"].map { ($0, $0) }, chosen: "Global", t: t) { _ in }),
                        [part("a", "Top songs", .songs, Array(items("HITLIST").prefix(10)), ranked: true), part("b", "Top artists", .people, [13, 5, 4, 10, 0, 1].map { people("AR")[$0] }), part("c", "Top videos", .cards, items("VIDEOS"))])
        case "moods": return list("Moods & Genres", "Endless mixes", AnyView(EmptyView()), [part("a", "", .moods, moods), part("b", "Genres", .moods, (json["GENRES"] as? [[Any]] ?? []).map { g in MediaItem(id: "\(g[0])", kind: .mood, title: "\(g[0])", thumbnail: (g[1] as? Int).map(cover), browseId: "g") })])
        case "newrel": return list("New Releases", "Out this week", AnyView(EmptyView()), top: top(18, "New album", X[0].title, "Glass Animals, 16 songs"), [part("a", "Albums and singles", .cards, Array((X.filter { $0.kind == .album }.dropFirst() + items("MOREBY")).prefix(8))), part("b", "New songs", .songs, Array(items("MANY")[8..<17])), part("c", "New videos", .cards, items("VIDEOS"))])
        case "liked": return list("Liked Music", "428 songs, 27 hr", AnyView(EmptyView()), top: top(7, "Your library", "Liked Music", "428 songs, 27 hr"), [part("a", "", .songs, Array(items("MANY").prefix(18)))])
        case "playlists": return list("Playlists", "12 playlists", AnyView(HStack(spacing: 8) { sorted; pill("New playlist", "plus", strong: true) }), [part("a", "", .cards, items("PLAYLISTS"), rows: 9)])
        case "songs": return list("Songs", "312 songs", AnyView(HStack(spacing: 8) { if w > 980 { pill("Play", "play", strong: true); pill("Shuffle", "shuf") }; sorted }), [part("a", "", .songs, Array(items("MANY").prefix(24)))])
        case "albums": return list("Albums", "64 albums", sorted, [part("a", "", .cards, Array(items("ALBUMS").prefix(12)), rows: 9)])
        case "artists": return list("Artists", "48 artists", sorted, [part("a", "", .people, people("AR"), rows: 9)])
        case "subs": return list("Subscriptions", "16 artists", sorted, [part("a", "", .people, Array(people("AR").prefix(12)), rows: 9), part("b", "New from them", .cards, Array(NEW.prefix(6)))])
        case "podcasts": return list("Podcasts", "6 shows", sorted, [{ var p = part("a", "New episodes", .songs, items("EPISODES")); p.wide = true; return p }(), part("b", "Your shows", .cards, items("SHOWS"))])
        case "history": let m = items("MANY"); return list("History", "What you played", AnyView(FilterPill(text: .constant(""), t: t)), [part("a", "Today", .songs, Array(m[0..<6])), part("b", "Yesterday", .songs, Array(m[6..<12])), part("c", "Last week", .songs, Array(m[12..<24]))])
        case "uploads": 
            var rows = list("Uploads", "6 songs, 6 albums", AnyView(pill("Upload music", "up", strong: true)), [part("a", "Songs", .songs, items("UPLOADS")), part("b", "Albums", .cards, items("MYALBUMS"))])
            rows.insert(d.extra(PageRow("drop", 120) { DropZone(w: d.room(w) - 56, radius: d.round, t: t).padding(.horizontal, 28) }, w, h), at: 1)
            return rows
        default: return []
        }
    }

    /// "settings" is Appearance; "settings-lyrics", "settings-playback" and so on are the other parts.
    static func settingsPart(_ page: String) -> SettingsView.Section? {
        page == "settings" ? .appearance : SettingsView.Section.allCases.first { page == "settings-\($0)" }
    }

    /// The pages behind the panels.
    static let below = ["drop": "search", "command": "home", "account": "home", "editside": "home", "editspeed": "speed", "newpl": "playlists", "toast": "home"]

    /// Opens what a picture shows, and closes what the last one did. Nothing of this is saved.
    static func open(_ page: String) {
        let model = AppModel.shared
        model.account = page == "account" ? ("Encore user", nil, nil) : nil
        Panels.shared.account = page == "account"
        model.showCommandMenu = page == "command"; model.editingSidebar = page == "editside"
        model.toast = page == "toast" ? "Added to Liked Music" : nil
        model.searchText = page == "drop" ? "frank ocean" : ""
        let f = json["FOUND"] as? [String: Any] ?? [:]
        SearchController.shared.pretend(recents: ["frank ocean blonde", "rainy day mix", "glass animals live"], suggestions: ["frank ocean", "frank ocean nights", "frank ocean live"],
                                        items: decode(f["top"].map { [$0] }) + decode(f["songs"]).prefix(2), highlighted: 3)
    }

    /// The panel above the page.
    @ViewBuilder static func above(_ page: String, _ w: CGFloat, _ h: CGFloat) -> some View {
        switch page {
        case "drop": SearchPanel(maxHeight: h - 72 - 120, width: min(548, w - SlimSidebar.width - 56)).offset(x: SlimSidebar.width + 28, y: 72)
        case "editspeed": PanelLayer(w: w, h: h, width: 480, close: {}) { EditSpeedDialCard(h: h, sample: Array(items("PLAYLISTS").prefix(8))) }
        case "newpl": PanelLayer(w: w, h: h, width: 520, close: {}) { NewPlaylistCard(songs: [items("SG")[1].videoId ?? ""], title: "Late drive, part 2") }
        default: ThemedPanels(w: w, h: h)
        }
    }

    /// The pages without the sidebar, and the small players.
    static func whole(_ name: String, _ d: ThemeDesign, _ w: CGFloat, _ h: CGFloat) -> AnyView? {
        let t = d.t
        switch name {
        case "playing": return NowReader { d.playing($0, w, h) }.any()
        case "lyrics": return NowReader { d.lyrics($0, w, h) }.any()
        case "queue": return NowReader { d.queue($0, w, h) }.any()
        case "video":
            let r = VideoControls.place(w, h)
            return ZStack(alignment: .topLeading) {
                d.frame(r.width, r.height, AnyView(Cover(cover(18), r.width, r.height, focus: 0.42))).offset(x: r.minX, y: r.minY)
                NowReader { VideoControls(c: $0, w: w, h: h, d: d) }
            }.any()
        case "launch": return ThemedLaunch().any()
        case "signin": return ThemedWelcome(signIn: {}, later: {}).any()
        case "lock", "lock-open": return ThemedLock(expanded: .constant(name == "lock-open"), backdrop: Color.black, clock: EmptyView(), output: EmptyView()).background(t.page.color).any()
        // All the small players on one sheet: tall, strip, menu and lock screen.
        case "small":
            return NowReader { c in
                Board(w: w, h: h) {
                    ThemedMini(close: {}, minimise: {}, expand: {}).at(40, 40); d.strip(c).at(380, 40); ThemedMenuPlayer(open: {}).at(380, 170); d.land(c).at(800, 40)
                }
            }.background(t.page.color).any()
        default: return nil
        }
    }
}
#endif
