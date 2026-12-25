import SwiftUI

let pageInset: CGFloat = 28

/// Space reserved so page content starts below the top bar and can scroll
/// fully clear of the floating player bar.
enum PageInsets {
    static let top: CGFloat = ContentView.topBarHeight + 18
    static let bottom: CGFloat = PlayerBar.height + 40
}

extension View {
    /// Row styling for pages built on the native List: transparent, no separators, page insets.
    func listChrome(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        self.listRowInsets(EdgeInsets(top: top, leading: 28, bottom: bottom, trailing: 28))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// Leaves room at the top for the floating back/forward buttons.
    func pagePadding() -> some View {
        padding(.horizontal, 28).padding(.top, PageInsets.top).padding(.bottom, PageInsets.bottom)
    }
}

// MARK: - Shelf pages (Home / Explore / Charts / Moods / generic browse)

struct ShelvesPage: View {
    let title: String
    let id: String
    let loader: (Chip?) async throws -> BrowsePage
    var showChips = false
    var header: AnyView? = nil
    @State private var page: BrowsePage?
    @State private var extra: [Shelf] = []
    @State private var continuation: String?
    /// Failed attempts to load the next page; a network blip shouldn't end the list early.
    @State private var continuationFailures = 0
    @State private var loadingMore = false
    @State private var chip: Chip?
    @State private var error: String?
    @State private var reload = 0
    /// Pull-to-refresh: how far past the top the page is pulled, in steps of 0…10
    /// (stepped so scrolling doesn't redraw the page every frame).
    @State private var pullStep = 0
    @State private var refreshing = false
    @ObservedObject private var prefs = Prefs.shared
    @Environment(\.look) private var look
    /// The song "Pick up where you left off" offers. Read once, so the page's top doesn't change while you listen.
    @State private var last: Track?
    /// Sections opened with See all.
    @State private var expanded: Set<String> = []
    @ObservedObject private var dial = SpeedDialStore.shared
    private static let pullDistance: CGFloat = 70
    /// Pages already loaded this session, so going back to one shows it at once.
    @MainActor private static var cache: [String: (page: BrowsePage, at: Date, signedIn: Bool)] = [:]

    var body: some View {
        Group {
            if !look.isClassic {
                if let page {
                    ThemedFeed(key: "\(id)|\(page.shelves.first?.id.uuidString ?? "")", canLoadMore: continuation != nil || canDiscover,
                               onNearEnd: { loadMore() }, onPull: { updatePull($0) }) { d, w, h in themedRows(page, d, w, h) }
                } else { ThemedWait(error: error) { self.error = nil; reload += 1 } }
            } else if let page {
                FeedView(rows: rows(for: page),
                         resetKey: "\(id)|\(page.shelves.first?.id.uuidString ?? "")",
                         canLoadMore: continuation != nil || canDiscover,
                         onNearEnd: { loadMore() },
                         onPull: { updatePull($0) })
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(title).font(.system(size: 30, weight: .bold))
                        if let error {
                            ErrorView(message: error) { self.error = nil; reload += 1 }
                        } else {
                            LoadingView(inset: false)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pagePadding()
                }
            }
        }
        .overlay(alignment: .top) { pullIndicator }
        .task(id: "\(id)|\(chip?.title ?? "")|\(reload)") {
            defer { if refreshing { withAnimation(.easeOut(duration: 0.25)) { refreshing = false } } }
            // Refresh gets a new key, pulling down skips the cache, and a copy from before signing in or out doesn't count.
            let m = AppModel.shared
            let key = "\(id)|\(chip?.title ?? "")|\(m.refreshToken).\(m.openedPageToken)"
            // Stale-while-revalidate: show the last copy at once, then fetch a new one
            // unless it's under five minutes old.
            // Right after launch the app doesn't know yet whether you're signed in; the cookies do.
            var signedIn = m.signedIn ?? false
            if m.signedIn == nil { signedIn = await WebBridge.shared.hasAuthCookies() }
            if !refreshing, let hit = Self.cache[key], hit.signedIn == signedIn {
                show(hit.page)
                if Date().timeIntervalSince(hit.at) < 300 { return }
            }
            do {
                let p = try await loader(chip)
                Self.cache[key] = (p, Date(), signedIn)
                show(p)
            } catch is CancellationError {
            } catch {
                if page == nil { self.error = error.localizedDescription }
                else {
                    m.flash("Couldn't load. \(error.localizedDescription)")
                    chip = nil   // the page still shows what was there before the chip
                }
                AppModel.shared.launchFinished()
            }
        }
    }

