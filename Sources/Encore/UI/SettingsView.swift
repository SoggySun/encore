// The Settings window, one section per page.

import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// Full Settings page, shown inside the main window.
struct SettingsView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var model: AppModel
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var dial = SpeedDialStore.shared
    @State private var cacheCleared = false
    private var section: Section { model.settingsSection }

    enum Section: String, CaseIterable, Identifiable {
        case appearance = "Appearance", lyrics = "Lyrics", playback = "Playback", extensions = "Extensions", home = "Home & Sidebar",
             general = "General", shortcuts = "Keyboard Shortcuts", account = "Account & Privacy", about = "About"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .appearance: return "paintbrush"
            case .lyrics: return "quote.bubble"
            case .playback: return "play.circle"
            case .home: return "house"
            case .general: return "gearshape"
            case .shortcuts: return "keyboard"
            case .extensions: return "puzzlepiece.extension"
            case .account: return "lock.shield"
            case .about: return "info.circle"
            }
        }
        var blurb: String {
            switch self {
            case .appearance: return "Colours, panels and the living artwork background."
            case .lyrics: return "Where lyrics come from and how they animate."
            case .playback: return "Autoplay, speed, sleep timer and resuming."
            case .home: return "What appears on Home and in the sidebar."
            case .general: return "Menu bar, notifications and single-key shortcuts."
            case .shortcuts: return "Change any keyboard shortcut. Click a shortcut, then press the new keys."
            case .extensions: return "Your own extensions, plus built-in versions of the best YouTube Music extensions."
            case .account: return "Your account, privacy and stored data."
            case .about: return "About this app."
            }
        }
    }

    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    /// The page as the theme draws it, around the same controls.
    private var themedPage: some View {
        GeometryReader { g in
            let d = look.design(scheme), w = g.size.width.rounded(.down)
            let c = SettingsContent(parts: Section.allCases, chosen: section, choose: { model.settingsSection = $0 },
                                    controls: AnyView(VStack(alignment: .leading, spacing: 26) { content }.frame(maxWidth: .infinity, alignment: .leading).id(section)))
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) { d.settings(c, w, g.size.height).environment(\.topOfPage, true); Color.clear.frame(height: ThemedFeed.end) }.frame(width: w)
            }
            .letters(14).paint(d.t.ink)
        }
    }

    var body: some View {
        Group { if look.isClassic { classicPage } else { themedPage } }
        .onChange(of: prefs.lyricsSource) {
            LyricsService.shared.reload(for: player.current, ytLyricsBrowseId: player.lyricsBrowseId)
        }
    }

    private var classicPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(section.rawValue).font(.system(size: 28, weight: .bold))
                    Text(section.blurb).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 30) { content }
                    .id(section)
                    .transition(.opacity)
            }
            // Fills whatever width is left beside the sidebar and queue (no fixed cap).
            .frame(maxWidth: .infinity, alignment: .leading)
            .pagePadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .appearance:
            if look.isClassic { ClassicThemePicker(); AppIconSettings() } else { ThemedAppearance() }
            SettingsCard(look.isClassic ? "Look" : "Glass and colour") {
                if look.isClassic { SettingsRow("Appearance") { PillPicker(selection: $prefs.appearance, options: [(.system, "System", "circle.lefthalf.filled"), (.dark, "Dark", "moon.fill"), (.light, "Light", "sun.max.fill")]) } }
                if look.isClassic { SettingsRow("Panels") { PillPicker(selection: $prefs.glassStyle, options: Prefs.GlassStyle.allCases.map { ($0, $0.rawValue, nil) }) } }
                if prefs.glassStyle == .liquid {
                    SettingsRow("Sidebar and player bar", detail: "Frosted blurs what's behind them; Liquid Glass keeps them clear and see-through.") {
                        PillPicker(selection: $prefs.barSurface, options: Prefs.BarSurface.allCases.map { ($0, $0.rawValue, nil) })
                    }
                }
                SettingsRow("Glass transparency", detail: "How see-through every glass surface in the app is: sidebar, player bar, queue, Now Playing controls and menus.") {
                    // End labels outside the slider: macOS tints a slider's own labels with the accent.
                    HStack(spacing: 8) {
                        Text("Solid").foregroundStyle(.secondary)
                        Slider(value: Binding(get: { 0.6 - prefs.glassTint }, set: { prefs.glassTint = 0.6 - $0 }), in: 0...0.6)
                            .labelsHidden()
                        Text("Clear").foregroundStyle(.secondary)
                    }
                    .font(.system(size: 11))
                    .frame(width: 280)
                    .orThemed { t in ThemedSlider(label: "Glass transparency", value: Binding(get: { 0.6 - prefs.glassTint }, set: { prefs.glassTint = 0.6 - $0 }), range: 0...0.6, ends: ("Solid", "Clear"), t: t) }
                }
                if look.isClassic { SettingsRow("Accent colour") {
                    HStack(spacing: 7) {
                        ForEach(Prefs.accents, id: \.0) { name, color in
                            Circle().fill(color).frame(width: 18, height: 18)
                                .overlay(Circle().strokeBorder(.white, lineWidth: prefs.accent == name ? 2 : 0))
                                .scaleEffect(prefs.accent == name ? 1.15 : 1)
                                .onTapGesture { withAnimation(.spring(duration: 0.25)) { prefs.accent = name } }
                                .hoverTip(name)
                        }
                    }
                } }
                SettingsRow("Custom colour", detail: "Pick any colour from the colour wheel, or type a hex code like #1DB954.") {
                    HStack(spacing: 10) {
                        ColorPicker("", selection: Binding(get: { prefs.chosenAccent }, set: { prefs.setCustomAccent($0) }), supportsOpacity: false)
                            .labelsHidden()
                        HexField(hex: Binding(get: { prefs.customAccentHex }, set: { if Color(hex: $0) != nil { prefs.customAccentHex = $0.uppercased(); prefs.accent = "Custom" } }))
                    }
                }
                SettingsRow("Popular app colours", detail: "Accent colours from well-known apps.") { EmptyView() }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(Prefs.popularAccents, id: \.0) { name, hex in
                        let on = prefs.accent == "Custom" && prefs.customAccentHex.uppercased() == hex
                        Button { withAnimation(.easeOut(duration: 0.2)) { prefs.customAccentHex = hex; prefs.accent = "Custom" } } label: {
                            HStack(spacing: 8) {
                                Circle().fill(Color(hex: hex) ?? .gray).frame(width: 14, height: 14)
                                    .overlay(Circle().strokeBorder(.white.opacity(on ? 0.9 : 0.15), lineWidth: on ? 1.5 : 0.5))
                                Text(name).font(.system(size: 12, weight: on ? .semibold : .regular)).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Capsule().fill(Color.primary.opacity(on ? 0.14 : 0.05)))
                            .contentShape(Capsule())
                            .orThemed { t in PopularColour(name: name, colour: Color(hex: hex) ?? .gray, on: on && prefs.themeUsesAccent, t: t) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.bottom, 12)
                if look.isClassic { SettingsRow("Artwork size") { PillPicker(selection: $prefs.cardSize, options: Prefs.CardSize.allCases.map { ($0, $0.rawValue, nil) }) } }
            }
            SettingsCard("Background") {
                SettingsToggle("Animated artwork background", $prefs.animatedBackground)
                SettingsRow("Motion") {
                    Slider(value: $prefs.backgroundMotion, in: 0.3...2.5) { EmptyView() } minimumValueLabel: { Text("Calm") } maximumValueLabel: { Text("Lively") }
                        .frame(width: 280)
                        .orThemed { t in ThemedSlider(label: "Motion", value: $prefs.backgroundMotion, range: 0.3...2.5, ends: ("Calm", "Lively"), t: t) }
                        .disabled(!prefs.animatedBackground)
                }
                SettingsToggle("Follow the cursor (parallax)", $prefs.followCursor)
                SettingsRow("Dimming") {
                    Slider(value: $prefs.backgroundDim, in: 0.15...0.75) { EmptyView() } minimumValueLabel: { Text("Vivid") } maximumValueLabel: { Text("Dark") }
                        .frame(width: 280)
                        .orThemed { t in ThemedSlider(label: "Dimming", value: $prefs.backgroundDim, range: 0.15...0.75, ends: ("Vivid", "Dark"), t: t) }
                }
                ButtonRow { ResetButton("Reset Appearance") { prefs.resetAppearance() } }
            }
        case .lyrics:
            SettingsCard("Source") {
                SettingsRow("Lyrics source") { PillMenu(selection: $prefs.lyricsSource, options: Prefs.LyricsSource.allCases.map { ($0, $0.rawValue) }) }
                SettingsNote("Best available looks for lyrics timed word by word (Better Lyrics, Better Lyrics Unison, KuGou, NetEase Cloud Music, LRCLIB), so the highlight follows the singer, pauses and held notes included. Then it tries line-synced lyrics (Better Lyrics, LRCLIB), then YouTube Music's own. Only the song title, artist, album and length are sent.")
                if BetterLyricsExtension.isSupported {
                    SettingsToggle("Use the Better Lyrics extension", $prefs.lyricsBetterLyricsExtension,
                                   detail: "For songs the sources above can't time word by word, Encore runs the Better Lyrics browser extension (betterlyrics.org) in a hidden, silent page, which asks many more services such as Musixmatch and QQ Music. Version \(BetterLyricsExtension.version) is downloaded once from its GitHub release and checked before it runs.")
                }
            }
            SettingsCard("Display") {
                SettingsRow("Highlight", detail: "Songs whose lyrics are only timed line by line light a whole line at a time, so the highlight never runs ahead of the singer.") { PillPicker(selection: $prefs.lyricsStyle, options: Prefs.LyricsStyle.allCases.map { ($0, $0.rawValue, nil) }) }
                SettingsRow("Alignment") { PillPicker(selection: $prefs.lyricsAlign, options: [(.leading, "Left", "text.alignleft"), (.center, "Centre", "text.aligncenter")]) }
                SettingsRow("Text size") {
                    HStack { Slider(value: $prefs.lyricsSize, in: 22...52, step: 1).frame(width: 240); Text("\(Int(prefs.lyricsSize)) pt").monospacedDigit().frame(width: 46) }
                        .orThemed { t in ThemedSlider(label: "Text size", value: $prefs.lyricsSize, range: 22...52, step: 1, text: "\(Int(prefs.lyricsSize)) pt", t: t) }
                }
                SettingsToggle("Glow on the word being sung", $prefs.lyricsGlow)
                SettingsToggle("Letters rise as they're sung", $prefs.lyricsLift)
                SettingsToggle("Sparkles on long notes", $prefs.lyricsParticles,
                               detail: "Small soft sparkles drift up off notes the singer holds. Both of these stay off when Reduce Motion is on.")
                SettingsToggle("Blur lines that aren't playing", $prefs.lyricsBlur)
            }
            SettingsCard("Now Playing view") {
                SettingsRow("Show", detail: "Lyrics: the cover beside the lyrics, or beside Up Next when a song has none. Artwork: just the cover, big. You can also switch at the top of Now Playing.") {
                    PillPicker(selection: $prefs.nowPlayingLayout, options: [(.lyrics, "Lyrics", "quote.bubble"), (.artwork, "Artwork", "photo")])
                }
                SettingsToggle("Gently animate the artwork view", $prefs.artworkMotion,
                               detail: "In the Artwork view the cover breathes slowly and the background drifts a little more. Off when Reduce Motion is on.")
                AnimatedCoverSettings()
            }
            SettingsCard("Mini players") {
                SettingsToggle("Liquid Glass mini player and menu bar player", $prefs.glassMiniPlayers,
                               detail: "Clear glass that shows what's behind. Turn off for the cover's colours instead.")
            }
            SettingsCard("Lock Screen") {
                SettingsToggle("Show the song on the lock screen", $prefs.lockScreenArtwork,
                               detail: "While music plays, the cover (moving gently, like the Artwork view) and the song's name appear on your Mac's lock screen, between the clock and the password field. New: it uses a part of macOS that Apple doesn't document, so it may not appear on every macOS version.")
            }
            SettingsCard("Timing") {
                SettingsRow("Sync offset") {
                    HStack {
                        Slider(value: $prefs.lyricsOffset, in: -1.0...1.0, step: 0.05).frame(width: 240)
                        Text(String(format: "%+.2f s", prefs.lyricsOffset)).monospacedDigit().frame(width: 60)
                        ResetButton("Reset") { prefs.lyricsOffset = 0 }
                    }
                    .orThemed { t in
                        HStack(spacing: 14) {
                            ThemedSlider(label: "Sync offset", value: $prefs.lyricsOffset, range: -1.0...1.0, step: 0.05, text: String(format: "%+.2f s", prefs.lyricsOffset), t: t)
                            ResetButton("Reset") { prefs.lyricsOffset = 0 }
                        }
                    }
                }
                SettingsNote("Positive shows lyrics earlier. Bluetooth headphones usually need about +0.15 to +0.25 s.")
                ButtonRow {
                    Button { LyricsService.shared.reload(for: player.current, ytLyricsBrowseId: player.lyricsBrowseId) } label: { Label("Reload Lyrics", systemImage: "arrow.clockwise") }
                    ResetButton("Reset Lyrics Settings") { prefs.resetLyrics() }
                }
            }
        case .playback:
            SettingsCard("Playback") {
                SettingsToggle("Autoplay similar music when the queue ends", $player.autoplay)
                SettingsRow("Playback speed") {
                    PillMenu(selection: $player.playbackRate, options: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map { ($0, $0 == 1 ? "Normal" : String(format: "%g×", $0)) })
                }
                SettingsRow("Crossfade", detail: "The next song starts while this one fades out, so the two blend into each other (repeat one crossfades a song into its own start). A second player runs for the last 40 seconds of each song. Also in the player bar (♪→♪).") {
                    HStack(spacing: 10) {
                        Slider(value: $player.fadeSeconds, in: 0...12, step: 1).frame(width: 160)
                        Text(player.fadeSeconds > 0 ? "\(Int(player.fadeSeconds)) s" : "Off")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                    .orThemed { t in ThemedSlider(label: "Crossfade", value: $player.fadeSeconds, range: 0...12, step: 1, text: player.fadeSeconds > 0 ? "\(Int(player.fadeSeconds)) s" : "Off", t: t) }
                }
                SettingsToggle("Smart crossfade", $player.smartFade,
                               detail: "Songs from the same album run straight into each other, and short songs get a shorter crossfade.")
                    .disabled(player.fadeSeconds == 0)
                SettingsToggle("Remember queue and position after quitting", $prefs.rememberQueue)
                SettingsRow("Sleep timer") {
                    Menu(player.sleepAt.map { "Until \($0.formatted(date: .omitted, time: .shortened))" } ?? (player.sleepAtEndOfTrack ? "End of song" : "Off")) {
                        ForEach([5, 15, 30, 45, 60, 90], id: \.self) { m in Button("\(m) minutes") { player.setSleepTimer(minutes: m) } }
                        Button("When current song ends") { player.sleepAfterCurrentTrack() }
                        Divider()
                        Button("Off") { player.setSleepTimer(minutes: nil) }
                    }
                    .menuStyle(.button).buttonStyle(CapsuleButtonStyle(prominent: false)).menuIndicator(.hidden).fixedSize()
                }
                ButtonRow { Button { WebBridge.shared.reload() } label: { Label("Reload Player", systemImage: "arrow.clockwise") } }
                SettingsNote("Audio quality follows your YouTube Music account (Premium streams the higher quality).")
            }
        case .extensions:
            UserExtensionsSettings()
            SettingsCard("SponsorBlock") {
                SettingsToggle("Skip non-music sections", $prefs.sponsorBlock,
                               detail: "Uses the community SponsorBlock database to skip talking, skits, sponsor reads and other non-music parts of music videos. Only a short anonymous hash of the video is sent.")
                if prefs.sponsorBlock {
                    ForEach(Prefs.sponsorCategoryNames, id: \.0) { key, title in
                        SettingsToggle(title, Binding(get: { prefs.sponsorCategories.contains(key) },
                                                      set: { on in
                                                          if on { prefs.sponsorCategories.append(key) } else { prefs.sponsorCategories.removeAll { $0 == key } }
                                                      }), detail: "")
                            .padding(.leading, 18)
                    }
                }
            }
            SettingsCard("Equalizer") {
                // Apple's web engine hands Web Audio pure silence for YouTube's audio
                // stream (measured: peak level 0 while a song plays), so a Web Audio
                // equaliser can only mute the music. It's switched off for good.
                SettingsNote("Not available. Apple's web engine doesn't let apps reach YouTube's audio stream, so an equaliser here could only silence the music. Your Mac's own sound settings, or a system-wide equaliser app, still work with Encore.")
            }
            SettingsCard("Playback helpers") {
                SettingsToggle("Auto-skip disliked songs", $prefs.autoSkipDisliked,
                               detail: "If a song you've given a thumbs down comes up in a radio or mix, it's skipped automatically.")
            }
            SettingsCard("Also built in") {
                SettingsNote("Better Lyrics (word-synced karaoke lyrics) is built into Now Playing. Browser extensions can't be installed in this app because it's a native Mac app, not a browser; the most useful ones are built in here instead.")
            }
        case .home:
            SettingsCard("Home") {
                SettingsToggle("Show Speed Dial", $dial.visible)
                SettingsToggle("Add my last 3 played songs to Speed Dial", $dial.autoFill)
                SettingsToggle("Show mood chips (Relax, Energize…)", $prefs.showHomeChips)
            }
            SettingsCard("Hidden Home sections") {
                if prefs.hiddenHomeSections.isEmpty {
                    SettingsNote("Nothing hidden. On Home, hover a section's title and click Hide (or right-click it) to remove sections you don't want.")
                } else {
                    ForEach(prefs.hiddenHomeSections, id: \.self) { title in
                        SettingsRow(title, detail: "") {
                            Button("Show") { prefs.hiddenHomeSections.removeAll { $0 == title } }
                        }
                    }
                    ButtonRow { ResetButton("Show All Sections") { prefs.hiddenHomeSections = [] } }
                }
            }
            SettingsCard("Sidebar") {
                ButtonRow {
                    Button { model.editingSidebar = true } label: { Label("Customise Sidebar…", systemImage: "slider.horizontal.3") }
                    ResetButton("Reset Sidebar") { SidebarStore.shared.reset() }
                }
            }
        case .general:
            SettingsCard("General") {
                SettingsToggle("Show the Encore logo while starting up", $prefs.launchScreen)
                SettingsToggle("Show player in the menu bar", $prefs.showMenuBarPlayer)
                SettingsToggle("Notify when the song changes (while in background)", $prefs.notifyOnTrackChange)
                SettingsToggle("Single-key shortcuts (Space, M, J, L, R, S, +)", $prefs.singleKeyShortcuts)
                SettingsToggle("Swipe with two fingers to go back, drag Now Playing down to close it", $prefs.swipeGestures)
            }
            UpdatesSettings()
        case .shortcuts:
            ForEach([("Playback", [ShortcutAction.playPause, .next, .previous, .skipForward, .skipBack, .shuffle, .repeatMode, .like]),
                     ("Volume", [.volumeUp, .volumeDown, .mute]),
                     ("Navigation", [.nowPlaying, .queue, .miniPlayer, .search, .commandMenu, .toggleSidebar, .back, .forward, .settings])], id: \.0) { group, actions in
                SettingsCard(group) {
                    ForEach(actions) { a in
                        SettingsRow(a.title, detail: "") { ShortcutRecorder(action: a) }
                    }
                }
            }
            SettingsCard("Defaults") {
                SettingsNote("Plain keys (like Space or R) only work when you're not typing. ⌘M, ⌘W and ⌘Q always minimise, close and quit.")
                ButtonRow { ResetButton("Restore All Default Shortcuts") { ShortcutStore.shared.resetAll() } }
            }
        case .account:
            SettingsCard("Account") {
                if let a = model.account {
                    SettingsRow("Signed in as") { Text(a.name).foregroundStyle(.secondary) }
                    ButtonRow {
                        Button { Task { await model.refreshAccount() } } label: { Label("Refresh Library", systemImage: "arrow.clockwise") }
                        Button(role: .destructive) {
                            Task { await WebBridge.shared.signOut(); model.account = nil; model.playlists = []; model.signedIn = false }
                        } label: { Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right") }
                    }
                } else {
                    Button("Sign In…") { model.showSignIn = true }
                }
            }
            SettingsCard("Privacy & data") {
                SettingsNote("Your password is only entered on Google's page. The app runs sandboxed, uses HTTPS only, and keeps listening stats on this Mac.")
                ButtonRow {
                    Button {
                        ImageLoader.sharedCache.removeAllObjects()
                        try? FileManager.default.removeItem(at: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("images"))
                        cacheCleared = true
                    } label: { Label(cacheCleared ? "Image Cache Cleared" : "Clear Image Cache", systemImage: "photo.stack") }
                    .disabled(cacheCleared)
                    Button { PlayStats.shared.clear() } label: { Label("Clear Listening Stats", systemImage: "chart.bar.xaxis") }
                }
            }
        case .about:
            SettingsCard("\(AppInfo.name) \(AppInfo.version)") {
                SettingsNote("An unofficial, open-source client for YouTube Music. Not affiliated with, endorsed by or sponsored by Google or Apple. Playback uses YouTube's own player; lyrics from Better Lyrics, LRCLIB and YouTube Music.")
            }
        }
    }

    static let shortcuts: [(String, String)] = [
        ("Space", "Play / Pause"), ("⌘ →  /  ⌘ ←", "Next / Previous"), ("⌥⌘ →  /  ⌥⌘ ←", "Skip ±10 s"),
        ("⌘ ↑  /  ⌘ ↓", "Volume"), ("R", "Cycle repeat"), ("S", "Shuffle"), ("L", "Like"),
        ("⌘ L", "Now Playing"), ("⌥⌘ U", "Playing Next"), ("⇧⌘ M", "Mini Player"), ("⌘ F", "Search"),
        ("⌘ [  /  ⌘ ]", "Back / Forward"), ("⌃⌘ S", "Show / hide sidebar"), ("⌘ ,", "Settings"),
        ("⌘ M  /  ⌘ W  /  ⌘ Q", "Minimise / Close / Quit"),
    ]
}

/// Settings › Now Playing › animated covers, plus the MusicKit key they need.
private struct AnimatedCoverSettings: View {
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var motion = MotionArt.shared
    @State private var keyID = ""
    @State private var teamID = ""
    @State private var error: String?

    var body: some View {
        SettingsToggle("Animated covers", $prefs.animatedCovers,
                       detail: "The cover slowly drifts and catches the light. With your own MusicKit key from developer.apple.com, songs that have an Apple Music animated cover play it instead. Off when Reduce Motion is on.")
        if motion.hasKey {
            SettingsRow("MusicKit key", detail: "Added. It stays on this Mac and is only used to look up covers.") {
                Button("Remove key") { motion.setKey(nil) }.buttonStyle(CapsuleButtonStyle(prominent: false))
            }
        } else {
            SettingsRow("Key ID", detail: "Optional.") { TextField("10 characters", text: $keyID).textFieldStyle(.roundedBorder).frame(width: 180).orThemed { _ in TextField("10 characters", text: $keyID).modifier(ThemedField()) } }
            SettingsRow("Team ID") { TextField("10 characters", text: $teamID).textFieldStyle(.roundedBorder).frame(width: 180).orThemed { _ in TextField("10 characters", text: $teamID).modifier(ThemedField()) } }
            SettingsRow("Key file", detail: error ?? "The AuthKey_….p8 file you downloaded when you made the key.") {
                Button("Choose…", action: chooseKey).buttonStyle(CapsuleButtonStyle(prominent: true))
                    .disabled(keyID.trimmingCharacters(in: .whitespaces).isEmpty || teamID.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func chooseKey() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "p8") ?? .data]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let pem = try? String(contentsOf: url, encoding: .utf8) else { return }
        let key = MusicKitKey(keyID: keyID.trimmingCharacters(in: .whitespaces),
                              teamID: teamID.trimmingCharacters(in: .whitespaces), pem: pem)
        guard key.isValid else { error = "That file isn't a MusicKit key (.p8). Choose the AuthKey file from Apple."; return }
        error = nil
        motion.setKey(key)
        MotionArt.shared.update(for: PlayerController.shared.current, enabled: prefs.animatedCovers)
    }
}

/// Settings › General › Updates.
struct UpdatesSettings: View {
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var updater = Updater.shared

    private var statusText: String {
        switch updater.status {
        case .checking: return "Checking…"
        case .installing: return "Installing…"
        case .available: return updater.latest.map { "Version \($0.version) is available." } ?? ""
        case .upToDate: return "You're up to date."
        case .failed(let why): return why
        case .idle: return updater.lastChecked == nil ? "" : "You're up to date."
        }
    }

    var body: some View {
        SettingsCard("Updates") {
            SettingsRow("Version \(AppInfo.version)", detail: statusText.isEmpty ? nil : statusText) {
                HStack(spacing: 8) {
                    if updater.status == .available {
                        Button("Install and Relaunch") { updater.install(relaunch: true) }
                    }
                    Button("Check Now") { Task { await updater.check(userInitiated: true) } }
                        .disabled(updater.status == .checking || updater.status == .installing)
                }
            }
            SettingsToggle("Check for updates automatically", $prefs.autoCheckUpdates,
                           detail: "Looks for a new version on GitHub when the app opens and every few hours.")
            SettingsToggle("Install updates automatically", $prefs.autoInstallUpdates,
                           detail: "Downloads the update, checks it's genuine, replaces the old version and reopens. It waits until music isn't playing, or does it when you quit.")
            if prefs.autoInstallUpdates {
                SettingsRow("Install") {
                    PillMenu(selection: $prefs.autoInstallWhen, options: Prefs.AutoInstallWhen.allCases.map { ($0, $0.rawValue) })
                }
            }
        }
    }
}


/// Settings › Appearance › App Icon: pick the symbol and the look. Automatic follows
/// macOS: light or dark mode, and the icon style from System Settings › Appearance.
struct AppIconSettings: View {
    @ObservedObject private var prefs = Prefs.shared
    @State private var systemTick = 0   // re-render previews when macOS's look changes

    static func styleHelp(_ style: Prefs.AppIconStyle) -> String {
        style == .automatic ? "Matches macOS: light or dark mode, and the icon style in System Settings › Appearance (Default, Dark, Clear or Tinted)."
            : "The Dock shows this while the app is open; Finder keeps the standard icon."
    }

    var body: some View {
        SettingsCard("App icon") {
            HStack(spacing: 14) {
                ForEach(IconSymbol.allCases) { symbol in
                    let on = prefs.appIconSymbol == symbol
                    Button { withAnimation(.spring(duration: 0.3)) { prefs.appIconSymbol = symbol } } label: {
                        VStack(spacing: 6) {
                            IconPreview(symbol: symbol, look: AppIcon.look(for: prefs.appIconStyle, symbol: symbol), tick: systemTick)
                                .frame(width: 76, height: 76)
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(Color.accentColor.opacity(on ? 0.18 : 0)))
                                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.accentColor.opacity(on ? 0.9 : 0), lineWidth: 2))
                            Text(symbol.rawValue).font(.system(size: 11.5, weight: on ? .semibold : .regular))
                                .foregroundStyle(on ? .primary : .secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(symbol.rawValue) icon")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            SettingsRow("Style", detail: Self.styleHelp(prefs.appIconStyle)) {
                PillPicker(selection: $prefs.appIconStyle, options: Prefs.AppIconStyle.allCases.map { ($0, $0.rawValue, nil) })
            }
        }
        .onReceive(DistributedNotificationCenter.default().publisher(for: .init("AppleInterfaceThemeChangedNotification"))) { _ in systemTick += 1 }
        .onReceive(DistributedNotificationCenter.default().publisher(for: .init("AppleColorPreferencesChangedNotification"))) { _ in systemTick += 1 }
    }
}

/// One icon, rendered off the main thread.
struct IconPreview: View {
    let symbol: IconSymbol
    let look: IconLook
    let tick: Int
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image { Image(nsImage: image).resizable().interpolation(.high) }
        }
        .task(id: "\(symbol.rawValue)-\(look.rawValue)-\(tick)") {
            let tint = AppIcon.tint
            let (s, l) = (symbol, look)
            let img = await Task.detached(priority: .userInitiated) { IconArt.nsImage(symbol: s, look: l, size: 160, tint: tint) }.value
            withAnimation(.easeOut(duration: 0.15)) { image = img }
        }
    }
}
