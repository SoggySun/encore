// The working parts of the themed players: time line, buttons, volume. Every theme arranges and colours these.
// They take the text colour around them (`.paint(colour)`).

import SwiftUI

/// The time line. Drag anywhere on it to move through the song.
struct TimeLine: View {
    /// How thick it is, and how large its handle is (0: no handle until the pointer comes).
    var h: CGFloat = 10
    var knob: CGFloat = 0
    var faint: Double = 0.2
    /// Corners of the line; nil makes them round.
    var square = false
    /// The played part, when it isn't in the text colour.
    var played: Color? = nil
    @Environment(\.paint) private var paint
    @Environment(\.self) private var environment
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var clock: PlaybackClock
    @State private var dragged: Double?
    @State private var hover = false

    var body: some View {
        GeometryReader { g in
            let w = max(g.size.width, 1), length = clock.duration
            let part = length > 0 ? clamp(0, (dragged ?? clock.now()) / length, 1) : 0
            let moves = player.isPlaying && length > 0 && dragged == nil
            let colour = NSColor(cgColor: (played ?? paint).resolve(in: environment).cgColor) ?? .white
            let track = NSColor(cgColor: paint.resolve(in: environment).cgColor) ?? .white
            ZStack(alignment: .leading) {
                CAProgressBar(fraction: part, perSecond: moves ? clock.rate / length : 0, syncTick: Int(clock.time) &+ clock.epoch,
                              trackColor: track.withAlphaComponent(faint), fillColor: colour)
                    .frame(height: h).clipShape(RoundedRectangle(cornerRadius: square ? 0 : h / 2))
                let size = hover || dragged != nil ? max(knob, h + 6) : knob
                if size > 0 {
                    GlidingKnob(fraction: part, perSecond: moves ? clock.rate / length : 0, syncTick: Int(clock.time) &+ clock.epoch, size: size, colour: colour)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { dragged = clamp(0, $0.location.x / w, 1) * length }
                .onEnded { _ in if let d = dragged { player.seek(to: d) }; dragged = nil })
            .onHover { hover = $0 }
        }
        .frame(height: max(h, knob, 16))
        .padding(.vertical, -(max(h, knob, 16) - h) / 2)
        .accessibilityElement().accessibilityLabel("Position in song")
        .accessibilityValue("\(formatTime(clock.time)) of \(formatTime(clock.duration))")
        .accessibilityAdjustableAction { player.skip(by: $0 == .increment ? 10 : -10) }
    }
}

/// The round knob of a slider, or of a ring around a cover, that moves on with the song. Core Animation moves it:
/// a SwiftUI `TimelineView` here made the app lay out its whole window for every frame of the screen.
struct GlidingKnob: NSViewRepresentable {
    /// How far the song is (0 to 1), and how much of it passes in a second.
    var fraction: Double, perSecond: Double
    /// Changes once a second, so the knob never drifts away from the sound.
    var syncTick: Int
    var size: CGFloat
    var colour: NSColor
    /// For a ring: its radius, the width of its line and the colour of the part already played.
    var ring: (r: CGFloat, line: CGFloat, played: NSColor)? = nil

    final class KnobView: NSView {
        let played = CAShapeLayer(), arm = CALayer(), knob = CALayer()
        var now: GlidingKnob?
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            played.fillColor = nil; played.lineCap = .round
            arm.addSublayer(knob)
            layer?.addSublayer(played); layer?.addSublayer(arm)
        }
        required init?(coder: NSCoder) { fatalError() }
        // Display only: clicks go to the gesture around it.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func layout() { super.layout(); apply() }

