// The soft, slowly turning colours behind the whole window, made from the song's cover.

import QuartzCore
import SwiftUI
import AppKit
import Combine

// MARK: - Animated artwork background

/// The current song's artwork, blurred into soft colour, slowly rotating in
/// three layers and drifting with the cursor (parallax).
///
/// Implemented with Core Animation: the rotation runs in the window server,
/// so it never touches the main thread and can't make scrolling stutter.
struct AmbientBackground: View {
    let artwork: URL?
    /// 0…1: how strongly the content is dimmed for legibility (nil = user setting).
    var dim: Double? = nil
    var parallax: CGFloat = 1
    /// Multiplies the motion (the artwork view drifts a little livelier).
    var energy: Double = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var prefs = Prefs.shared
    @State private var image: CGImage?

    var body: some View {
        AmbientLayerRepresentable(image: image, dim: dim ?? prefs.backgroundDim, parallax: parallax, dark: scheme == .dark,
                                  accent: NSColor(prefs.accentColor),
                                  motion: prefs.animatedBackground && !reduceMotion ? prefs.backgroundMotion * energy : 0,
                                  followsCursor: prefs.followCursor && !reduceMotion)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .task(id: artwork) {
                guard let artwork, let img = await ImageLoader.shared.ambient(for: artwork) else { return }
                image = img
            }
    }
}

private struct AmbientLayerRepresentable: NSViewRepresentable {
    let image: CGImage?
    let dim: Double
    let parallax: CGFloat
    let dark: Bool
    let accent: NSColor
    let motion: Double
    let followsCursor: Bool

    func makeNSView(context: Context) -> AmbientLayerView { AmbientLayerView() }
    func updateNSView(_ v: AmbientLayerView, context: Context) {
        v.setFallback(accent: accent, dark: dark)
        v.parallax = parallax
        v.motion = motion
        v.followsCursor = followsCursor
        v.configure(dark: dark, dim: dim)
        v.setImage(image)
    }
}

final class AmbientLayerView: NSView {
    var parallax: CGFloat = 1
    // Decoration only: let clicks and drags reach the SwiftUI views and gestures above.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    private let veil = CALayer()
    private let fallback = CAGradientLayer()
    private var group: CALayer?
    private var currentImage: CGImage?
    private var dark = true
    private var pointerSub: AnyCancellable?

    // (size relative to max side, x/y offset relative to side, parallax strength, spin seconds per turn, opacity)
    private let specs: [(CGFloat, CGFloat, CGFloat, CGFloat, Double, Float)] = [
        (1.7, 0, 0, -70, 140, 0.95),
        (1.05, 0.24, -0.16, 120, -140, 0.45),
        (0.8, -0.26, 0.2, 170, 70, 0.35),
    ]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer = CALayer()
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.black.cgColor
        fallback.colors = [NSColor(red: 0.32, green: 0.12, blue: 0.38, alpha: 1).cgColor,
                           NSColor(red: 0.1, green: 0.12, blue: 0.3, alpha: 1).cgColor]
        fallback.startPoint = CGPoint(x: 0, y: 1); fallback.endPoint = CGPoint(x: 1, y: 0)
        layer?.addSublayer(fallback)
        layer?.addSublayer(veil)
        pointerSub = MainActor.assumeIsolated {
            PointerTracker.shared.$point.sink { [weak self] p in self?.movePointer(p) }
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    func configure(dark: Bool, dim: Double) {
        guard let root = layer else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        self.dark = dark
        root.backgroundColor = dark ? NSColor.black.cgColor : NSColor(white: 0.93, alpha: 1).cgColor
        veil.backgroundColor = dark ? NSColor.black.withAlphaComponent(dim).cgColor
                                    : NSColor.white.withAlphaComponent(dim + 0.12).cgColor
        fallback.opacity = 1
        CATransaction.commit()
    }

    private var fallbackKey = ""

    /// With nothing playing: a background that suits the accent colour. A deep,
    /// muted shade of the accent flowing into a neighbouring hue (so any accent
    /// gets a matching mood); grey accents get a neutral slate; light mode gets
    /// soft tints instead.
    func setFallback(accent: NSColor, dark: Bool) {
        guard let c = accent.usingColorSpace(.deviceRGB) else { return }
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let key = String(format: "%.3f-%.3f-%d", h, s, dark ? 1 : 0)
        guard key != fallbackKey else { return }
        fallbackKey = key
        let grey = s < 0.15
        func tone(_ hue: CGFloat, _ sat: CGFloat, _ bri: CGFloat) -> CGColor {
            NSColor(hue: (hue + 1).truncatingRemainder(dividingBy: 1), saturation: grey ? 0.08 : sat,
                    brightness: bri, alpha: 1).cgColor
        }
        let colors: [CGColor] = dark
            ? [tone(h, min(0.75, s * 0.8), 0.42), tone(h + 0.07, min(0.6, s * 0.65), 0.25), tone(h - 0.05, min(0.5, s * 0.5), 0.12)]
            : [tone(h, min(0.28, s * 0.3), 0.97), tone(h + 0.07, min(0.2, s * 0.22), 0.92), tone(h - 0.05, min(0.14, s * 0.16), 0.88)]
        CATransaction.begin(); CATransaction.setAnimationDuration(0.6)
        fallback.colors = colors
        fallback.locations = [0, 0.55, 1]
        CATransaction.commit()
    }

    func setImage(_ img: CGImage?) {
        guard let img, img !== currentImage else { return }
        currentImage = img
        let new = makeGroup(img)
        new.opacity = 0
        layer?.insertSublayer(new, below: veil)
        let old = group
        group = new
        // Cross-fade: new artwork fades in over the old, then the old is removed.
        CATransaction.begin()
        CATransaction.setAnimationDuration(1.4)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        CATransaction.setCompletionBlock { old?.removeFromSuperlayer() }
        new.opacity = 1
        CATransaction.commit()
        fallback.isHidden = true
    }

    private func makeGroup(_ img: CGImage) -> CALayer {
        let (square, faded) = Self.bake(img)
        let g = CALayer()
        g.frame = bounds
        for (i, spec) in specs.enumerated() {
            let wrapper = CALayer()          // moves with the pointer
            let art = CALayer()              // spins forever
            // The soft radial fade of the upper layers is baked into the bitmap once,
            // instead of a live gradient mask that cost an extra off-screen pass on
            // every frame of the animation. Same pixels.
            art.contents = i > 0 ? (faded ?? img) : (square ?? img)
            art.contentsGravity = .resizeAspectFill
            art.opacity = dark ? spec.5 : spec.5 * 0.7
            if i > 0, dark { art.compositingFilter = "plusL" }
            addSpin(to: art, spec: spec)
            wrapper.addSublayer(art)
            g.addSublayer(wrapper)
        }
        layoutGroup(g, animated: false)
        return g
    }

    /// The artwork centre-cropped to a square (what aspect-fill shows on the square
    /// layers), and the same square with the radial fade the mask used to apply:
    /// opaque centre → 60% halfway → clear at the edge.
    private static func bake(_ img: CGImage) -> (CGImage?, CGImage?) {
        let side = 256
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        func ctx() -> CGContext? {
            CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        let w = CGFloat(img.width), h = CGFloat(img.height), s = CGFloat(side)
        let scale = max(s / w, s / h)
        let drawRect = CGRect(x: (s - w * scale) / 2, y: (s - h * scale) / 2, width: w * scale, height: h * scale)
        guard let sq = ctx() else { return (nil, nil) }
        sq.interpolationQuality = .high
        sq.draw(img, in: drawRect)
        let square = sq.makeImage()
        guard let mctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                                    colors: [CGColor(gray: 1, alpha: 1), CGColor(gray: 0.6, alpha: 1), CGColor(gray: 0, alpha: 1)] as CFArray,
                                    locations: [0, 0.5, 1]),
              let fc = ctx(), let square else { return (square, nil) }
        mctx.setFillColor(gray: 0, alpha: 1); mctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
        let c = CGPoint(x: s / 2, y: s / 2)
        mctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: s / 2, options: [])
        guard let mask = mctx.makeImage() else { return (square, nil) }
        fc.clip(to: CGRect(x: 0, y: 0, width: s, height: s), mask: mask)
        fc.draw(square, in: CGRect(x: 0, y: 0, width: s, height: s))
        return (square, fc.makeImage())
    }

