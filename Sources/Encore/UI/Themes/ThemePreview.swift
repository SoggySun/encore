// The small pictures of the themes in Settings: each is the theme's real Home, drawn once with your own covers.

import SwiftUI

/// Draws the pictures one after another, out of sight, and keeps them until Encore quits.
@MainActor
final class ThemePreviews: ObservableObject {
    static let shared = ThemePreviews()
    @Published private(set) var pictures: [String: CGImage] = [:]
    private var waiting: [(key: String, look: ThemeLook, dark: Bool)] = []
    private var working = false
    /// The window that is drawn, before it is made small.
    private static let size = CGSize(width: 1512, height: 949)

    static func key(_ look: ThemeLook, dark: Bool) -> String { "\(look.theme.rawValue)|\(look.palette)|\(dark)" }

    /// Asks for the picture of a theme, unless it is there or on its way.
    func want(_ look: ThemeLook, dark: Bool) {
        let key = Self.key(look, dark: dark)
        guard pictures[key] == nil, !waiting.contains(where: { $0.key == key }), AppModel.shared.welcomeItems.count > 11 else { return }
        waiting.append((key, look, dark))
        guard !working else { return }
        working = true
        Task { while !waiting.isEmpty { let next = waiting[0]; pictures[next.key] = await draw(next.look, dark: next.dark); waiting.removeFirst() }; working = false }
    }

    private func draw(_ look: ThemeLook, dark: Bool) async -> CGImage? {
        let size = Self.size
        let page = Page(size: size).environment(\.look, look).environment(\.plainGlass, true).environment(\.colorScheme, dark ? .dark : .light)
            .environmentObject(PlayerController.shared).environmentObject(PlayerController.shared.clock).environmentObject(AppModel.shared)
        let host = NSHostingView(rootView: page)
        // Never shown: it only gives the page a place to be laid out in.
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -20000, y: 0), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        host.wantsLayer = true
        host.layoutSubtreeIfNeeded()
        // Time for the covers to load.
        try? await Task.sleep(nanoseconds: 700_000_000)
        host.layoutSubtreeIfNeeded()
        let scale: CGFloat = 0.36, w = Int(size.width * scale), h = Int(size.height * scale)
        guard let layer = host.layer, let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .high
        if layer.contentsAreFlipped() { c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: scale, y: -scale) } else { c.scaleBy(x: scale, y: scale) }
        layer.render(in: c)
        window.contentView = nil
        return c.makeImage()
    }

    /// The first screen of Home with the sidebar and the player.
    private struct Page: View {
        let size: CGSize
        @Environment(\.look) private var look
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let d = look.design(scheme), t = d.t, w = size.width - SlimSidebar.width
            ZStack(alignment: .topLeading) {
                t.page.color
                VStack(alignment: .leading, spacing: 0) { let rows = d.home(content, w, size.height)
                    ForEach(rows) { r in r.content.fixedSize(horizontal: false, vertical: true).environment(\.topOfPage, r.id == rows.first?.id).padding(.bottom, r.gap) } }
                    .frame(width: w, height: size.height, alignment: .top).clipped().padding(.leading, SlimSidebar.width)
                GlassBar(w: w).padding(.leading, SlimSidebar.width).padding(.bottom, 18).frame(width: size.width, height: size.height, alignment: .bottom)
                SlimSidebar(h: size.height)
                WindowPill()
            }
            .frame(width: size.width, height: size.height).letters(14).foregroundStyle(t.ink).paint(t.ink)
        }

        private var content: HomeContent {
            let all = AppModel.shared.welcomeItems, lead = all[0]
            func part(_ title: String, _ from: Int, _ n: Int) -> PageSection { PageSection(id: title, title: title, kind: .cards, items: Array(all.dropFirst(from).prefix(n))) }
            let moods = ["Party", "Relax", "Focus", "Energize", "Sleep", "Romance", "Feel good", "Workout"].map { MediaItem(id: $0, kind: .mood, title: $0, browseId: "mood") }
            // Themes that show many things at once start over when there are few covers.
            let more = PageSection(id: "Play it again", title: "Play it again", kind: .cards, items: (0..<24).map { n in var i = all[(n + 8) % all.count]; i.id += "#\(n)"; return i })
            return HomeContent(lead: PageMaker.top(lead, small: "For you"), first: part("Made for you", 1, 16), again: more,
                               moods: PageSection(id: "moods", title: "In the mood for", kind: .moods, items: moods), sections: [])
        }
    }
}

private struct PlainGlassKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Glass can't be drawn into a picture; there the players get a plain panel.
    var plainGlass: Bool { get { self[PlainGlassKey.self] } set { self[PlainGlassKey.self] = newValue } }
}
