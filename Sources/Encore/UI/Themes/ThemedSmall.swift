// The small and special screens of the themes: starting up, signing in, the mini player, the menu bar player and the lock screen.
// Each shows the design's own drawing (`launch`, `tile`, `tall`, `strip`, `menu`, `land`) and adds what the app needs around it.

import SwiftUI

// MARK: - Starting and signing in

/// While Encore starts: the design's own screen on the page colour.
struct ThemedLaunch: View {
    @State private var shown = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let d = look.design(scheme)
        GeometryReader { g in
            ZStack { PageBackground(t: d.t); d.launch(g.size.width, g.size.height).opacity(shown ? 1 : 0) }.frame(width: g.size.width, height: g.size.height)
        }
        .paint(d.t.ink).ignoresSafeArea().onAppear { withAnimation(.easeOut(duration: 0.3)) { shown = true } }
    }
}

/// The first thing a new user sees: a welcome at the left, three columns of covers at the right. Google's own page opens for the password.
struct ThemedWelcome: View {
    let signIn: () -> Void
    let later: () -> Void
    @EnvironmentObject private var model: AppModel
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, d = look.design(scheme)
            let left = clamp(400, w * 0.44, 640), side = max(40, (w - left - 20) / 2.6), x = clamp(36, w * 0.05, 80)
            Board(w: w, h: h) {
                d.t.page.color.background(WindowDragArea())
                covers(d, side).at(left + 20, 20 - side * 0.5).allowsHitTesting(false).accessibilityHidden(true)
                LinearGradient(stops: [.init(color: d.t.page.color, location: 0.82), .init(color: d.t.page.color.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)
                    .at(0, 0, w: left + 40, h: h).allowsHitTesting(false)
                words(d.t, clamp(46, left * 0.125, 80)).at(x, 0, w: left - x - 20, h: h, .leading)
            }
            .clipped().letters(14).paint(d.t.ink)
        }
        .ignoresSafeArea()
    }

    /// Three columns of the theme's own covers, each starting at another height.
    private func covers(_ d: ThemeDesign, _ s: CGFloat) -> some View {
        let items = model.welcomeItems, starts = [0, -0.45, 0.12]
        return HStack(alignment: .top, spacing: s * 0.14) {
            ForEach(0..<3, id: \.self) { c in
                VStack(spacing: s * 0.14) {
                    ForEach(0..<8, id: \.self) { r in if items.isEmpty { d.tile(nil, s, r + c * 3) } else { d.piece(items[(c * 8 + r) % items.count], s, r + c * 3) } }
                }
                .padding(.top, s * starts[c])
            }
        }
        .fixedSize()
    }

    private func words(_ t: Tones, _ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) { AppMark(size: 46); Text("Encore").letters(21, .bold) }.padding(.bottom, 22)
            VStack(alignment: .leading, spacing: size * 0.03) { Poster("Welcome to", size); Poster("Encore", size) }
                .accessibilityElement(children: .ignore).accessibilityLabel("Welcome to Encore").accessibilityAddTraits(.isHeader)
            Text("YouTube Music, made for the Mac. Sign in to bring your library, playlists, likes and mixes.").letters(17).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 430, alignment: .leading).padding(.top, 18).padding(.bottom, 24)
            HStack(spacing: 10) {
                Pill(title: "Continue with Google", fill: t.ink, text: t.page.color, action: signIn).keyboardShortcut(.defaultAction)
                Pill(title: "Not now", fill: t.soft, text: t.ink, action: later).keyboardShortcut(.cancelAction)
            }
            HStack(alignment: .top, spacing: 9) { Icon("lock", 17); Text("You sign in on Google's own page. Encore never sees your password.").letters(13).fixedSize(horizontal: false, vertical: true) }
                .foregroundStyle(t.dim).frame(maxWidth: 400, alignment: .leading).padding(.top, 22)
        }
    }
}

// MARK: - Mini player