    private func show(_ p: BrowsePage) {
        var merged = p
        if chip != nil, let old = page { merged.chips = old.chips }
        last = PlayerController.shared.current ?? PlayStats.shared.recent(1).first
        page = merged; extra = []; continuation = p.continuation; error = nil
        AppModel.shared.launchFinished()
        if AppModel.shared.welcomeArt.isEmpty {
            let items = p.shelves.flatMap(\.items)
            AppModel.shared.welcomeItems = Array(items.filter { $0.thumbnail != nil }.prefix(40))
            AppModel.shared.welcomeArt = AppModel.shared.welcomeItems.compactMap(\.thumbnail)
            AppModel.shared.moodArt = Array(items.filter { $0.kind.isPlayable || $0.kind == .artist }.compactMap(\.thumbnail).prefix(40))
        }
        usedSeeds = []; discoveryExhausted = false; continuationFailures = 0
    }

    /// The page as the theme draws it.
    private func themedRows(_ page: BrowsePage, _ d: ThemeDesign, _ w: CGFloat, _ h: CGFloat) -> [PageRow] {
        let expand = { (id: String) in _ = expanded.insert(id) }
        switch id {
        case "home":
            let dialTiles = dial.tiles(stats: .shared)
            return d.home(PageMaker.home(page, extra: extra, last: last, dial: dialTiles, expanded: expanded, expand: expand), w, h) + hiddenRow(d.t)
        case "explore": return d.explore(PageMaker.explore(page, extra: extra, expanded: expanded, expand: expand), w, h)
        default:
            let shelves = (page.shelves + extra).filter { !$0.items.isEmpty }
            var parts = shelves.map { PageMaker.section($0, ranked: id == "charts") }
            // The chart's own number one, and only that one, stands large.
            if id == "charts", let first = parts.firstIndex(where: \.ranked) { for i in parts.indices where i != first { parts[i].ranked = false } }
            let top = id == "new" ? shelves.first?.items.first.map { PageMaker.top($0, small: "New album") } : nil
            let note = ["charts": "Updated today", "moods": "Endless mixes", "new": "Out this week"][id] ?? ""
            return d.listing(title, sub: note, right: AnyView(chipPills(page.chips, d.t)), top: top, parts, w, h)
        }
    }

    /// The choices some pages offer at the top (a country for Charts, for example).
    @ViewBuilder private func chipPills(_ chips: [Chip], _ t: Tones) -> some View {
        if showChips, !chips.isEmpty {
            HStack(spacing: 8) {
                ForEach(chips.prefix(5)) { c in
                    let on = chip?.title == c.title
                    Pill(title: c.title, fill: on ? t.pill.color : t.soft, text: on ? .ink : t.ink, small: true) { chip = on ? nil : c }
                }
            }
        }
    }

    /// Brings back sections you hid.
    private func hiddenRow(_ t: Tones) -> [PageRow] {
        let names = prefs.hiddenHomeSections
        guard !names.isEmpty else { return [] }
        return [PageRow("hidden", 50, gap: 0) {
            Menu {
                ForEach(names, id: \.self) { n in Button("Show “\(n)”") { Prefs.shared.hiddenHomeSections.removeAll { $0 == n } } }
                Divider()
                Button("Show All") { Prefs.shared.hiddenHomeSections = [] }
            } label: { PillFace(title: "\(names.count) hidden section\(names.count == 1 ? "" : "s")", icon: "down", fill: t.soft, text: t.ink, small: true) }
                .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().frame(maxWidth: .infinity).padding(.vertical, 10)
        }]
    }

