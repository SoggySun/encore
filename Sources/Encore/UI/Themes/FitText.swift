// Titles that always fit: a little smaller, on a second line where the design has one, or rolling past like a shop sign.

import AppKit
import SwiftUI

/// How big a title is drawn and where its lines break. Worked out once per title and width.
struct TextFit: Equatable {
    var size: CGFloat
    var lines: [String]
    var rolls = false

    /// Up to this many letters a title stays whole, however small it gets. Longer ones keep their size and roll.
    static let setLength = 16

    /// `measure` gives the width of a text at size 1.
    static func make(_ text: String, size z: CGFloat, width w: CGFloat, lines most: Int, lyric: Bool, measure: (String) -> CGFloat) -> TextFit {
        let one = measure(text)
        guard w > 0, one > 0 else { return TextFit(size: z, lines: [text]) }
        let words = whole(text.split(separator: " ").map(String.init))
        if !lyric {
            if one * z <= w { return TextFit(size: z, lines: [text]) }
            let k = w / (one * z), short = text.count <= setLength
            let squeezed = TextFit(size: (z * k * 9.85).rounded(.down) / 10, lines: [text])
            if most == 1 || k >= 0.88 { if k >= (short ? 0.45 : 0.88) { return squeezed } }
            if most > 1 {
                var v = z
                while v >= max(13, z * 0.74) {
                    if let lines = wrap(words, width: w / v, most: most, measure: measure) { return TextFit(size: v, lines: lines) }
                    v *= 0.96
                }
                if short, k >= 0.45 { return squeezed }
                return TextFit(size: z * 0.8, lines: [text], rolls: one * z * 0.8 > w)
            }
            return TextFit(size: z, lines: [text], rolls: true)
        }
        // Lyrics never roll: they get smaller, and may take more lines, until everything fits.
        var v = z
        while v >= 13 {
            let room = most + (v < z * 0.64 ? 1 : 0) + (v < z * 0.46 ? 1 : 0)
            if let lines = wrap(words, width: w / v, most: room, measure: measure) { return TextFit(size: v, lines: lines) }
            v *= 0.96
        }
        return TextFit(size: 13, lines: wrap(words, width: w / 13, most: 99, measure: measure) ?? [text])
    }

    /// Keeps marks that stand alone with their word (French writes « je t'aime » and "aimes ?"), so no row starts with one.
    private static func whole(_ words: [String]) -> [String] {
        var joined: [String] = []
        for word in words {
            if let last = joined.last, word.allSatisfy({ "?!:;»)…".contains($0) }) || last.hasSuffix("«") { joined[joined.count - 1] = last + " " + word } else { joined.append(word) }
        }
        return joined
    }

    /// Lines of about the same length, or nil when the words need more than `most` lines.
    private static func wrap(_ words: [String], width: CGFloat, most: Int, measure: (String) -> CGFloat) -> [String]? {
        func greedy(_ limit: CGFloat) -> [String]? {
            var lines: [String] = [], line = ""
            for word in words {
                let longer = line.isEmpty ? word : line + " " + word
                if measure(longer) <= limit { line = longer; continue }
                guard measure(word) <= limit, !line.isEmpty else { return nil }
                lines.append(line); line = word
            }
            lines.append(line)
            return lines.count <= most ? lines : nil
        }
        guard var best = greedy(width) else { return nil }
        var low = width * 0.4, high = width
        for _ in 0..<7 {
            let middle = (low + high) / 2
            if let lines = greedy(middle), lines.count <= best.count { best = lines; high = middle } else { low = middle }
        }
        return best
    }
}

/// A title in the theme's big letters (or plain ones) that never gets cut off.
struct FitText: NSViewRepresentable {
    enum Letters: Equatable { case poster, plain(NSFont.Weight) }

    let text: String
    let size: CGFloat
    var lines = 1
    var letters: Letters = .poster
    var colour: Color
    var centred = false
    /// Height of a line, as a part of the letter size. Poster letters sit tight.
    var lineHeight: CGFloat? = nil
    /// Extra space between letters, as a part of the letter size.
    var tracking: CGFloat? = nil
    /// Lyrics: take more lines rather than roll.
    var lyric = false
    /// Letters from here on are still to be sung, so they are fainter.
    var sung: Int? = nil
    /// Their colour; without one, the text's own at 55%.
    var unsung: Color? = nil
    @Environment(\.look) private var look
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeNSView(context: Context) -> TextView { TextView() }

    func updateNSView(_ v: TextView, context: Context) { v.set(sign(in: context.environment), colour: colour.resolve(in: context.environment).cgColor) }