/// The mini player's card: tall, or a strip. The window around it is MiniPlayerView's.
struct ThemedMini: View {
    let close: () -> Void
    let minimise: () -> Void
    let expand: () -> Void
    @AppStorage("miniPlayerStrip") private var strip = false
    @State private var hover = false
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let d = look.design(scheme), lights = strip ? CGPoint(x: 10, y: 8) : d.miniLights
        NowReader { c in strip ? d.strip(c) : d.tall(c) }
            .letters(14)
            // One shadow for the whole card, not one under every letter. It must end within MiniPlayer.shadowMargin:
            // a larger one is cut off by the window, and shows as a dark rectangle around the card.
            .compositingGroup().shadow(color: .black.opacity(0.36), radius: 6, y: 3)
            .overlay(alignment: .topLeading) {
                // Always there on the tall card; the strip has room for them only while the pointer is on it.
                buttons.opacity(!strip || hover ? 1 : 0.001).padding(.leading, lights.x).padding(.top, lights.y)
            }
            .contentShape(Rectangle()).onHover { h in withAnimation(.easeOut(duration: 0.14)) { hover = h } }
            .contextMenu {
                Button(strip ? "Make it tall" : "Make it a strip") { strip.toggle() }
                Button("Open full player", action: expand)
                Button("Close", action: close)
            }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            MiniWindowButtons(close: close, minimize: minimise, expand: expand, size: 12, gap: 8)
            if hover {
                Button { strip.toggle() } label: { Icon(strip ? "down" : "list", 13).foregroundStyle(.white).frame(width: 16, height: 14).contentShape(Rectangle()) }
                    .buttonStyle(Lively()).help(strip ? "Make it tall" : "Make it a strip").accessibilityLabel(strip ? "Make it tall" : "Make it a strip")
            }
        }
        .padding(.horizontal, 8).frame(height: 24).background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Lies behind a time line of a design's own, so that dragging on it moves the song and not the mini player's window.
struct KeepsPress: NSViewRepresentable {
    final class Mark: NSView {}
    func makeNSView(context: Context) -> Mark { Mark() }
    func updateNSView(_ v: Mark, context: Context) {}
}

// MARK: - Menu bar player

/// What differs from theme to theme in the menu bar player.
@MainActor
private struct MenuLook {
    var back: AnyShapeStyle, text: Color
    var disc: Color, sign: Color
    var radius: CGFloat = 22
    /// How round the small covers are.
    var thumb: CGFloat = 9

    init(_ theme: AppTheme, _ t: Tones, _ cover: NSColor) {
        let tone = t.paleBody(cover)
        back = AnyShapeStyle(tone.color); text = t.ink; disc = t.ink; sign = t.page.color
        switch theme {
        case .headliner, .sticker, .sampler: disc = t.pill.color; sign = .ink
        case .bubble: disc = t.pill.color; sign = .ink; radius = 34; thumb = 18
        case .setlist: disc = t.dark ? t.pill.color : t.deep.color; sign = t.dark ? .ink : .white
        case .flyer: text = t.on(tone); disc = t.on(tone); sign = tone.color; radius = 10; thumb = 0
        case .backstage:
            let c = t.calm(t.deep, 0.11)
            back = AnyShapeStyle(LinearGradient(stops: [.init(color: c.color, location: 0.55), .init(color: c.mixed(with: .black, 0.22).color, location: 1)], startPoint: .top, endPoint: .bottom))
            text = .white; disc = .white; sign = .ink; radius = 26
        case .vinyl:
            disc = t.pill.color; sign = .ink
            back = AnyShapeStyle(LinearGradient(stops: [.init(color: tone.mixed(with: .white, t.dark ? 0.1 : 0.5).color, location: 0), .init(color: tone.color, location: 0.55), .init(color: tone.mixed(with: .black, 0.1).color, location: 1)], startPoint: .top, endPoint: .bottom))
        default: break
        }
    }
}

/// The player in the menu bar: the design's own top, then the controls and the next two songs.
struct ThemedMenuPlayer: View {
    let open: () -> Void
    @EnvironmentObject private var player: PlayerController
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    /// How round the window is, for the window itself.
    static func radius(_ theme: AppTheme) -> CGFloat { theme == .bubble ? 34 : theme == .flyer ? 10 : theme == .backstage ? 26 : 22 }