    /// The page as feed rows (see FeedView): each is built ahead of time, off-scroll.
    private func rows(for page: BrowsePage) -> [FeedRow] {
        func padded<V: View>(_ v: V) -> AnyView { AnyView(v.padding(.horizontal, 28)) }
        var out: [FeedRow] = []
        out.append(FeedRow(id: "title", estimate: PageInsets.top + 36, spacing: 20) {
            padded(Text(self.title).font(.system(size: 30, weight: .bold)).padding(.top, PageInsets.top))
        })
        if let header {
            out.append(FeedRow(id: "header", estimate: 250, spacing: 34) { padded(header) })
        }
        if showChips, prefs.showHomeChips, !page.chips.isEmpty {
            let chips = page.chips
            out.append(FeedRow(id: "chips", estimate: 40, spacing: 34) {
                // One full-width row when they fit; otherwise a single swipeable row
                // with arrows (never a second row).
                padded(ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { self.chipButtons(chips) }
                    ChipScroller(chips: chips, selected: self.chip?.title) { c in
                        self.chip = self.chip?.title == c.title ? nil : c
                    }
                })
            })
        }
        let hidden = id == "home" ? Set(prefs.hiddenHomeSections) : []
        let hideable = id == "home"
        for s in (page.shelves + extra) where !hidden.contains(s.title) {
            let estimate: CGFloat = {
                switch s.style {
                case .cards: return 290
                case .quickPicks: return 300
                case .list: return 60 + CGFloat(min(s.items.count, 10)) * 56
                case .moods: return 220
                }
            }()
            out.append(FeedRow(id: s.id.uuidString, estimate: estimate, spacing: 34) {
                padded(ShelfView(shelf: s, hideable: hideable))
            })
        }
        // Keeps going like YouTube: YouTube's own pages first, then an endless
        // "Because you listened to…" feed (see loadMore). The feed asks for more
        // well before the end comes into view.
        if continuation != nil || canDiscover {
            out.append(FeedRow(id: "more", estimate: 52, spacing: 34) {
                AnyView(ProgressView().frame(maxWidth: .infinity).padding())
            })
        }
        if id == "home", !prefs.hiddenHomeSections.isEmpty {
            let names = prefs.hiddenHomeSections
            out.append(FeedRow(id: "hidden", estimate: 50, spacing: 0) {
                padded(HStack(spacing: 12) {
                    Image(systemName: "eye.slash").foregroundStyle(.secondary)
                    Text("\(names.count) hidden section\(names.count == 1 ? "" : "s")")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    Menu {
                        ForEach(names, id: \.self) { t in
                            Button("Show “\(t)”") { Prefs.shared.hiddenHomeSections.removeAll { $0 == t } }
                        }
                        Divider()
                        Button("Show All") { Prefs.shared.hiddenHomeSections = [] }
                    } label: { Label("Show Sections", systemImage: "eye") }
                        .menuStyle(.button).buttonStyle(CapsuleButtonStyle(prominent: false)).menuIndicator(.hidden).fixedSize()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10))
            })
        }
        out.append(FeedRow(id: "bottom", estimate: PageInsets.bottom, spacing: 0) {
            AnyView(Color.clear.frame(height: PageInsets.bottom))
        })
        return out
    }

    private func updatePull(_ pulled: CGFloat) {
        let step = Int(min(max(pulled / Self.pullDistance, 0), 1) * 10)
        if step != pullStep { pullStep = step }
        if step >= 10, !refreshing, page != nil {
            refreshing = true
            reload += 1
        }
    }