    private func sign(in e: EnvironmentValues) -> Sign {
        let hand = e.look.theme == .mixtape
        let font: NSFont
        let plain: Bool
        switch letters {
        case .poster: font = e.look.theme.posterNS(100); plain = false
        case .plain(let w): font = .systemFont(ofSize: 100, weight: w); plain = true
        }
        return Sign(text: text, font: font, size: size, lines: lines, tracking: tracking ?? (plain ? -0.01 : hand ? 0 : -0.025),
                    lineHeight: lineHeight ?? (plain ? 1.25 : hand ? 1.1 : 0.92), plain: plain, centred: centred, lyric: lyric, sung: sung, unsung: unsung.map { NSColor(cgColor: $0.resolve(in: e).cgColor) ?? .white },
                    calm: e.accessibilityReduceMotion)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView v: TextView, context: Context) -> CGSize? {
        let s = sign(in: context.environment), natural = s.width(text) * size + 1
        let offered = proposal.width.map { $0.isFinite ? $0 : natural } ?? natural
        let fit = s.fit(offered)
        return CGSize(width: centred || natural > offered || fit.lines.count > 1 ? offered : min(natural, offered), height: s.height(fit))
    }

    struct Sign: Equatable {
        var text: String, font: NSFont, size: CGFloat, lines: Int, tracking: CGFloat, lineHeight: CGFloat
        var plain: Bool, centred: Bool, lyric: Bool, sung: Int?, unsung: NSColor?, calm: Bool

        func width(_ s: String) -> CGFloat {
            // Apple's plain letters stand further apart when small, so they are measured at their own size.
            let at = plain ? size : 100, f = plain ? NSFont(descriptor: font.fontDescriptor, size: size) ?? font : font
            return NSAttributedString(string: s, attributes: [.font: f, .kern: tracking * at]).size().width / at
        }
        func fit(_ w: CGFloat) -> TextFit { TextFit.make(text, size: size, width: w, lines: lines, lyric: lyric, measure: width) }
        func height(_ f: TextFit) -> CGFloat { ceil(CGFloat(f.lines.count) * f.size * lineHeight + (plain ? 0 : f.size * 0.16)) }
    }

    final class TextView: NSView {
        private var sign: Sign?, colour: CGColor?, width: CGFloat = -1
        private let strip = CALayer()

        override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.addSublayer(strip) }
        required init?(coder: NSCoder) { fatalError() }
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func set(_ new: Sign, colour c: CGColor) {
            guard new != sign || c != colour else { return }
            sign = new; colour = c; width = -1; needsLayout = true
        }

        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); width = -1; needsLayout = true }

        override func layout() {
            super.layout()
            guard let sign, let colour, bounds.width != width else { return }
            width = bounds.width
            let fit = sign.fit(width), font = NSFont(descriptor: sign.font.fontDescriptor, size: fit.size) ?? sign.font
            CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
            strip.sublayers?.forEach { $0.removeFromSuperlayer() }
            strip.removeAnimation(forKey: "roll")
            strip.frame = bounds
            let box = fit.size * sign.lineHeight, top = sign.plain ? 0 : fit.size * 0.02
            var passed = 0
            for (n, line) in fit.lines.enumerated() {
                let s = NSMutableAttributedString(string: line, attributes: [.font: font, .kern: sign.tracking * fit.size, .foregroundColor: NSColor(cgColor: colour) ?? .white])
                if let sung = sign.sung, sung < passed + line.count {
                    let from = max(0, sung - passed)
                    let faint = sign.unsung ?? (NSColor(cgColor: colour) ?? .white).withAlphaComponent(0.55 * colour.alpha)
                    s.addAttribute(.foregroundColor, value: faint, range: NSRange(location: (line as NSString).length * from / max(1, line.count), length: (line as NSString).length - (line as NSString).length * from / max(1, line.count)))
                }
                passed += line.count + 1
                let natural = s.size()
                let x = sign.centred && !fit.rolls ? (width - natural.width) / 2 : 0
                let gap = max(36, fit.size * 0.7)
                for copy in 0..<(fit.rolls ? 2 : 1) {
                    let l = CATextLayer()
                    l.contentsScale = window?.backingScaleFactor ?? 2
                    l.string = s
                    l.frame = CGRect(x: x + CGFloat(copy) * (natural.width + gap), y: top + CGFloat(n) * box + (box - natural.height) / 2,
                                     width: ceil(natural.width) + fit.size * 0.1, height: ceil(natural.height))
                    strip.addSublayer(l)
                }
                if fit.rolls, !sign.calm {
                    // Rests a moment at the start, then passes by at an even pace.
                    let far = natural.width + gap, seconds = Double(far / (26 + fit.size * 0.55)) * 1.14
                    let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
                    a.values = [0, 0, -far]; a.keyTimes = [0, 0.12, 1]; a.duration = seconds; a.repeatCount = .infinity
                    strip.add(a, forKey: "roll")
                }
            }
            if fit.rolls {
                let fade = CAGradientLayer()
                fade.frame = bounds.insetBy(dx: 0, dy: -fit.size * 0.3); fade.startPoint = CGPoint(x: 0, y: 0.5); fade.endPoint = CGPoint(x: 1, y: 0.5)
                fade.colors = [NSColor.black.cgColor, NSColor.black.cgColor, NSColor.clear.cgColor]
                fade.locations = [0, NSNumber(value: Double(max(0, width - 26) / max(width, 1))), 1]
                layer?.mask = fade
            } else { layer?.mask = nil }
            layer?.masksToBounds = false
            setAccessibilityElement(true); setAccessibilityRole(.staticText); setAccessibilityLabel(sign.text)
        }
    }
}