    var body: some View {
        let d = look.design(scheme)
        NowReader { c in
            let m = MenuLook(look.theme, d.t, c.cover)
            VStack(spacing: 0) { d.menu(c); controls(m) }
                .frame(width: 340).background(m.back).letters(14).paint(m.text)
                .clipShape(RoundedRectangle(cornerRadius: m.radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: m.radius, style: .continuous).strokeBorder(d.t.dark ? .white.opacity(0.12) : .black.opacity(0.08), lineWidth: 1))
        }
    }

    private func controls(_ m: MenuLook) -> some View {
        VStack(spacing: 0) {
            look.design(scheme).menuTime(304)
            HStack { SongTime(); Spacer(); SongTime(left: true) }.letters(12, .semibold).frame(height: 28)
            HStack {
                PlayerButton(job: .shuffle, size: 28, glyph: 19); Spacer()
                if let keys = look.design(scheme).menuKeys { keys } else { Trio(s: 48, fill: m.disc, sign: m.sign, gap: 7) }
                Spacer()
                PlayerButton(job: .repeats, size: 28, glyph: 19)
            }
            .frame(height: 48)
            HStack(spacing: 8) { Loudness(h: 7, glyph: 19, faint: 0.22); PlayerButton(job: .like, size: 26, glyph: 18) }.frame(height: 42)
            queue(m)
            HStack(spacing: 8) {
                button("Open \(AppInfo.name)", m, wide: true, open)
                button("Quit", m) { NSApp.terminate(nil) }
            }
            .padding(.top, 10)
        }
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 16)
    }

    private func button(_ title: String, _ m: MenuLook, wide: Bool = false, _ action: @escaping () -> Void) -> some View {
        Pill(title: title, fill: m.text.opacity(0.12), text: m.text, small: true, wide: wide, action: action)
    }

    /// The next two songs; a click plays one.
    @ViewBuilder private func queue(_ m: MenuLook) -> some View {
        let next = Array(player.upNext.prefix(2))
        if !next.isEmpty {
            Rectangle().fill(m.text.opacity(0.16)).frame(height: 1).padding(.top, 4).padding(.bottom, 9)
            ForEach(next) { track in
                Button { player.jump(to: track) } label: {
                    HStack(spacing: 11) {
                        Cover(track.thumbnail, 36, radius: m.thumb)
                        VStack(alignment: .leading, spacing: 0) { Text(track.title).letters(14, .semibold).lineLimit(1); Text(track.artistLine).letters(12.5).opacity(0.85).lineLimit(1) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let d = track.duration { Text(formatTime(d)).letters(12.5).monospacedDigit() }
                    }
                    .frame(height: 48).contentShape(Rectangle())
                }
                .buttonStyle(Lively())
            }
        }
    }
}

// MARK: - Lock screen

/// The song on the lock screen, as the design draws it. A click on the card shows the cover full screen; another goes back.
struct ThemedLock<Backdrop: View, Clock: View, Output: View>: View {
    @Binding var expanded: Bool
    let backdrop: Backdrop
    let clock: Clock
    /// Chooses where the music plays.
    let output: Output
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, d = look.design(scheme)
            // The cards are up to 640 x 324; half the screen's height is free between the clock and the password.
            let u = min(w / 1290, h / 810) * (expanded ? 0.6 : 1)
            ZStack {
                if expanded { backdrop.ignoresSafeArea().transition(.opacity); clock.position(x: w / 2, y: h * 0.14).transition(.opacity) }
                NowReader { c in
                    VStack(spacing: 16) {
                        if expanded { Cover(c.url, h * 0.3, radius: 18).shadow(color: .black.opacity(0.4), radius: 24, y: 12).onTapGesture(perform: toggle).transition(.opacity) }
                        d.land(c).letters(14).fixedSize().scaleEffect(u).frame(width: 640 * u, height: 324 * u)
                            .contentShape(Rectangle()).onTapGesture(perform: toggle)
                            .accessibilityAction(named: expanded ? "Back to the normal lock screen" : "Show the cover full screen", toggle)
                        output.frame(width: 34, height: 34).background(.black.opacity(0.3), in: Circle())
                    }
                }
                .position(x: w / 2, y: h * 0.545)
            }
        }
    }

    private func toggle() { withAnimation(.spring(duration: 0.5, bounce: 0)) { expanded.toggle() } }
}
