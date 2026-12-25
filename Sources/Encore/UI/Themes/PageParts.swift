// Parts of pages that work the same in every theme: headings with See all, the row of big buttons, lyrics, Up next.

import SwiftUI

/// The words above a section, with See all at the end. A right click hides the section from Home.
struct SectionHead<Title: View>: View {
    let section: PageSection
    let t: Tones
    @ViewBuilder let title: () -> Title
    @State private var hover = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            title()
            Spacer(minLength: 12)
            if let hide = section.hide {
                Button("Hide", action: hide).buttonStyle(Lively()).letters(14, .semibold).foregroundStyle(t.dim).opacity(hover ? 1 : 0).help("Take this section off Home")
            }
            if let more = section.more { Button("See all", action: more).buttonStyle(Lively()).letters(14, .semibold).foregroundStyle(t.dim) }
        }
        .contentShape(Rectangle()).onHover { hover = $0 }
        .contextMenu { if let hide = section.hide { Button("Hide “\(section.title)” from Home", action: hide) } }
    }
}

/// While the song that `c` shows is playing, its Play or Resume button is a Pause button.
struct WhilePlaying<V: View>: View {
    let c: TopContent
    @ViewBuilder let view: (TopContent) -> V
    @ObservedObject private var now = PlayerController.shared.now
    var body: some View {
        var c = c
        if now.isPlaying, let id = c.item?.videoId, id == now.videoId {
            c.playLabel = "Pause"; c.playIcon = "pause"; c.actions.play = { PlayerController.shared.pause() }
        }
        return view(c)
    }
}

/// Play, Shuffle and the round buttons. `fill` and `text` colour the first one, `fill2` and `text2` the others.
struct ActionRow: View {
    let c: TopContent
    let fill: Color, text: Color, fill2: Color, text2: Color
    var body: some View {
        // Leaves the last ones out when the row is narrow.
        WhilePlaying(c: c) { c in ViewThatFits(in: .horizontal) { row(c, 3); row(c, 2); row(c, 2, extras: false); row(c, 1) } }.frame(height: 42, alignment: .leading)
    }
    private func row(_ c: TopContent, _ many: Int, extras: Bool = true) -> some View {
        HStack(spacing: 9) {
            Pill(title: c.playLabel, icon: c.playIcon, fill: fill, text: text, action: c.actions.play)
            if many > 1, let shuffle = c.actions.shuffle { Pill(title: c.shuffleLabel, icon: c.shuffleLabel == "Shuffle" ? "shuf" : nil, fill: fill2, text: text2, action: shuffle) }
            if many > 2, let n = c.actions.named { Pill(title: n.title, fill: fill2, text: text2, action: n.action) }
            if many > 1, extras, let like = c.actions.like {
                RoundButton(icon: like.on ? "ok" : "plus", label: like.on ? "Remove from your library" : "Add to your library", fill: fill2, size: 42, action: like.action).foregroundStyle(text2)
            }
            if extras, let more = c.actions.more {
                Menu { more } label: { Icon("more").frame(width: 42, height: 42).background(fill2, in: Circle()).contentShape(Circle()) }
                    .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize().foregroundStyle(text2).help("More").accessibilityLabel("More")
            }
        }
        .fixedSize()
    }
}

/// New, Charts and Moods at the top of Explore. Each opens its own page.
struct ExploreTabs: View {
    let t: Tones
    var body: some View {
        Choices(options: [(SidebarItem.newReleases, "New"), (.charts, "Charts"), (.moods, "Moods")], chosen: .newReleases, t: t) { AppModel.shared.selection = $0 }
    }
}

/// Where music files can be dropped. `words` takes the place of the text while something uploads.
struct DropZone: View {
    let w: CGFloat
    var words: String? = nil
    var target = false
    var radius: CGFloat = 18
    let t: Tones
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(radius, 30), style: .continuous)
        HStack(spacing: 14) {
            if words != nil { ProgressView().controlSize(.small) } else { Icon("up", 30) }
            VStack(alignment: .leading, spacing: 2) { Text(words ?? "Drop music here").letters(17, .bold).lineLimit(1); Text("MP3, M4A, FLAC, OGG or WMA").letters(14).foregroundStyle(t.dim) }
        }
        .frame(width: w, height: 120).background { if target { shape.fill(t.soft) } }
        .overlay(shape.strokeBorder(t.ink.opacity(target ? 0.8 : 0.34), style: StrokeStyle(lineWidth: 2.5, dash: [8, 6])))
    }
}

