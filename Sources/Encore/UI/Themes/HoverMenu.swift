// The small menus beside the sidebar: when they open, and when they stay open while the pointer goes over to them.

import AppKit
import SwiftUI

/// A menu opens after a short wait, so passing over the sidebar opens nothing. It stays open while the pointer moves towards it,
/// inside the triangle between the pointer and the near side of the menu. Outside that triangle it closes at once.
@MainActor
final class HoverMenu: ObservableObject {
    /// The entry whose menu is open.
    @Published private(set) var open: String?
    /// Where the entries and the open menu are, in the sidebar's own coordinates.
    var entries: [String: CGRect] = [:]
    var menu: CGRect = .zero
    /// A view as large as the sidebar; it tells where the pointer is.
    let probe = Probe()
    private var waiting: Task<Void, Never>?
    private var watching: Task<Void, Never>?

    static let wait = 0.16
    /// Standing still this long on the way to the menu counts as leaving.
    static let rest = 0.35

    /// The pointer came to an entry, or left it.
    func point(at name: String, _ inside: Bool) {
        guard open == nil else { return } // `watch` looks after an open menu
        waiting?.cancel()
        if inside { waiting = Task { try? await Task.sleep(for: .seconds(Self.wait)); if !Task.isCancelled { show(name) } } }
    }

    func close() {
        waiting?.cancel(); watching?.cancel()
        if open != nil { withAnimation(.easeOut(duration: 0.12)) { open = nil } }
    }

    private func show(_ name: String) {
        menu = .zero
        withAnimation(.spring(duration: 0.24, bounce: 0)) { open = name }
        watching?.cancel()
        watching = Task { await watch(name) }
    }

    /// Follows the pointer while a menu is open. It ends with the menu.
    private func watch(_ name: String) async {
        var from = probe.pointer, last = from, still = Date()
        while !Task.isCancelled {
            let p = probe.pointer
            if hypot(p.x - last.x, p.y - last.y) > 2 { last = p; still = Date() }
            if entries[name]?.contains(p) == true { from = p }
            else if menu != .zero, !menu.insetBy(dx: -8, dy: -8).contains(p),
                    !Self.isHeading(p, from: from, to: menu) || Date().timeIntervalSince(still) > Self.rest {
                // On another entry with a menu, that one opens without a wait.
                if let next = entries.first(where: { $0.key != name && $0.value.contains(p) })?.key { show(next) } else { close() }
                return
            }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    /// Whether `p` lies in the triangle between where the pointer left the entry and the near side of the menu.
    static func isHeading(_ p: CGPoint, from: CGPoint, to menu: CGRect) -> Bool {
        let a = CGPoint(x: from.x - 8, y: from.y), b = CGPoint(x: menu.minX, y: menu.minY - 8), c = CGPoint(x: menu.minX, y: menu.maxY + 8)
        func side(_ u: CGPoint, _ v: CGPoint) -> CGFloat { (v.x - u.x) * (p.y - u.y) - (v.y - u.y) * (p.x - u.x) }
        let s = [side(a, b), side(b, c), side(c, a)]
        return s.allSatisfy { $0 >= 0 } || s.allSatisfy { $0 <= 0 }
    }

    final class Probe: NSView {
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        var pointer: CGPoint { window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) } ?? CGPoint(x: -1000, y: -1000) }
    }
}

/// Puts the probe behind the sidebar.
struct PointerProbe: NSViewRepresentable {
    let menu: HoverMenu
    func makeNSView(context: Context) -> NSView { menu.probe }
    func updateNSView(_ v: NSView, context: Context) {}
}
