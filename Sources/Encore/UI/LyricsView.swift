// The lyrics beside the cover: which lines show, scrolling, blur. The letters
// of the line being sung are drawn in KaraokeLayer.swift.

import SwiftUI
import AppKit
import Combine

// MARK: - Lyrics

struct LyricsPane: View {
    let state: LyricsService.State
    var body: some View {
        switch state {
        case .idle, .unavailable:
            UpNextPanel()
        case .loading:
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(let l):
            if l.synced { SyncedLyricsView(lyrics: l) } else { PlainLyricsView(lyrics: l) }
        }
    }
}

private let fadeMask = LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.1),
                                             .init(color: .black, location: 0.84), .init(color: .clear, location: 1)],
                                      startPoint: .top, endPoint: .bottom)

struct PlainLyricsView: View {
    let lyrics: Lyrics
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(lyrics.lines) { line in
                    Text(line.text.isEmpty ? " " : line.text)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white.opacity(0.82))
                }
                Text("Lyrics: \(lyrics.source) · not time-synced").font(.system(size: 11)).foregroundStyle(.white.opacity(0.4)).padding(.top, 20)
            }
            .padding(.vertical, 60)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
        }
        .mask(fadeMask)
    }
}

/// Lyric display settings, snapshotted from Prefs so rows can be cheaply compared.
struct LyricLook: Equatable {
    var size: Double
    var center: Bool
    var blur: Bool
    var glow: Bool
    var lift: Bool
    var particles: Bool
    var style: Prefs.LyricsStyle
    var offset: Double
    var font: Font { .system(size: size, weight: .bold) }

    @MainActor static var current: LyricLook {
        let p = Prefs.shared
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        return LyricLook(size: p.lyricsSize, center: p.lyricsAlign == .center, blur: p.lyricsBlur,
                         glow: p.lyricsGlow, lift: p.lyricsLift && !calm, particles: p.lyricsParticles && !calm,
                         style: p.lyricsStyle, offset: p.lyricsOffset)
    }
}