/// The parts of Settings as a list. Themes with a list of their own don't use it.
struct SettingsNav: View {
    let c: SettingsContent
    let t: Tones
    let wide: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(c.parts) { p in
                Button { c.choose(p) } label: {
                    HStack(spacing: 13) { Icon(p.rawValue, 20); Text(wide ? p.rawValue : p.short).letters(15, .semibold).lineLimit(1); Spacer(minLength: 0) }
                        .frame(height: 46).padding(.horizontal, 14).foregroundStyle(p == c.chosen ? Color.ink : t.ink)
                        .background(p == c.chosen ? t.pill.color : .clear, in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(Lively()).accessibilityAddTraits(p == c.chosen ? .isSelected : [])
            }
        }
    }
}

extension SettingsView.Section {
    /// Its name where there's little room.
    var short: String {
        switch self {
        case .home: return "Home"
        case .shortcuts: return "Shortcuts"
        case .account: return "Account"
        default: return rawValue
        }
    }
}

// MARK: - Lyrics

/// The lines around the one being sung, and how much of it has been sung.
@MainActor
final class LyricFeed: ObservableObject {
    static let shared = LyricFeed()
    @Published private(set) var lines: [LyricLine] = []
    /// The line being sung; nil before the first one.
    @Published private(set) var at: Int?
    /// Letters of that line already sung.
    @Published private(set) var sung = 0
    /// Lyrics without times can't follow the song.
    @Published private(set) var synced = false
    private var timer: Timer?
    private var viewers = 0

    func show() { viewers += 1; if timer == nil { start() } }
    func hide() { viewers -= 1; if viewers <= 0 { viewers = 0; timer?.invalidate(); timer = nil } }

    private func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { _ in MainActor.assumeIsolated { LyricFeed.shared.tick() } }
        tick()
    }

    private func tick() {
        guard case .loaded(let l) = LyricsService.shared.state else { if !lines.isEmpty { lines = []; at = nil }; return }
        let real = l.lines.filter { !$0.text.isEmpty }
        if real.count != lines.count || real.first != lines.first { lines = real; at = nil; sung = 0 }
        if synced != l.synced { synced = l.synced }
        guard l.synced else { return }
        let now = PlayerController.shared.clock.now() + Prefs.shared.lyricsOffset + 0.12
        let i = lines.lastIndex { $0.start <= now }
        if i != at { at = i }
        guard let i else { return }
        // The spaces between the words count too: `sung` is a place in the line's text.
        let line = lines[i], done = line.words.filter { $0.start <= now }.map { $0.text + ($0.trailingSpace ? " " : "") }.joined().count
        let part = line.words.isEmpty ? line.text.count : min(line.text.count, done)
        if part != sung { sung = part }
    }

    /// The line `d` places from the one being sung.
    func line(_ d: Int) -> LyricLine? { let i = (at ?? 0) + d; return lines.indices.contains(i) ? lines[i] : nil }
    func jump(_ d: Int) { if let l = line(d) { PlayerController.shared.seek(to: max(0, l.start - 0.05)) } }
}

/// One line of the lyrics in big letters: the one being sung (`d` = 0), or one before or after it. Click it to jump there.
struct LyricText: View {
    let d: Int
    let size: CGFloat
    var lines = 2
    var letters: FitText.Letters = .poster
    var lineHeight: CGFloat? = nil
    var centred = false
    /// The colour of the words still to be sung.
    var unsung: Color? = nil
    @Environment(\.paint) private var paint
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        if let line = feed.line(d) {
            FitText(text: line.text, size: size, lines: lines, letters: letters, colour: paint, centred: centred, lineHeight: lineHeight, lyric: true, sung: d == 0 ? feed.sung : nil, unsung: unsung)
                .id(line.id).transition(.opacity)
                .contentShape(Rectangle()).onTapGesture { feed.jump(d) }
                .accessibilityAddTraits(.isButton)
        }
    }
}