        func apply() {
            guard let now else { return }
            let f = clamp(0, CGFloat(now.fraction), 1), middle = CGPoint(x: bounds.midX, y: bounds.midY)
            CATransaction.begin(); CATransaction.setDisableActions(true)
            knob.bounds = CGRect(x: 0, y: 0, width: now.size, height: now.size)
            knob.cornerRadius = now.size / 2
            knob.backgroundColor = now.colour.cgColor
            if let ring = now.ring {
                // From the top, the way a clock goes.
                let path = CGMutablePath()
                path.addArc(center: middle, radius: ring.r, startAngle: .pi / 2, endAngle: -1.5 * .pi, clockwise: true)
                played.path = path
                played.lineWidth = ring.line
                played.strokeColor = ring.played.cgColor
                played.isHidden = f <= 0
                arm.position = middle
                knob.position = CGPoint(x: 0, y: ring.r)
                glide(played, "strokeEnd", from: f, to: 1)
                glide(arm, "transform.rotation.z", from: -2 * .pi * f, to: -2 * .pi)
            } else {
                knob.position = CGPoint(x: 0, y: middle.y)
                glide(knob, "position.x", from: bounds.width * f, to: bounds.width)
            }
            CATransaction.commit()
        }

        /// Puts a value where the song is now, and lets it run on to the end of the song.
        private func glide(_ layer: CALayer, _ key: String, from: CGFloat, to: CGFloat) {
            layer.removeAnimation(forKey: "glide")
            layer.setValue(from, forKeyPath: key)
            guard let now, now.perSecond > 0, now.fraction < 1, bounds.width > 0 else { return }
            let a = CABasicAnimation(keyPath: key)
            a.fromValue = from; a.toValue = to
            a.duration = (1 - now.fraction) / now.perSecond
            a.fillMode = .forwards; a.isRemovedOnCompletion = false
            layer.add(a, forKey: "glide")
        }
    }

    func makeNSView(context: Context) -> KnobView { KnobView() }
    func updateNSView(_ v: KnobView, context: Context) { v.now = self; v.apply() }
}

/// How far the song is, or how much is left.
struct SongTime: View {
    var left = false
    @EnvironmentObject private var clock: PlaybackClock
    var body: some View {
        Text(left ? "-" + formatTime(max(0, clock.duration - clock.time)) : formatTime(clock.time)).monospacedDigit().lineLimit(1).fixedSize()
    }
}

/// Play or pause: a coloured disc with a dark or light sign.
struct PlayDisc: View {
    let size: CGFloat
    let fill: Color, sign: Color
    var shadow = false
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        Button { player.togglePlayPause() } label: {
            ZStack {
                let waits = player.isBuffering && player.isPlaying
                Icon(player.isPlaying ? "pause" : "play", size * 0.46).offset(x: player.isPlaying ? 0 : size * 0.03).opacity(waits ? 0 : 1)
                if waits { ProgressView().controlSize(.small) }
            }
            .foregroundStyle(sign).frame(width: size, height: size).background(fill, in: Circle()).contentShape(Circle())
            .shadow(color: .black.opacity(shadow ? 0.26 : 0), radius: 11, y: 8)
        }
        .buttonStyle(Lively(grows: 1.03)).disabled(player.current == nil).accessibilityLabel(player.isPlaying ? "Pause" : "Play")
        .help(player.isPlaying ? "Pause" : "Play")
    }
}

/// The other buttons of a player, each doing its job wherever it stands.
struct PlayerButton: View {
    enum Job { case shuffle, previous, next, repeats, like, add, lyrics, queue, more }
    let job: Job
    let size: CGFloat
    var glyph: CGFloat = 18
    var fill: Color = .clear
    /// The colour while it is on.
    var on: Color? = nil
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var screen = PlayerScreen.shared

    var body: some View {
        switch job {
        case .shuffle: button("shuf", player.shuffle ? "Shuffle: On" : "Shuffle", lit: player.shuffle) { player.toggleShuffle() }
        case .previous: button("prev", "Previous") { player.previous() }
        case .next: button("next", "Next") { player.next() }
        case .repeats: button(player.repeatMode == .one ? "rep1" : "rep", "Repeat: \(player.repeatMode.rawValue.capitalized)", lit: player.repeatMode != .off) { player.repeatMode = player.repeatMode.next }
        case .like: button("like", player.likeStatus == .like ? "Remove like" : "Like", lit: player.likeStatus == .like, dot: false) { player.toggleLike() }
        case .lyrics: button("lyr", "Lyrics", lit: model.showNowPlaying && screen.view == .lyrics) { screen.toggle(.lyrics) }
        case .queue: button("q", "Up next", lit: model.showNowPlaying && screen.view == .queue) { screen.toggle(.queue) }
        case .add:
            Menu { if let i = player.current?.asItem { AddToPlaylist(item: i) } } label: { face("plus") }
                .menuStyle(.button).buttonStyle(Lively(grows: 1.06)).menuIndicator(.hidden).fixedSize().help("Add to playlist").accessibilityLabel("Add to playlist")
        case .more:
            Menu { if let i = player.current?.asItem { ItemMenu(item: i) } } label: { face("more") }
                .menuStyle(.button).buttonStyle(Lively(grows: 1.06)).menuIndicator(.hidden).fixedSize().help("More").accessibilityLabel("More")
        }
    }

