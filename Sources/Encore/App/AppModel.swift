import SwiftUI
import AppKit

enum SidebarItem: Hashable {
    case home, explore, charts, moods, newReleases
    case search
    case liked
    case library(InnerTube.LibrarySection)
    case libraryHome, speedDial     // pages only the themes have
    case playlist(String, String)   // browseId, title
    case pinned(Route, String)      // route, pinned item id
    case settings
}

enum Route: Hashable {
    case collection(String)               // album / playlist browseId
    case artist(String)
    case browse(String, String?, String)  // browseId, params, title
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var selection: SidebarItem = .home {
        // Also when it's the same entry: clicking it again goes back to its first page.
        didSet { if !path.isEmpty { path = [] }; if !forward.isEmpty { forward = [] } }
    }
    @Published var path: [Route] = []
    @Published var forward: [Route] = []
    @Published var focusSearch = false
    @Published var showCommandMenu = false
    /// Lives in its own small object (SidebarState) so toggling it only refreshes the
    /// few views that show it, not every view watching the app model.
    var sidebarVisible: Bool {
        get { SidebarState.shared.visible }
        set { SidebarState.shared.visible = newValue }
    }
    @Published var editingSidebar = false
    @Published var settingsSection: SettingsView.Section = .appearance
    @Published var showNowPlaying = false
    @Published var showQueue = false
    /// The mini player window is open (the bar's button shows it filled).
    @Published var miniPlayerOpen = false
    @Published var searchText = ""
    @Published var submittedSearch = ""
    @Published var playlists: [MediaItem] = []
    @Published var account: (name: String, handle: String?, avatar: URL?)?
    @Published var signedIn: Bool?
    @Published var showSignIn = false
    /// Cover art from the first page that loaded, for the welcome screen's backdrop.
    @Published var welcomeArt: [URL] = []
    /// The songs, albums and playlists those covers belong to.
    var welcomeItems: [MediaItem] = []
    /// Covers of songs and artists only: playlist covers have words on them, and moods put their own name on top.
    @Published var moodArt: [URL] = []
    /// A cover of its own for a mood, by its name in small letters.
    var moodCovers: [String: URL] = [:]
    /// True while the launch screen is up: until the first page has loaded (at most a few seconds).
    @Published var launching = Prefs.shared.launchScreen
    private let launchStart = Date()
    func launchFinished() {
        guard launching else { return }
        // Long enough to read as intentional, never a flash.
        let wait = max(0, 0.9 - Date().timeIntervalSince(launchStart))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [self] in
            guard launching else { return }
            withAnimation(.easeIn(duration: 0.35)) { launching = false }
        }
    }
    @Published var toast: String?
    @Published var newPlaylistFor: [String]? = nil   // video ids to add to a new playlist

    private let api = InnerTube.shared

    func refreshAccount() async {
        await WebBridge.shared.waitUntilReady(timeout: 25)
        let cookies = await WebBridge.shared.hasAuthCookies()
        signedIn = WebBridge.shared.isSignedIn || cookies
        guard signedIn == true else { playlists = []; account = nil; return }
        async let acc = api.accountInfo()
        async let pls = try? api.libraryPlaylists()
        account = await acc
        if let p = await pls { playlists = p.filter { $0.browseId != "VLLM" } }
    }

    func refreshPlaylists() {
        Task { if let p = try? await api.libraryPlaylists() { playlists = p.filter { $0.browseId != "VLLM" } } }
    }

    func open(_ item: MediaItem) {
        switch item.kind {
        case .artist:
            if let b = item.browseId { push(.artist(b)) }
        case .album, .single, .ep, .playlist, .podcast:
            if let b = item.browseId ?? item.playlistId.map({ "VL" + $0 }) { push(.collection(b)) }
        case .mood:
            if let b = item.browseId { push(.browse(b, item.params, item.title)) }
        case .song, .video, .episode:
            PlayerController.shared.play(item)
        case .unknown:
            if let b = item.browseId { push(.browse(b, item.params, item.title)) }
        }
    }

    /// Every page in the Back history keeps its content in memory, so a long session
    /// of clicking through albums and artists would grow without limit. Keep the most
    /// recent ones (trimmed in batches, so this rarely happens).
    static let historyLimit = 20

    func push(_ r: Route) {
        showNowPlaying = false
        forward = []
        path.append(r)
        if path.count > Self.historyLimit + 5 { path.removeFirst(path.count - Self.historyLimit) }
    }

    /// Bumped by the Refresh button; pages reload when it changes.
    @Published var refreshToken = 0
    /// The same for the page opened on top (an album, an artist).
    @Published var openedPageToken = 0
    func refresh() {
        if path.isEmpty { refreshToken += 1 } else { openedPageToken += 1 }
        refreshPlaylists()
    }
    func goHome() { showNowPlaying = false; selection = .home; path = []; forward = [] }

    var canGoBack: Bool { !path.isEmpty || parent != nil }
    var canGoForward: Bool { !forward.isEmpty }
    func goBack() { if let r = path.popLast() { forward.append(r) } else if let parent { selection = parent } }
    /// The page a section belongs to, in the themes: Library for Songs or Albums, Explore for Charts.
    private var parent: SidebarItem? {
        if Prefs.shared.look.isClassic { return nil }
        switch selection {
        case .library, .liked: return .libraryHome
        case .charts, .moods, .newReleases: return .explore
        default: return nil
        }
    }
    func goForward() { if let r = forward.popLast() { path.append(r) } }

    /// Opens a sidebar entry (built-in page or pinned item).
    func open(entry: SidebarEntry) {
        showNowPlaying = false
        if let key = entry.builtin, let b = BuiltinDestination.find(key) { selection = b.item; return }
        guard let item = entry.item else { return }
        switch item.kind {
        case .artist: selection = .pinned(.artist(item.browseId ?? item.id), item.id)
        case .mood, .unknown: selection = .pinned(.browse(item.browseId ?? item.id, item.params, item.title), item.id)
        default: selection = .pinned(.collection(item.browseId ?? ("VL" + (item.playlistId ?? ""))), item.id)
        }
    }

    func openArtist(_ a: ArtistRef) { if let b = a.browseId { push(.artist(b)) } }
    func openAlbum(_ a: AlbumRef) { if let b = a.browseId { push(.collection(b)) } }

    /// Undo for the toast showing now, if it has one.
    private(set) var toastUndo: (() -> Void)?
    private var toastTimer: Task<Void, Never>?

    func flash(_ message: String, undo: (() -> Void)? = nil) {
        toastUndo = undo
        toast = message
        toastTimer?.cancel()   // an earlier message's timer must not hide this one
        toastTimer = Task {
            // Longer when there's an Undo button to reach.
            try? await Task.sleep(nanoseconds: undo == nil ? 2_200_000_000 : 5_000_000_000)
            if !Task.isCancelled { toast = nil; toastUndo = nil }
        }
    }

    func undoToast() {
        let u = toastUndo
        toastUndo = nil; toast = nil
        u?()
    }

    /// Adds already on their way (a double click shouldn't add the songs twice).
    private var adding = Set<String>()

    func addToPlaylist(_ playlist: MediaItem, videoIds: [String]) {
        guard let pid = playlist.playlistId ?? playlist.browseId else { return }
        let key = pid + "|" + videoIds.joined(separator: ",")
        guard adding.insert(key).inserted else { return }
        Task {
            defer { adding.remove(key) }
            do {
                try await api.addToPlaylist(playlistId: pid, videoIds: videoIds)
                flash("Added to \(playlist.title)")
            } catch { flash(error.localizedDescription) }
        }
    }

    func createPlaylist(title: String, privacy: String, videoIds: [String]) {
        Task {
            do {
                _ = try await api.createPlaylist(title: title, privacy: privacy, videoIds: videoIds)
                flash("Created \(title)")
                try? await Task.sleep(nanoseconds: 800_000_000)
                refreshPlaylists()
            } catch { flash(error.localizedDescription) }
        }
    }

    func copyLink(_ url: URL?) {
        guard let url else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        flash("Link copied")
    }
}

extension Notification.Name {
    /// Posted just before the page's width starts animating (sidebar shown or hidden).
    static let pageWidthWillAnimate = Notification.Name("pageWidthWillAnimate")
}

@MainActor
final class SidebarState: ObservableObject {
    static let shared = SidebarState()
    @Published var visible = true {
        // Lets wide pages (the feed) get ready before the width animation's first frame.
        willSet { if newValue != visible { NotificationCenter.default.post(name: .pageWidthWillAnimate, object: nil) } }
    }
    private var autoHidden = false
    /// Tiling or a small display can leave too little room: tuck the sidebar away,
    /// and bring it back once there's room again (only if we were the ones to hide it).
    func fit(narrow: Bool) {
        // Happens mid-resize (a snap or tile already animates the window), so no slide
        // of its own on top: two animations at once was what made snapping stutter.
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) {
            if narrow, visible { autoHidden = true; visible = false }
            else if !narrow, autoHidden { autoHidden = false; visible = true }
        }
    }
}
