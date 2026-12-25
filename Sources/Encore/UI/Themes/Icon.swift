// Draws the icons listed in IconPaths.swift.

import SwiftUI

/// One of the app's own icons: `Icon("home")`. It takes the text colour around it.
struct Icon: View {
    let name: String
    var size: CGFloat = 18
    init(_ name: String, _ size: CGFloat = 18) { self.name = name; self.size = size }

    var body: some View {
        let filled = IconPaths.filled[name] != nil
        let u = size / 24
        IconShape(name: name)
            .stroke(style: StrokeStyle(lineWidth: (filled ? 2.6 : 1.8) * u, lineCap: .round, lineJoin: .round))
            .background { if filled { IconShape(name: name).fill() } }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    static func exists(_ name: String) -> Bool { IconPaths.lines[name] != nil || IconPaths.filled[name] != nil }
}

struct IconShape: Shape {
    let name: String
    func path(in r: CGRect) -> Path {
        IconShape.path(name).applying(CGAffineTransform(translationX: r.minX, y: r.minY).scaledBy(x: r.width / 24, y: r.height / 24))
    }

    nonisolated(unsafe) private static var made: [String: Path] = [:]
    private static let lock = NSLock()
    private static func path(_ name: String) -> Path {
        lock.lock(); defer { lock.unlock() }
        if let p = made[name] { return p }
        let p = SVGPath.parse(IconPaths.lines[name] ?? IconPaths.filled[name] ?? "")
        made[name] = p
        return p
    }
}

/// Reads the path notation of SVG (all commands except the short curves T and Q, which the icons don't use).
enum SVGPath {
    static func parse(_ text: String) -> Path {
        var path = Path(), at = CGPoint.zero, start = CGPoint.zero, control = CGPoint.zero
        let chars = Array(text)
        var i = 0
        func skip() { while i < chars.count, chars[i] == " " || chars[i] == "," { i += 1 } }
        func number() -> CGFloat {
            skip()
            var s = "", dot = false
            while i < chars.count {
                let c = chars[i]
                if (c == "-" || c == "+") && !s.isEmpty { break }
                if c == "." { if dot { break }; dot = true } else if !c.isNumber && c != "-" && c != "+" { break }
                s.append(c); i += 1
            }
            return CGFloat(Double(s) ?? 0)
        }
        // The two switches of an arc are single digits, often written without a gap after them.
        func flag() -> Bool { skip(); defer { i += 1 }; return i < chars.count && chars[i] == "1" }
        func more() -> Bool { skip(); return i < chars.count && !chars[i].isLetter }

        while i < chars.count {
            skip()
            guard i < chars.count else { break }
            let command = chars[i]; i += 1
            let relative = command.isLowercase
            func point() -> CGPoint { let x = number(), y = number(); return relative ? CGPoint(x: at.x + x, y: at.y + y) : CGPoint(x: x, y: y) }
            switch command.uppercased() {
            case "M":
                at = point(); start = at; path.move(to: at)
                while more() { at = point(); path.addLine(to: at) }
            case "L": while more() { at = point(); path.addLine(to: at) }
            case "H": while more() { let x = number(); at.x = relative ? at.x + x : x; path.addLine(to: at) }
            case "V": while more() { let y = number(); at.y = relative ? at.y + y : y; path.addLine(to: at) }
            case "C": while more() { let a = point(), b = point(), c = point(); path.addCurve(to: c, control1: a, control2: b); control = b; at = c }
            case "S":
                var first = true
                while more() {
                    let a = first && control == .zero ? at : CGPoint(x: 2 * at.x - control.x, y: 2 * at.y - control.y)
                    let b = point(), c = point()
                    path.addCurve(to: c, control1: a, control2: b); control = b; at = c; first = false
                }
            case "A":
                while more() {
                    let rx = number(), ry = number(), turn = number(), large = flag(), sweep = flag(), end = point()
                    arc(&path, from: at, to: end, rx: rx, ry: ry, turn: turn * .pi / 180, large: large, sweep: sweep)
                    at = end
                }
            case "Z": path.closeSubpath(); at = start
            default: return path
            }
            if !"CS".contains(command.uppercased()) { control = .zero }
        }
        return path
    }

    /// An arc between two points, as SVG describes it (its appendix B.2.4 gives the sums).
    private static func arc(_ path: inout Path, from a: CGPoint, to b: CGPoint, rx: CGFloat, ry: CGFloat, turn: CGFloat, large: Bool, sweep: Bool) {
        guard a != b, rx > 0, ry > 0 else { path.addLine(to: b); return }
        let dx = (a.x - b.x) / 2, dy = (a.y - b.y) / 2
        let x = cos(turn) * dx + sin(turn) * dy, y = -sin(turn) * dx + cos(turn) * dy
        let grow = max(1, sqrt(x * x / (rx * rx) + y * y / (ry * ry)))
        let rx = rx * grow, ry = ry * grow
        let top = rx * rx * ry * ry - rx * rx * y * y - ry * ry * x * x
        let k = (large == sweep ? -1 : 1) * sqrt(max(0, top / (rx * rx * y * y + ry * ry * x * x)))
        let cx = k * rx * y / ry, cy = -k * ry * x / rx
        let centre = CGPoint(x: cos(turn) * cx - sin(turn) * cy + (a.x + b.x) / 2, y: sin(turn) * cx + cos(turn) * cy + (a.y + b.y) / 2)
        let from = atan2((y - cy) / ry, (x - cx) / rx), to = atan2((-y - cy) / ry, (-x - cx) / rx)
        var part = to - from
        if sweep, part < 0 { part += 2 * .pi } else if !sweep, part > 0 { part -= 2 * .pi }
        let steps = max(1, Int(ceil(abs(part) / (.pi / 2)))), step = part / CGFloat(steps), handle = 4 / 3 * tan(step / 4)
        let place = CGAffineTransform(translationX: centre.x, y: centre.y).rotated(by: turn).scaledBy(x: rx, y: ry)
        for n in 0..<steps {
            let p = from + CGFloat(n) * step, q = p + step
            path.addCurve(to: CGPoint(x: cos(q), y: sin(q)).applying(place),
                          control1: CGPoint(x: cos(p) - handle * sin(p), y: sin(p) + handle * cos(p)).applying(place),
                          control2: CGPoint(x: cos(q) + handle * sin(q), y: sin(q) - handle * cos(q)).applying(place))
        }
    }
}