    private func face(_ icon: String) -> some View {
        Icon(icon, glyph).frame(width: size, height: size).background(fill, in: Circle()).contentShape(Circle())
    }

    private func button(_ icon: String, _ name: String, lit: Bool = false, dot: Bool = true, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            face(icon)
                .overlay(alignment: .bottom) { if lit, dot { Circle().frame(width: 4, height: 4).offset(y: fill == .clear ? (size - glyph) / -2 + 6 : -4) } }
                .modifier(Lit(colour: lit ? on : nil))
        }
        .buttonStyle(Lively(grows: 1.06)).accessibilityLabel(name).help(name)
    }

    private struct Lit: ViewModifier {
        let colour: Color?
        func body(content: Content) -> some View { if let colour { content.foregroundStyle(colour) } else { content } }
    }
}

/// Loudness: a speaker and a bar to drag. It also follows the scroll wheel.
struct Loudness: View {
    var h: CGFloat = 8
    var glyph: CGFloat = 21
    var gap: CGFloat = 11
    var faint: Double = 0.2
    @Environment(\.paint) private var paint
    @EnvironmentObject private var player: PlayerController
    @State private var live: Double?
    @State private var send: Task<Void, Never>?

    private func set(_ v: Double) {
        let v = clamp(0, v, 100)
        if player.muted { player.toggleMute() }
        live = v; send?.cancel()
        send = Task { try? await Task.sleep(nanoseconds: 90_000_000); if !Task.isCancelled { player.volume = v; live = nil } }
    }

    var body: some View {
        let level = player.muted ? 0 : (live ?? player.volume) / 100
        HStack(spacing: gap) {
            Button { player.toggleMute() } label: { Icon("vol", glyph).opacity(level == 0 ? 0.45 : 1).contentShape(Rectangle()) }
                .buttonStyle(Lively()).help(player.muted ? "Unmute" : "Mute").accessibilityLabel(player.muted ? "Unmute" : "Mute")
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(paint.opacity(faint)); Capsule().fill(paint).frame(width: g.size.width * level)
                }
                .frame(height: h).frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { set($0.location.x / max(g.size.width, 1) * 100) })
            }
            .frame(height: max(h, 20))
        }
        .background(ScrollWheelCatcher { set((live ?? player.volume) + $0) })
        .accessibilityElement(children: .combine).accessibilityLabel("Volume").accessibilityValue("\(Int(level * 100))%")
        .accessibilityAdjustableAction { set(player.volume + ($0 == .increment ? 8 : -8)) }
    }
}

// MARK: - The full-screen player

/// Which of its three views the full-screen player shows.
@MainActor
final class PlayerScreen: ObservableObject {
    static let shared = PlayerScreen()
    enum View: String, CaseIterable { case playing = "Playing", lyrics = "Lyrics", queue = "Up next" }
    @Published var view: View = .playing

    /// Opens a view, or closes the player when that view shows already.
    func toggle(_ v: View) {
        let model = AppModel.shared
        withAnimation(.spring(duration: 0.35, bounce: 0)) {
            if model.showNowPlaying, view == v { model.showNowPlaying = false } else { view = v; model.showNowPlaying = true }
        }
    }
}