/// Lyrics at rest: the line before, the one being sung, large, and the next. Says so when a song has none.
struct CalmLyrics: View {
    let size: CGFloat
    var gap: CGFloat? = nil
    @Environment(\.paint) private var paint
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        LyricsOr {
            VStack(alignment: .leading, spacing: gap ?? size * 0.42) {
                LyricText(d: -1, size: size * 0.5, lines: 1, letters: .plain(.heavy), lineHeight: 1.14).opacity(0.6)
                LyricText(d: 0, size: size, lines: 3, letters: .plain(.heavy), lineHeight: 1.14)
                LyricText(d: 1, size: size * 0.5, lines: 1, letters: .plain(.heavy), lineHeight: 1.14).opacity(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

/// Shows `content` once there are lyrics that follow the song. Lyrics without times scroll by hand; without any it says so.
struct LyricsOr<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.paint) private var paint
    @ObservedObject private var service = LyricsService.shared
    @ObservedObject private var feed = LyricFeed.shared
    var body: some View {
        Group {
            switch service.state {
            case .loading: ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .idle, .unavailable: Text("No lyrics for this song").letters(24, .bold).opacity(0.7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            case .loaded(let l):
                if l.synced { content().animation(.easeInOut(duration: 0.3), value: feed.at) } else {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 12) { ForEach(l.lines) { Text($0.text.isEmpty ? " " : $0.text).letters(26, .bold) } }.padding(.vertical, 40).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .onAppear { feed.show() }.onDisappear { feed.hide() }
    }
}

// MARK: - Up next

/// A list that scrolls under the glass bar and fades at both ends.
struct QueueScroll<Content: View>: View {
    let x: CGFloat, y: CGFloat, W: CGFloat, h: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View {
        ScrollView(showsIndicators: false) { content().frame(width: W, alignment: .topLeading).padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 108) }
            .frame(width: W + 28, height: max(0, h - y + 14))
            .mask(VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 82)
                Color.clear.frame(height: 14)
            })
            .at(x - 14, y - 14)
    }
}

/// "Up next", how much there is, and the buttons for the whole list.
struct QueueHead: View {
    let W: CGFloat
    let t: Tones
    var fill: Color? = nil
    @EnvironmentObject private var player: PlayerController
    @Environment(\.paint) private var paint
    var body: some View {
        let songs = Array(player.upNext), minutes = Int(songs.compactMap(\.duration).reduce(0, +) / 60)
        HStack(spacing: 12) {
            Text("Up next").letters(22, .bold).fixedSize()
            Text(W > 500 ? "\(songs.count) song\(songs.count == 1 ? "" : "s")" + (minutes > 0 ? ", \(minutes >= 60 ? "\(minutes / 60) hr " : "")\(minutes % 60) min" : "") : "").letters(14).opacity(0.85).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                if W > 620 { Pill(title: "Autoplay", icon: "spark", fill: player.autoplay ? t.pill.color : fill ?? t.soft, text: player.autoplay ? .ink : paint, small: true) { player.autoplay.toggle() } }
                if W > 520 { Pill(title: "Save", icon: "plus", fill: fill ?? t.soft, text: paint, small: true) { AppModel.shared.newPlaylistFor = player.queue.map(\.videoId) } }
                Pill(title: "Clear", icon: "x", fill: fill ?? t.soft, text: paint, small: true) { player.clearUpNext() }.disabled(songs.isEmpty)
            }
        }
        .frame(width: W, height: 40)
    }
}

/// "Next, in 2:27"
struct NextIn: View {
    var words = "Next, in "
    @EnvironmentObject private var clock: PlaybackClock
    var body: some View { Text(words + formatTime(max(0, clock.duration - clock.time))).monospacedDigit().lineLimit(1) }
}

/// Play now and Remove, for the first song of the queue.
struct NextButtons: View {
    let item: MediaItem
    let fill: Color, text: Color, fill2: Color, text2: Color
    var small = false
    var body: some View {
        let player = PlayerController.shared, track = player.upNext.first { $0.id.uuidString == item.id }
        HStack(spacing: 9) {
            Pill(title: "Play now", icon: "play", fill: fill, text: text, small: small) { if let track { player.jump(to: track) } }
            Pill(title: "Remove", icon: "x", fill: fill2, text: text2, small: small) { if let track { player.remove(track) } }
        }
    }
}

/// Makes a song of the queue clickable: it plays, and the right-click menu takes it out or moves it up.
struct QueueButton<Label: View>: View {
    let item: MediaItem
    @ViewBuilder let label: () -> Label
    var body: some View {
        let player = PlayerController.shared, track = player.upNext.first { $0.id.uuidString == item.id }
        Button { if let track { player.jump(to: track) } } label: { label().contentShape(Rectangle()) }
            .buttonStyle(Lively())
            .contextMenu {
                if let track {
                    Button("Play Now") { player.jump(to: track) }
                    Button("Play Next") { player.remove(track); player.playNext([track]) }
                    Button("Remove from Queue", role: .destructive) { player.remove(track) }
                    Divider()
                }
                ItemMenu(item: item)
            }
            .accessibilityLabel("\(item.title), \(item.artistLine)")
    }
}
