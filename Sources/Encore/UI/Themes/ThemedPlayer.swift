// The full-screen player of the themes. Its three views are drawn by the design; this gives them the song.

import SwiftUI

struct ThemedPlayer: View {
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var screen = PlayerScreen.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    @State private var dragY: CGFloat = 0

    var body: some View {
        GeometryReader { g in
            let d = look.design(scheme), w = g.size.width, h = g.size.height
            NowReader { c in
                ZStack {
                    if player.videoMode { VideoControls(c: c, w: w, h: h, d: d) } else {
                        background(d.t)
                        Group {
                            switch screen.view {
                            case .playing: d.playing(c, w, h)
                            case .lyrics: d.lyrics(c, w, h)
                            case .queue: d.queue(c, w, h)
                            }
                        }
                        .id(screen.view).transition(.opacity)
                    }
                }
                .frame(width: w, height: h).clipped()
            }
        }
        .letters(14)
        .offset(y: dragY)
        .gesture(DragGesture(minimumDistance: 20).onChanged { v in
            guard Prefs.shared.swipeGestures, v.translation.height > abs(v.translation.width) else { return }
            dragY = max(0, v.translation.height)
        }.onEnded { v in
            let close = Prefs.shared.swipeGestures && (v.translation.height > 140 || v.predictedEndTranslation.height > 320)
            withAnimation(.spring(duration: 0.3)) { if close { model.showNowPlaying = false }; dragY = 0 }
        })
        .onAppear { loadLyrics() }
        .onChange(of: player.current?.videoId) { loadLyrics() }
        .onChange(of: player.lyricsBrowseId) { loadLyrics() }
    }

    private func loadLyrics() { LyricsService.shared.load(for: player.current, ytLyricsBrowseId: player.lyricsBrowseId) }
    private func background(_ t: Tones) -> some View { PageBackground(t: t) }
}

/// The page colour, a little darker towards the bottom right.
struct PageBackground: View {
    let t: Tones
    var body: some View { LinearGradient(stops: [.init(color: t.page.color, location: 0.2), .init(color: t.pageLow.color, location: 1)], startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1)) }
}

/// Gives its content the song that plays, the colour of its cover and what comes next.
struct NowReader<Content: View>: View {
    @ViewBuilder let content: (NowContent) -> Content
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        let t = player.current
        let item = t?.asItem ?? MediaItem(id: "none", kind: .song, title: "Nothing playing", subtitle: "Choose a song to start")
        let next = player.upNext.map { n in var i = n.asItem; i.id = n.id.uuidString; return i }
        WithCover(t?.thumbnail) { colour in content(NowContent(item: item, url: t?.largeArtwork, cover: colour, next: Array(next))) }
    }
}

/// The controls around a music video. The video itself lies under this, see `VideoPlace`.
struct VideoControls: View {
    let c: NowContent
    let w: CGFloat, h: CGFloat
    let d: ThemeDesign
    @EnvironmentObject private var player: PlayerController
    var body: some View {
        let t = d.t, left = min(320, w * 0.27)
        let place = Self.place(w, h)
        Board(w: w, h: h) {
            PlayerTop(w: w)
            if !player.hasVideo { noVideo(place) }
            onVideo(place)
            HStack(alignment: .bottom, spacing: 26) {
                VStack(alignment: .leading, spacing: 2) { FitText(text: c.item.title, size: 46, colour: t.ink); Text(c.item.artistLine).letters(14, .semibold).lineLimit(1).padding(.bottom, 8) }.frame(width: left, alignment: .leading)
                ControlBoard(W: w - 96 - left - 26, fill: t.pill.color, sign: .ink, s: 56, m: 8)
            }
            .at(48, h - 132, w: w - 96, h: 126)
        }
        .paint(t.ink)
    }

    /// A song without a video shows its cover there, not a black box.
    private func noVideo(_ place: CGRect) -> some View {
        ZStack {
            Color.black
            Cover(c.url, place.width).blur(radius: 50).opacity(0.6)
            VStack(spacing: 18) {
                Cover(c.url, place.height * 0.6, radius: 14).shadow(color: .black.opacity(0.4), radius: 20, y: 12)
                Text("This song has no video").letters(15, .semibold)
                    .opacity(player.isPlaying && !player.isBuffering ? 1 : 0)   // until it plays, a video may still come
            }.paint(.white)
        }
        .frame(width: place.width, height: place.height).clipShape(RoundedRectangle(cornerRadius: d.videoRadius, style: .continuous)).allowsHitTesting(false)
        .at(place.minX, place.minY)
    }

    /// On the video itself: back to the song at the left, full screen at the right.
    private func onVideo(_ place: CGRect) -> some View {
        let dark = Color(red: 10 / 255, green: 6 / 255, blue: 12 / 255)
        return ZStack(alignment: .top) {
            LinearGradient(stops: [.init(color: dark.opacity(0), location: 0.6), .init(color: dark.opacity(0.55), location: 1)], startPoint: .top, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: d.videoRadius, style: .continuous)).allowsHitTesting(false)
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    Button { PlayerController.shared.setVideoMode(false) } label: { Text("Song").padding(.horizontal, 13).frame(height: 28).contentShape(Capsule()) }.buttonStyle(Lively())
                    Text("Video").padding(.horizontal, 13).frame(height: 28).foregroundStyle(Color.ink).background(.white, in: Capsule()).accessibilityAddTraits(.isSelected)
                }
                .letters(13, .semibold).padding(3).background(dark.opacity(0.6), in: Capsule())
                Spacer(minLength: 0)
                RoundButton(icon: "full", label: "Full screen", fill: dark.opacity(0.6), size: 32, glyph: 16) { WindowOpener.mainWindow?.toggleFullScreen(nil) }
            }
            .paint(.white).padding(.horizontal, 16).padding(.top, 14)
        }
        .at(place.minX, place.minY, w: place.width, h: place.height)
    }

    /// Where the video stands in a window.
    static func place(_ w: CGFloat, _ h: CGFloat) -> CGRect {
        let room = h - 64 - 126 - 34, W = max(200, min(w - 96, room * 16 / 9)), H = W * 9 / 16
        return CGRect(x: (w - W) / 2, y: 66 + (room - H) / 2, width: W, height: H)
    }
}
