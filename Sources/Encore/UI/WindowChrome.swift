// The window itself: close/minimise/zoom buttons, and the area you can drag it by.

import QuartzCore
import SwiftUI
import AppKit
import Combine

// MARK: - Window chrome

/// Window setup: draggable background, content under the title bar, and the
/// close / minimise / zoom buttons inset so they sit neatly inside the sidebar.
struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            guard let w = v.window else { return }
            // Not movable by background: with that on, AppKit recomputes the window's
            // drag region over every view on each update (5×/s during playback),
            // which was most of the app's CPU while playing. The top bar is the drag
            // area instead (WindowDragArea), like a native title bar.
            w.isMovableByWindowBackground = false
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.styleMask.insert(.fullSizeContentView)
            w.backgroundColor = .black
            // Testing aid: `open --args -debugWindowSize 980x620` launches at an exact size.
            if let spec = UserDefaults.standard.string(forKey: "debugWindowSize") {
                let parts = spec.split(separator: "x").compactMap { Double($0) }
                if parts.count == 2, let screen = w.screen ?? NSScreen.main {
                    let vf = screen.visibleFrame
                    let size = NSSize(width: min(parts[0], vf.width), height: min(parts[1], vf.height))
                    w.setFrame(NSRect(x: vf.minX + 20, y: vf.maxY - size.height - 20, width: size.width, height: size.height), display: true)
                }
            }
            context.coordinator.attach(w)
            if let cv = w.contentView { PerfMonitor.shared.start(in: cv) }
        }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
    func makeCoordinator() -> TrafficLights { TrafficLights() }

    final class TrafficLights: NSObject {
        /// Close button's left edge, and the vertical centre shared with the top bar row.
        static private(set) var left: CGFloat = 20
        static var centerY: CGFloat = ContentView.topBarHeight / 2
        private static var all: [TrafficLights] = []

        /// Called by the top bar with its row's measured centre, so the buttons
        /// line up with the row exactly, whatever its final position.
        static func align(toRowMidY y: CGFloat) {
            guard y > 0, abs(y - centerY) > 0.25 else { return }
            centerY = y
            all.forEach { $0.apply() }
        }
        /// Slightly larger than the system's buttons. The themes use the system's size, over their slim sidebar.
        static private(set) var scale: CGFloat = 1.2
        static private(set) var spacing: CGFloat = 24
        static func size(slim: Bool, left x: CGFloat) {
            guard x != left || (scale == 1) != slim else { return }
            left = x; scale = slim ? 1 : 1.2; spacing = slim ? 20 : 24
            all.forEach { $0.apply() }
        }
        private weak var window: NSWindow?
        private var observers: [NSObjectProtocol] = []
        private var baseSize: NSSize?
        private var applying = false

        func attach(_ w: NSWindow) {
            window = w
            Self.all.append(self)
            let names: [Notification.Name] = [NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification,
                                              NSWindow.didExitFullScreenNotification, NSWindow.didBecomeKeyNotification,
                                              NSWindow.didResignKeyNotification, NSWindow.didUpdateNotification,
                                              NSWindow.didBecomeMainNotification]
            for n in names {
                observers.append(NotificationCenter.default.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in
                    self?.apply()
                })
            }
            // AppKit re-lays out the buttons on its own at times; put them back
            // whenever one of them moves.
            for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                guard let b = w.standardWindowButton(type) else { continue }
                b.postsFrameChangedNotifications = true
                observers.append(NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: b, queue: .main) { [weak self] _ in
                    self?.apply()
                })
            }
            apply()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.apply() }
        }

        func apply() {
            if applying {
                // A change arrived mid-apply; settle it on the next pass.
                DispatchQueue.main.async { [weak self] in self?.apply() }
                return
            }
            guard let w = window, !w.styleMask.contains(.fullScreen),
                  let close = w.standardWindowButton(.closeButton),
                  let titlebar = close.superview, let container = titlebar.superview else { return }
            applying = true
            defer { applying = false }
            if baseSize == nil { baseSize = close.bounds.size }
            let base = baseSize!
            let size = NSSize(width: (base.width * Self.scale).rounded(), height: (base.height * Self.scale).rounded())
            // Title bar area tall enough for the moved buttons, but only as wide as
            // them so it never swallows clicks meant for our own top-bar controls.
            let height = Self.centerY + size.height / 2 + 8
            let width = Self.left + 2 * Self.spacing + size.width + 10
            var f = container.frame
            if abs(f.height - height) > 0.5 || abs(f.width - width) > 0.5 || abs(f.origin.y - (w.frame.height - height)) > 0.5 {
                f.origin.x = 0
                f.origin.y = w.frame.height - height
                f.size = NSSize(width: width, height: height)
                container.frame = f
                titlebar.frame = container.bounds
            }
            for (i, type) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
                guard let b = w.standardWindowButton(type) else { continue }
                let target = NSRect(x: Self.left + CGFloat(i) * Self.spacing,
                                    y: (titlebar.bounds.height - Self.centerY - size.height / 2).rounded(),
                                    width: size.width, height: size.height)
                if b.frame != target { b.frame = target }
                // Smaller bounds than frame → AppKit draws the button scaled up. Pin the
                // origin too: AppKit rescales bounds when it resizes the frame itself.
                let bounds = NSRect(origin: .zero, size: base)
                if b.bounds != bounds { b.bounds = bounds }
            }
        }

        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
}

/// Drag the window from here (the top bar's empty space), like a title bar.
/// Double-click zooms the window, following the system setting.
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                let action = UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") ?? "Maximize"
                if action == "Minimize" { window?.performMiniaturize(nil) } else if action != "None" { window?.performZoom(nil) }
                return
            }
            window?.performDrag(with: event)
        }
        override var mouseDownCanMoveWindow: Bool { true }
    }
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