    private func addSpin(to art: CALayer, spec: (CGFloat, CGFloat, CGFloat, CGFloat, Double, Float)) {
        // Carry on from the angle on screen: a new speed must not make the picture jump.
        let angle = (art.presentation() ?? art).value(forKeyPath: "transform.rotation.z") as? Double ?? 0
        art.removeAnimation(forKey: "spin")
        CATransaction.begin(); CATransaction.setDisableActions(true)
        art.setValue(angle, forKeyPath: "transform.rotation.z")
        CATransaction.commit()
        guard motion > 0 else { return }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = angle
        spin.toValue = angle + (spec.4 > 0 ? 1 : -1) * 2 * Double.pi
        spin.duration = abs(spec.4) / motion
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        // The motion is very slow, so ~30 fps looks identical and leaves the
        // GPU free to scroll at the display's full refresh rate.
        spin.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 30)
        art.add(spin, forKey: "spin")
    }

    /// 0 = still, 1 = normal, >1 = livelier.
    var motion: Double = 1 {
        didSet {
            guard oldValue != motion, let g = group else { return }
            for (i, wrapper) in (g.sublayers ?? []).enumerated() where i < specs.count {
                if let art = wrapper.sublayers?.first { addSpin(to: art, spec: specs[i]) }
            }
        }
    }
    var followsCursor = true

    private func layoutGroup(_ g: CALayer, animated: Bool) {
        let side = max(bounds.width, bounds.height)
        let p = followsCursor ? MainActor.assumeIsolated { PointerTracker.shared.point } : CGPoint(x: 0.5, y: 0.5)
        let px = (p.x - 0.5) * parallax, py = (p.y - 0.5) * parallax
        g.frame = bounds
        for (i, wrapper) in (g.sublayers ?? []).enumerated() where i < specs.count {
            let spec = specs[i]
            let size = side * spec.0
            let center = CGPoint(x: bounds.midX + side * spec.1 + px * spec.3,
                                 y: bounds.midY + side * spec.2 + py * spec.3)
            if !animated {
                wrapper.bounds = CGRect(x: 0, y: 0, width: size, height: size)
                if let art = wrapper.sublayers?.first {
                    // Not `frame`: that's meaningless once the layer is turned.
                    art.bounds = wrapper.bounds
                    art.position = CGPoint(x: size / 2, y: size / 2)
                }
            }
            wrapper.position = center
        }
    }

    private func movePointer(_ p: CGPoint) {
        guard let g = group else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(1.3)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1))
        layoutGroup(g, animated: true)
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        fallback.frame = bounds
        veil.frame = bounds
        if let g = group { layoutGroup(g, animated: false) }
        CATransaction.commit()
    }
}
