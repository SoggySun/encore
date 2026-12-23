import SwiftUI
import AppKit
import AVFoundation

// Moving artwork: Apple Music's animated covers, the drifting still cover, and the
// welcome screen's wall. Everything here loops forever, so Core Animation runs it.
// Don't loop with SwiftUI's `.repeatForever`: it redraws the window on every frame,
// even while the window is minimised (the welcome screen used 60% of a CPU core).

/// A muted, looping animated cover (an HLS clip from Apple Music) that fades in
/// over the still artwork once its first frame is ready.
struct MotionCover: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> MotionCoverView { MotionCoverView(url: url) }
    func updateNSView(_ v: MotionCoverView, context: Context) {}
}

final class MotionCoverView: NSView {
    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let videoLayer = AVPlayerLayer()
    private var ready: NSKeyValueObservation?

    init(url: URL) {
        super.init(frame: .zero)
        wantsLayer = true
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        videoLayer.player = player
        videoLayer.videoGravity = .resizeAspectFill
        videoLayer.opacity = 0
        layer?.addSublayer(videoLayer)
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        ready = videoLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] l, _ in
            guard l.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0; fade.toValue = 1; fade.duration = 0.6
                self.videoLayer.add(fade, forKey: "fade")
                self.videoLayer.opacity = 1
            }
        }
        player.play()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        videoLayer.frame = bounds
        CATransaction.commit()
    }

    deinit { player.pause() }
}

/// The still artwork, brought to life: it slowly pans and zooms while a soft band
/// of light crosses it every few seconds.
struct LivingCover: View {
    let url: URL?
    let side: CGFloat

    var body: some View {
        LoopingLayer(id: side, animation: Self.drift(side: side)) {
            Artwork(url: url, cornerRadius: 0, size: side)
        }
        .overlay { LightSweep() }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
    }

    /// Zooms from 102% to 112% while sliding towards the bottom right, and back.
    private static func drift(side: CGFloat) -> CAAnimation {
        let slide = side * 0.05
        let zoom = CABasicAnimation(keyPath: "transform")
        zoom.fromValue = zoomed(1.02, side: side, slide: -side * 0.01)
        zoom.toValue = zoomed(1.12, side: side, slide: slide)
        zoom.duration = 16
        zoom.autoreverses = true
        zoom.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        return zoom
    }

    /// Scales around the middle of the cover, then moves it by `slide` points.
    /// (An AppKit layer scales around its corner, so the corner is moved back first.)
    private static func zoomed(_ scale: CGFloat, side: CGFloat, slide: CGFloat) -> CATransform3D {
        let corner = -(scale - 1) * side / 2
        let moved = CATransform3DMakeTranslation(corner + slide, corner + slide, 0)
        return CATransform3DScale(moved, scale, scale, 1)
    }
}

/// Shows SwiftUI content and plays one endless Core Animation loop on it.
struct LoopingLayer<Content: View>: NSViewRepresentable {
    /// The loop is only replaced when this changes.
    let id: AnyHashable
    /// nil = stand still.
    let animation: CAAnimation?
    @ViewBuilder var content: () -> Content

    func makeNSView(context: Context) -> LoopingLayerView<Content> { LoopingLayerView(content: content()) }
    func updateNSView(_ view: LoopingLayerView<Content>, context: Context) {
        view.host.rootView = content()
        view.play(animation, id: id)
    }
}

final class LoopingLayerView<Content: View>: NSView {
    let host: NSHostingView<Content>
    private var animation: CAAnimation?
    private var id: AnyHashable?
    /// When the loop first began, so a replaced loop (window resized) carries on from the same point.
    private let startedAt = CACurrentMediaTime()

    init(content: Content) {
        host = NSHostingView(rootView: content)
        super.init(frame: .zero)
        wantsLayer = true
        clipsToBounds = false
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.wantsLayer = true
        addSubview(host)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }   // clicks go to what's underneath

    override func layout() {
        super.layout()
        if host.frame != bounds { host.frame = bounds }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // A layer drops its animations when it leaves the window.
        if window != nil, let animation, host.layer?.animation(forKey: "loop") == nil { start(animation) }
    }

    func play(_ new: CAAnimation?, id newID: AnyHashable) {
        guard newID != id else { return }
        id = newID
        animation = new
        if let new { start(new) } else { host.layer?.removeAnimation(forKey: "loop") }
    }

    private func start(_ animation: CAAnimation) {
        guard let layer = host.layer else { return }
        animation.beginTime = layer.convertTime(startedAt, from: nil)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: "loop")
    }
}

/// A soft diagonal band of light that crosses the view, then waits a few seconds.
private struct LightSweep: NSViewRepresentable {
    func makeNSView(context: Context) -> LightSweepView { LightSweepView() }
    func updateNSView(_ view: LightSweepView, context: Context) {}
}

private final class LightSweepView: NSView {
    private let band = CAGradientLayer()
    private let startedAt = CACurrentMediaTime()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        let light = NSColor.white.withAlphaComponent(0.16).cgColor, clear = NSColor.white.withAlphaComponent(0).cgColor
        band.colors = [clear, light, clear]
        band.startPoint = CGPoint(x: 0, y: 0.5)
        band.endPoint = CGPoint(x: 1, y: 0.5)
        band.transform = CATransform3DMakeRotation(-.pi / 9, 0, 0, 1)
        layer?.addSublayer(band)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        band.bounds = CGRect(x: 0, y: 0, width: bounds.width * 0.6, height: bounds.height * 2)
        band.position = CGPoint(x: -bounds.width, y: bounds.midY)   // rests out of sight
        CATransaction.commit()
        sweep()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { sweep() }
    }

    private func sweep() {
        guard bounds.width > 0 else { return }
        let cross = CAKeyframeAnimation(keyPath: "position.x")
        cross.values = [-bounds.width, -bounds.width, bounds.width * 2]
        cross.keyTimes = [0, 0.6, 1]   // waits for 60% of the time, then crosses
        cross.duration = 7
        cross.beginTime = band.convertTime(startedAt, from: nil)
        cross.repeatCount = .infinity
        cross.isRemovedOnCompletion = false
        band.add(cross, forKey: "sweep")
    }
}
