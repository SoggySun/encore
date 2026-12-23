// The big cover in Now Playing: tilts towards the pointer and "breathes" with the music.

import SwiftUI
import AppKit
import Combine

/// The big cover: tilts toward the cursor and, in the Artwork view, "breathes"
/// (a slow scale and float).
struct TiltingArtwork: View {
    let url: URL?
    let side: CGFloat
    var breathing = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        BreathingHost(active: breathing) {
            TiltCard(url: url, side: side, motion: prefs.animatedCovers && !reduceMotion).environment(\.colorScheme, scheme)
        }
        .frame(width: side, height: side)
        .task(id: "\(url?.absoluteString ?? "")|\(prefs.animatedCovers)") {
            MotionArt.shared.update(for: PlayerController.shared.current, enabled: prefs.animatedCovers)
        }
    }
}

/// The cover and its shadow, tilting a little toward the pointer. Isolated so
/// pointer movement only re-renders this, not the lyrics.
private struct TiltCard: View {
    let url: URL?
    let side: CGFloat
    var motion = false
    @ObservedObject private var motionArt = MotionArt.shared
    var body: some View {
        Artwork(url: url, cornerRadius: 18, size: side)
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.5), radius: 34, y: 20)
            // Above the shadow, so the moving picture never makes the shadow redraw.
            .overlay {
                // Apple Music's animated cover, when the user's MusicKit key finds one; fades in over the still.
                if motion, let clip = motionArt.current {
                    MotionCover(url: clip).id(clip)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else if motion, side >= 120 {
                    // No clip (or no key): the still cover itself drifts and catches the light.
                    LivingCover(url: url, side: side)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .modifier(TiltTowardsPointer())
    }
}

/// Watches the pointer on its own, so moving it only turns the card and never
/// rebuilds the picture on it.
private struct TiltTowardsPointer: ViewModifier {
    @ObservedObject private var pointer = PointerTracker.shared
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees((pointer.point.y - 0.5) * -7), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees((pointer.point.x - 0.5) * 9), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .animation(.spring(response: 0.9, dampingFraction: 0.8), value: pointer.point)
    }
}

/// Shows its content in a layer that can "breathe" — a slow scale (7 s) and float
/// (11 s) — animated by Core Animation alone, so nothing in SwiftUI or AppKit runs
/// while it moves. (Driving it from SwiftUI made the window lay itself out 30
/// times a second: about a third of a CPU core.) The content may draw outside the
/// frame (shadow, tilt), and clicks pass through to whatever is underneath.
private struct BreathingHost<Content: View>: NSViewRepresentable {
    var active: Bool
    @ViewBuilder var content: () -> Content

    func makeNSView(context: Context) -> BreathingView<Content> { BreathingView(rootView: content()) }
    func updateNSView(_ v: BreathingView<Content>, context: Context) {
        v.host.rootView = BreathingRoot(content: content())
        v.setActive(active)
    }
}

private struct BreathingRoot<Content: View>: View {
    let content: Content
    var body: some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
    }
}

private let breatheDepth: CGFloat = 0.018, breathePeriod: CFTimeInterval = 7
private let floatHeight: CGFloat = 4, floatPeriod: CFTimeInterval = 11

private final class BreathingView<Content: View>: NSView {
    let host: NSHostingView<BreathingRoot<Content>>
    /// Room around the frame for the shadow, the tilt and the breathing itself.
    private let margin: CGFloat = 110
    private var active = false
    /// When the current breathing began (the motion keeps its phase across re-layouts).
    private var startedAt: CFTimeInterval = 0

    init(rootView: Content) {
        host = NSHostingView(rootView: BreathingRoot(content: rootView))
        super.init(frame: .zero)
        wantsLayer = true
        clipsToBounds = false
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.wantsLayer = true
        addSubview(host)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }   // never steal clicks

    override func layout() {
        super.layout()
        let f = bounds.insetBy(dx: -margin, dy: -margin)
        guard host.frame != f else { return }
        host.frame = f
        if active { breathe() }   // new centre, same phase
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if active, window != nil, host.layer?.animation(forKey: "breathe") == nil { breathe() }
    }

    func setActive(_ on: Bool) {
        guard on != active else { return }
        active = on
        if on {
            startedAt = CACurrentMediaTime()
            host.layer?.removeAnimation(forKey: "settle")
            breathe()
        } else {
            settle()
        }
    }

    /// The layer's centre, relative to its anchor point (which transforms pivot on).
    private func centre(of layer: CALayer) -> CGPoint {
        CGPoint(x: (0.5 - layer.anchorPoint.x) * layer.bounds.width, y: (0.5 - layer.anchorPoint.y) * layer.bounds.height)
    }

    /// Scale `s` about `c`, then lift by `y`.
    private func transform(scale s: CGFloat, lift y: CGFloat, centre c: CGPoint) -> CATransform3D {
        let m = CATransform3DScale(CATransform3DMakeTranslation(c.x, c.y + y, 0), s, s, 1)
        return CATransform3DTranslate(m, -c.x, -c.y, 0)
    }

    private func breathe() {
        guard let layer = host.layer, layer.bounds.width > 0 else { return }
        let c = centre(of: layer)
        let begin = layer.convertTime(startedAt, from: nil)
        let steps = 48
        let scale = CAKeyframeAnimation(keyPath: "transform")
        scale.values = (0...steps).map { i in
            let s = 1 + breatheDepth * sin(Double(i) / Double(steps) * 2 * .pi)
            return NSValue(caTransform3D: transform(scale: s, lift: 0, centre: c))
        }
        scale.duration = breathePeriod
        let lift = CAKeyframeAnimation(keyPath: "transform.translation.y")
        lift.values = (0...steps).map { i in floatHeight * sin(Double(i) / Double(steps) * 2 * .pi) }
        lift.duration = floatPeriod
        for (key, a) in [("breathe", scale), ("float", lift)] {
            a.isAdditive = true
            a.repeatCount = .infinity
            a.beginTime = begin
            a.isRemovedOnCompletion = false
            layer.add(a, forKey: key)
        }
    }

    /// Glide back to rest from wherever the motion is now.
    private func settle() {
        guard let layer = host.layer, layer.animation(forKey: "breathe") != nil else { return }
        let t = CACurrentMediaTime() - startedAt
        let s = 1 + breatheDepth * sin(t / breathePeriod * 2 * .pi)
        let y = floatHeight * sin(t / floatPeriod * 2 * .pi)
        layer.removeAnimation(forKey: "breathe")
        layer.removeAnimation(forKey: "float")
        let back = CABasicAnimation(keyPath: "transform")
        back.fromValue = NSValue(caTransform3D: transform(scale: s, lift: y, centre: centre(of: layer)))
        back.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        back.isAdditive = true
        back.duration = 0.9
        back.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(back, forKey: "settle")
    }
}
