// The main colour of a cover, and mood pictures tinted in one colour.

import CoreImage
import SwiftUI

/// Finds the colour a cover is remembered by, and keeps it.
@MainActor
enum CoverColours {
    private static var known: [URL: Color] = [:]
    static let unknown = Color(light: "#4F4753", dark: "#2A252C")

    static func known(_ url: URL?) -> Color? { url.flatMap { known[$0] } }

    #if DEBUG
    static func pretend(_ url: URL, _ c: NSColor) { known[url] = Color(light: c, dark: c.calmed(to: 0.05)) }
    #endif

    static func colour(of url: URL) async -> Color? {
        if let c = known[url] { return c }
        // The small copy lists already use.
        guard let img = await ImageLoader.shared.cgImage(for: Thumbs.sized(url, px: 96), maxPixel: 96) else { return nil }
        let c = await Task.detached(priority: .utility) { mainColour(of: img) }.value
        // Deep enough for white words; deeper still in a dark room.
        let result = Color(light: c.calmed(to: 0.13), dark: c.calmed(to: 0.05))
        known[url] = result
        return result
    }

    /// The strongest hue in the picture: each pixel votes with how colourful it is.
    nonisolated static func mainColour(of img: CGImage) -> NSColor {
        let side = 24
        var px = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &px, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return .darkGray }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: side, height: side))
        var votes = [CGFloat](repeating: 0, count: 12)
        var sums = [(r: CGFloat, g: CGFloat, b: CGFloat)](repeating: (0, 0, 0), count: 12)
        var all: (r: CGFloat, g: CGFloat, b: CGFloat) = (0, 0, 0)
        for i in stride(from: 0, to: px.count, by: 4) {
            let r = CGFloat(px[i]) / 255, g = CGFloat(px[i + 1]) / 255, b = CGFloat(px[i + 2]) / 255
            all.r += r; all.g += g; all.b += b
            let colourful = max(r, g, b) - min(r, g, b)
            guard colourful > 0.12 else { continue }
            let hue = NSColor(srgbRed: r, green: g, blue: b, alpha: 1).hueComponent
            let bin = min(11, Int(hue * 12))
            votes[bin] += colourful
            sums[bin].r += r * colourful; sums[bin].g += g * colourful; sums[bin].b += b * colourful
        }
        let count = CGFloat(side * side)
        guard let best = votes.indices.max(by: { votes[$0] < votes[$1] }), votes[best] > count * 0.02 else {
            // A black-and-white cover: its grey, never too close to black.
            return NSColor(srgbRed: max(0.2, all.r / count), green: max(0.19, all.g / count), blue: max(0.22, all.b / count), alpha: 1)
        }
        let c = NSColor(srgbRed: sums[best].r / votes[best], green: sums[best].g / votes[best], blue: sums[best].b / votes[best], alpha: 1)
        return NSColor(colorSpace: .sRGB, hue: c.hueComponent, saturation: min(0.88, c.saturationComponent * 1.2),
                       brightness: max(0.32, c.brightnessComponent), alpha: 1)
    }
}

/// Gives its content the main colour of a cover (a quiet grey until it's known).
struct WithCoverColour<Content: View>: View {
    let url: URL?
    @ViewBuilder let content: (Color) -> Content
    @State private var found: (url: URL, colour: Color)?

    var body: some View {
        let colour = found.flatMap { $0.url == url ? $0.colour : nil } ?? CoverColours.known(url) ?? CoverColours.unknown
        content(colour).task(id: url) {
            guard let url, CoverColours.known(url) == nil, let c = await CoverColours.colour(of: url) else { return }
            found = (url, c)
        }
    }
}

extension ImageLoader {
    /// A cover printed in a mood's colour: the light and dark of the picture, the hue of the mood.
    /// `ink`: the card is so bright that its words are dark, so the picture stays light.
    func moodPicture(_ url: URL, colour: NSColor, ink: Bool, dark: Bool) async -> CGImage? {
        guard let c = colour.usingColorSpace(.sRGB) else { return nil }
        let key = "mood|\(c.redComponent)-\(c.greenComponent)-\(c.blueComponent)|\(ink)\(dark)|\(url.absoluteString)" as NSString
        if let hit = Self.sharedCache.object(forKey: key)?.image { return hit }
        guard let img = await cgImage(for: Thumbs.sized(url, px: 400), maxPixel: 400) else { return nil }
        let contrast: CGFloat = ink ? 0.85 : 1.1, light: CGFloat = ink ? 1.6 : dark ? 0.5 : 0.66
        let fill = c.cgColor
        let out = await Task.detached(priority: .utility) { () -> CGImage? in
            let w = img.width, h = img.height, box = CGRect(x: 0, y: 0, width: w, height: h)
            func canvas() -> CGContext? {
                CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            }
            // First the contrast and the brightness, for every pixel …
            guard let picture = canvas(), let print = canvas() else { return nil }
            picture.draw(img, in: box)
            guard let px = picture.data?.bindMemory(to: UInt8.self, capacity: w * h * 4) else { return nil }
            let table = (0...255).map { UInt8(max(0, min(255, ((CGFloat($0) - 127.5) * contrast + 127.5) * light))) }
            for i in 0..<(w * h * 4) where i % 4 != 3 { px[i] = table[Int(px[i])] }
            // … then its light and dark laid over the plain colour.
            guard let ready = picture.makeImage() else { return nil }
            print.setFillColor(fill); print.fill(box)
            print.setBlendMode(.luminosity); print.draw(ready, in: box)
            return print.makeImage().map(Self.screenReady)
        }.value
        if let out { Self.sharedCache.setObject(CGImageBox(out), forKey: key, cost: out.bytesPerRow * out.height) }
        return out
    }
}