    /// Spinner at the top centre: fills in as you pull down past the top, then
    /// spins while the page reloads.
    @ViewBuilder private var pullIndicator: some View {
        let shown = refreshing || pullStep > 0
        ZStack {
            if refreshing {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .rotationEffect(.degrees(Double(pullStep) * 27))
                    .opacity(Double(pullStep) / 10)
            }
        }
        .frame(width: 34, height: 34)
        .background(.regularMaterial, in: Circle())
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        .scaleEffect(shown ? 1 : 0.6)
        .opacity(shown ? 1 : 0)
        .padding(.top, ContentView.topBarHeight + 8)
        .animation(.easeOut(duration: 0.15), value: shown)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func chipButtons(_ chips: [Chip]) -> some View {
        ForEach(chips) { c in
            let selected = chip?.title == c.title
            Button(c.title) { chip = selected ? nil : c }
                .buttonStyle(ChipStyle(selected: selected, fill: true))
                // A floor on each chip's width: when they can't all get it, the
                // single-row layout no longer "fits" and the swipeable row is used
                // instead of squeezing labels into "Roma…".
                .frame(minWidth: 104)
        }
    }

    /// Home and Explore never run out: after YouTube's own feed ends, keep adding
    /// "Because you listened to…" sections built from YouTube's related-music page
    /// for songs you've played or that appear in the feed.
    private var discovers: Bool { id == "home" || id == "explore" }
    private var canDiscover: Bool { discovers && !discoveryExhausted && extra.count < 80 }
    @State private var usedSeeds = Set<String>()
    @State private var discoveryExhausted = false

    private func loadMore() {
        guard !loadingMore else { return }
        if let token = continuation {
            loadingMore = true
            Task {
                defer { loadingMore = false }
                if let more = try? await InnerTube.shared.continuation(token) {
                    continuationFailures = 0
                    extra += more.shelves
                    continuation = more.continuation
                } else {
                    // Retry YouTube's own feed a few times before moving on to the
                    // "Because you listened to…" sections (the feed asks again shortly).
                    continuationFailures += 1
                    if continuationFailures >= 3 { continuation = nil }
                }
            }
        } else if canDiscover {
            loadingMore = true
            Task {
                defer { loadingMore = false }
                await discoverMore()
            }
        }
    }

    /// Adds one or two sections related to a song not used before.
    private func discoverMore() async {
        // Seeds: your recent plays first, then songs shown on this page.
        var seeds: [(id: String, title: String)] = PlayStats.shared.recent(40).map { ($0.videoId, $0.title) }
        let shown = ((page?.shelves ?? []) + extra).flatMap(\.items).compactMap { i in i.videoId.map { ($0, i.title) } }
        seeds += shown.shuffled()
        let shownTitles = Set(((page?.shelves ?? []) + extra).map { $0.title + ($0.strapline ?? "") })
        for seed in seeds where !usedSeeds.contains(seed.id) {
            usedSeeds.insert(seed.id)
            guard let q = try? await InnerTube.shared.watchQueue(videoId: seed.id, playlistId: nil),
                  let related = q.relatedBrowseId,
                  let rp = try? await InnerTube.shared.browse(related) else { continue }
            let fresh = Parser.browsePage(rp).shelves
                .filter { !$0.items.isEmpty && $0.style != .moods }
                .prefix(2)
                .map { sh -> Shelf in
                    var sh = sh
                    sh.strapline = "Because you listened to \(seed.title)"
                    sh.moreBrowseId = nil
                    return sh
                }
                .filter { !shownTitles.contains($0.title + ($0.strapline ?? "")) }
            if !fresh.isEmpty { extra += fresh; return }
        }
        discoveryExhausted = true
    }
}

struct HomeView: View {
    var body: some View {
        ShelvesPage(title: "Home", id: "home", loader: { chip in
            if let chip { return try await InnerTube.shared.homeChip(chip) }
            return try await InnerTube.shared.home()
        }, showChips: true, header: AnyView(SpeedDialView()))
    }
}

struct BrowseView: View {
    let title: String
    let browseId: String
    let params: String?
    var body: some View {
        ShelvesPage(title: title, id: browseId + (params ?? ""), loader: { chip in
            if let chip { return try await InnerTube.shared.homeChip(chip) }
            return try await InnerTube.shared.genericPage(browseId, params: params)
        }, showChips: true)
    }
}