/// The top row: close, the three views, more. `middle`: where the views stand, counted from the left.
struct PlayerTop: View {
    let w: CGFloat
    var middle: CGFloat? = nil
    /// The colour at the right end, when the background changes there.
    var right: Color? = nil
    @Environment(\.paint) private var paint
    @EnvironmentObject private var player: PlayerController
    @ObservedObject private var screen = PlayerScreen.shared
    var body: some View {
        Board(w: w, h: 64) {
            WindowDragArea().at(0, 0, w: w, h: 64)
            RoundButton(icon: "down", label: "Close", fill: paint.opacity(0.13), size: 32) { withAnimation(.spring(duration: 0.3)) { AppModel.shared.showNowPlaying = false } }
                .at(96, 16)
            HStack(spacing: 0) {
                ForEach(PlayerScreen.View.allCases, id: \.self) { v in
                    Button { withAnimation(.easeInOut(duration: 0.25)) { if player.videoMode { player.setVideoMode(false) }; screen.view = v } } label: {
                        Text(v.rawValue).letters(13, .semibold).fixedSize().padding(.horizontal, 14).frame(height: 30)
                            .background(screen.view == v ? paint.opacity(0.2) : .clear, in: Capsule()).contentShape(Capsule())
                    }
                    .buttonStyle(Lively()).accessibilityAddTraits(screen.view == v ? .isSelected : [])
                }
            }
            .padding(3).background(paint.opacity(0.12), in: Capsule())
            .frame(width: 320).at((middle ?? w / 2) - 160, 14, w: 320, h: 36, .center)
            HStack(spacing: 8) {
                RoundButton(icon: "video", label: player.videoMode ? "Show the cover" : "Show the video", fill: (right ?? paint).opacity(player.videoMode ? 0.3 : 0.13), size: 32) { player.setVideoMode(!player.videoMode) }
                PlayerButton(job: .more, size: 32, fill: (right ?? paint).opacity(0.13))
            }
            .paint(right ?? paint).at(w - 94, 16)
        }
    }
}

/// The large controls: a thick time line, round buttons, like and volume. They stand on clear glass.
struct BigBoard: View {
    let W: CGFloat
    /// Colours of the big round button.
    let fill: Color, sign: Color
    var u: CGFloat = 1.12
    let t: Tones
    /// Off where the controls lie on a panel of the theme's own.
    var glass = true
    @Environment(\.paint) private var paint

    static func height(_ W: CGFloat, u: CGFloat = 1.12) -> CGFloat { 36 + 12 + 78 * min(u, W / 312) + (W > 660 ? 0 : 60) }

    var body: some View {
        let wide = W > 660, u = min(self.u, W / 312)
        VStack(spacing: 0) {
            BigTime()
            HStack(spacing: 0) {
                if wide {
                    HStack(spacing: 9) { orb(.like, 44); orb(.add, 44) }.frame(width: 150, alignment: .leading)
                    Spacer(minLength: 0)
                }
                BigKeys(W: W, fill: fill, sign: sign, u: self.u)
                if wide { Spacer(minLength: 0); Loudness().frame(width: 150) }
            }
            .padding(.top, 12)
            if !wide {
                HStack(spacing: 12 * u) {
                    orb(.like, max(36, 44 * u)); orb(.add, max(36, 44 * u))
                    Loudness(glyph: 22, gap: 12).padding(.leading, 6)
                }
                .frame(width: 318 * u).padding(.top, 16)
            }
        }
        .frame(width: W, height: Self.height(W, u: self.u), alignment: .top)
        .background { if glass { Color.clear.padding(.horizontal, -20).padding(.vertical, -15).background { GlassSheet(t: t) } } }
    }

    private func orb(_ job: PlayerButton.Job, _ s: CGFloat) -> some View { PlayerButton(job: job, size: s, glyph: s * 0.42, fill: paint.opacity(0.12)) }

    private struct GlassSheet: View {
        let t: Tones
        var body: some View { Color.clear.liquidGlass(34, t, tint: 0).padding(.horizontal, -20).padding(.vertical, -15) }
    }
}

/// The thick time line with the times under it.
struct BigTime: View {
    var h: CGFloat = 10
    var body: some View {
        VStack(spacing: 9) {
            TimeLine(h: h)
            HStack { SongTime(); Spacer(); SongTime(left: true) }.font(.system(size: 13, weight: .semibold))
        }
    }
}