struct SyncedLyricsView: View {
    let lyrics: Lyrics
    @ObservedObject private var prefs = Prefs.shared
    @State private var active: Int?
    @State private var scrolledTo: Int?
    @State private var userScrolledAt: Date = .distantPast
    private var player: PlayerController { .shared }
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    var body: some View {
        let look = LyricLook.current
        let anchor = UnitPoint(x: look.center ? 0.5 : 0, y: 0.37)
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                // 2 rem above and below each line, as Better Lyrics does.
                VStack(alignment: look.center ? .center : .leading, spacing: look.size * 1.33) {
                    Color.clear.frame(height: 150)
                    ForEach(lyrics.lines) { line in
                        LyricRow(line: line, distance: distance(of: line, blur: look.blur), look: look)
                            .equatable()
                            .id(line.id)
                            .onTapGesture {
                                player.seek(to: max(0, line.start - 0.05 - look.offset))
                                if !player.isPlaying { player.resume() }
                            }
                    }
                    Text("Lyrics: \(lyrics.source)").font(.system(size: 11)).foregroundStyle(.white.opacity(0.35))
                    Color.clear.frame(height: 320)
                }
                .padding(.horizontal, 12)
            }
            .modifier(UserScrollDetector { userScrolledAt = Date() })
            .onReceive(ticker) { _ in
                guard player.isPlaying || active == nil else { return }
                // Lines light 150 ms ahead (word-synced) / 115 ms (line-synced); the view
                // scrolls half a second ahead of that, so the eye arrives before the voice.
                let lead = (lyrics.lines.first { !$0.text.isEmpty }?.exactWords ?? false) ? 0.15 : 0.115
                let t = player.clock.now() + look.offset + lead
                let idx = activeIndex(at: t)
                if idx != active { active = idx }
                var target = activeIndex(at: t + 0.5)
                // Wait for the singer: with real word timing, don't move off a line while its
                // last word is still being sung — but start early enough (0.35 s ahead) that
                // the next line still arrives with the voice. (Guessed timing never holds.)
                if let a = idx, let tg = target, tg > a, lyrics.lines[a].exactWords, lyrics.lines[a].end > t,
                   lyrics.lines[tg].start - t > 0.35 { target = a }
                if target != scrolledTo {
                    scrolledTo = target
                    if let target, Date().timeIntervalSince(userScrolledAt) > 3 {
                        withAnimation(.timingCurve(0.86, 0, 0.2, 1, duration: 0.75)) { proxy.scrollTo(target, anchor: anchor) }
                    }
                }
            }
            .onAppear {
                active = activeIndex(at: player.clock.now() + look.offset)
                if let a = active { proxy.scrollTo(a, anchor: anchor) }
            }
        }
        .mask(fadeMask)
    }

    /// How far a line is from the one being sung, only as exactly as it shows (lines
    /// past the fourth blur the same), so a new line doesn't redraw the whole song.
    private func distance(of line: LyricLine, blur: Bool) -> Int {
        let d = active.map { line.id - $0 } ?? (line.id + 1)
        return blur ? max(-4, min(4, d)) : d.signum()
    }

    private func activeIndex(at t: Double) -> Int? {
        var lo = 0, hi = lyrics.lines.count - 1, ans: Int? = nil
        while lo <= hi {
            let mid = (lo + hi) / 2
            if lyrics.lines[mid].start <= t + 0.05 { ans = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return ans
    }
}

/// A lyric line. Inactive lines are static (cheap); only the active line animates per frame.
struct LyricRow: View, Equatable {
    let line: LyricLine
    let distance: Int
    let look: LyricLook

    static func == (a: LyricRow, b: LyricRow) -> Bool { a.line.id == b.line.id && a.distance == b.distance && a.look == b.look }

    var body: some View {
        let isActive = distance == 0
        let align: Alignment = look.center ? .center : .leading
        ZStack(alignment: align) {
            if line.text.isEmpty {
                if isActive { BreathingDots(line: line, offset: look.offset).transition(.opacity) } else { Color.clear.frame(height: 2) }
            } else {
                // One renderer for every line (active or not): no second copy, no jump.
                KaraokeLineView(line: line, look: look, active: isActive,
                                dimAlpha: KaraokeLayerView.unsungAlpha,
                                blur: isActive || !look.blur ? 0 : CGFloat(min(Double(abs(distance)) * 1.1, 4)))
                    .frame(maxWidth: .infinity, alignment: look.center ? .center : .leading)
            }
        }
        // Line grows 0.95 → 1 in 166 ms as it starts; lit words fade back over 0.5 s when it ends.
        .scaleEffect(isActive ? 1 : 0.95, anchor: look.center ? .center : .leading)
        .animation(isActive ? .easeOut(duration: 0.166) : .easeInOut(duration: 0.33), value: isActive)
        .animation(.easeOut(duration: 0.5), value: distance)
        .frame(maxWidth: .infinity, alignment: align)
        .contentShape(Rectangle())
    }
}

/// Per-character timing for one line. Letters inside a word are timed in
/// sequence across that word's sung duration, back to back, so the fill moves
/// continuously through the line with no steps.
struct KaraokeTiming {
    let text: String
    let starts: [Double]
    let ends: [Double]
    let wordStarts: [Double]
    let wordEnds: [Double]
    var count: Int { starts.count }

    init(_ line: LyricLine) {
        var text = "", starts: [Double] = [], ends: [Double] = [], ws: [Double] = [], we: [Double] = []
        func add(_ word: [Character], from: Double, to: Double) {
            let per = max(to - from, 0.06) / Double(max(word.count, 1))
            for (i, c) in word.enumerated() {
                text.append(c)
                starts.append(from + per * Double(i)); ends.append(from + per * Double(i + 1))
                ws.append(from); we.append(max(to, from + 0.06))
            }
        }
        if line.words.isEmpty {
            add(Array(line.text), from: line.start, to: max(line.end, line.start + 0.5))
        } else {
            for (wi, w) in line.words.enumerated() {
                add(Array(w.text.trimmingCharacters(in: .whitespaces)), from: w.start, to: w.end)
                if wi < line.words.count - 1, w.trailingSpace {
                    let next = max(w.end + 0.01, line.words[wi + 1].start)
                    text.append(" "); starts.append(w.end); ends.append(next); ws.append(w.end); we.append(next)
                }
            }
        }
        self.text = text; self.starts = starts; self.ends = ends; self.wordStarts = ws; self.wordEnds = we
    }

    /// 0…1 linear fill of character i at time t.
    func fill(_ i: Int, at t: Double) -> Double {
        guard i >= 0, i < count else { return 0 }
        return max(0, min(1, (t - starts[i]) / max(ends[i] - starts[i], 0.001)))
    }

    /// 0…1 eased fill of the whole word containing character i.
    func wordFill(_ i: Int, at t: Double) -> Double {
        guard i >= 0, i < count else { return 0 }
        let x = max(0, min(1, (t - wordStarts[i]) / max(min(wordEnds[i] - wordStarts[i], 0.35), 0.001)))
        return x * x * (3 - 2 * x)
    }

    /// Glow envelope: rises as the letter starts, holds while sung, then fades over ~0.6 s.
    func highlight(_ i: Int, at t: Double) -> Double {
        guard i >= 0, i < count else { return 0 }
        let rise = (t - (starts[i] - 0.06)) / 0.12
        if rise <= 0 { return 0 }
        if t <= ends[i] { return min(1, rise) }
        let x = 1 - (t - ends[i]) / 0.6
        return x > 0 ? x * x * (3 - 2 * x) : 0
    }
}

struct BreathingDots: View {
    let line: LyricLine
    var offset: Double = 0
    private var player: PlayerController { .shared }
    @ObservedObject private var now = PlayerController.shared.now
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !now.isPlaying)) { tl in
            let t = player.clock.now(tl.date) + offset
            let span = max(line.end - line.start, 0.1)
            let p = max(0, min(1, (t - line.start) / span))
            HStack(spacing: 10) {
                ForEach(0..<3) { i in
                    let local = max(0, min(1, p * 3 - Double(i)))
                    let breathe = 0.92 + 0.1 * sin(t * 2.6)
                    Circle().fill(.white.opacity(0.3 + 0.7 * local))
                        .frame(width: 12, height: 12)
                        .scaleEffect(breathe * (0.85 + 0.25 * local))
                }
            }
            .frame(height: 34)
        }
    }
}

/// Pauses lyric auto-scroll for a few seconds while the user scrolls manually.
struct UserScrollDetector: ViewModifier {
    let onScroll: () -> Void
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.onScrollPhaseChange { _, phase in if phase == .interacting { onScroll() } }
        } else {
            content
        }
    }
}