/// Shuffle, previous, play, next, repeat.
struct BigKeys: View {
    var W: CGFloat = 999
    let fill: Color, sign: Color
    var u: CGFloat = 1.12
    @Environment(\.paint) private var paint
    var body: some View {
        let u = min(self.u, W / 312)
        HStack(spacing: 10 * u) {
            orb(.shuffle, 44 * u, 0.42); orb(.previous, 56 * u, 0.44)
            PlayDisc(size: 78 * u, fill: fill, sign: sign, shadow: true)
            orb(.next, 56 * u, 0.44); orb(.repeats, 44 * u, 0.42)
        }
    }
    private func orb(_ job: PlayerButton.Job, _ s: CGFloat, _ z: CGFloat) -> some View { PlayerButton(job: job, size: s, glyph: s * z, fill: paint.opacity(0.12)) }
}

/// Smaller controls in one block: time line with the times beside it, the five buttons, like and volume.
struct ControlBoard: View {
    let W: CGFloat
    let fill: Color, sign: Color
    var s: CGFloat = 64, m: CGFloat = 18
    static func height(_ W: CGFloat, s: CGFloat = 64, m: CGFloat = 18) -> CGFloat { 16 + m + s + (W > 540 ? 0 : m + 21) }
    var body: some View {
        let wide = W > 540
        VStack(spacing: m) {
            HStack(spacing: 13) { SongTime(); TimeLine(h: 6, knob: 16, faint: 0.25); SongTime(left: true) }.font(.system(size: 13, weight: .semibold)).frame(height: 16)
            HStack(spacing: 0) {
                if wide { likes; Spacer(minLength: 0) }
                Keys(s: min(s, W / 4.1), fill: fill, sign: sign)
                if wide { Spacer(minLength: 0); Loudness(h: 5, glyph: 20, gap: 10, faint: 0.25).frame(width: 130) }
            }
            if !wide { HStack { likes; Spacer(); Loudness(h: 5, glyph: 20, gap: 10, faint: 0.25).frame(width: 130) }.frame(height: 21) }
        }
        .frame(width: W)
    }
    private var likes: some View { HStack(spacing: 11) { PlayerButton(job: .like, size: 28, glyph: 21); PlayerButton(job: .add, size: 28, glyph: 21) }.frame(width: 130, alignment: .leading) }
}

/// The five buttons in a plain row.
struct Keys: View {
    var s: CGFloat = 64
    var gap: CGFloat? = nil
    let fill: Color, sign: Color
    var body: some View {
        HStack(spacing: gap ?? s * 0.36) {
            PlayerButton(job: .shuffle, size: s * 0.33, glyph: s * 0.33); PlayerButton(job: .previous, size: s * 0.44, glyph: s * 0.44)
            PlayDisc(size: s, fill: fill, sign: sign)
            PlayerButton(job: .next, size: s * 0.44, glyph: s * 0.44); PlayerButton(job: .repeats, size: s * 0.33, glyph: s * 0.33)
        }
    }
}

/// Previous, play, next, for the small players. `more` puts like and add at the ends.
struct Trio: View {
    let s: CGFloat
    let fill: Color, sign: Color
    var gap: CGFloat? = nil
    var more = false
    var body: some View {
        let side = max(28, s * 0.76)
        HStack(spacing: gap ?? s * 0.14) {
            if more { PlayerButton(job: .like, size: side, glyph: s * 0.4); Spacer(minLength: 0) }
            PlayerButton(job: .previous, size: side, glyph: s * 0.5)
            if more { Spacer(minLength: 0) }
            PlayDisc(size: s, fill: fill, sign: sign)
            if more { Spacer(minLength: 0) }
            PlayerButton(job: .next, size: side, glyph: s * 0.5)
            if more { Spacer(minLength: 0); PlayerButton(job: .add, size: side, glyph: s * 0.42) }
        }
        .frame(maxWidth: more ? .infinity : nil)
    }
}

/// The list of your playlists, to put a song in one.
struct AddToPlaylist: View {
    let item: MediaItem
    var body: some View {
        if let v = item.videoId {
            Button("New Playlist…") { AppModel.shared.newPlaylistFor = [v] }
            Divider()
            ForEach(AppModel.shared.playlists) { p in Button(p.title) { AppModel.shared.addToPlaylist(p, videoIds: [v]) } }
        }
    }
}
