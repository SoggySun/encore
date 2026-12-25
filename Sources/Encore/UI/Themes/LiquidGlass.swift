// The glass of the players: clear, with the page bending through its edges.

import SwiftUI

/// Apple's Liquid Glass, left clear at the edges. Behind the words lies a soft tint, so they stay readable.
/// Settings › Panels turns it into frosted or solid panels.
struct LiquidGlass: ViewModifier {
    let radius: CGFloat
    let t: Tones
    /// How much of the tint lies behind the words, 0…1.
    var tint: Double = 0.42
    @ObservedObject private var prefs = Prefs.shared
    @Environment(\.plainGlass) private var plain

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let fill = t.dark ? t.page.mixed(with: .white, 0.05).color : .white
        switch plain ? .solid : prefs.glassStyle {
        case .solid:
            content.background(fill, in: shape).overlay(shape.strokeBorder(t.line, lineWidth: 1)).modifier(Lift())
        case .frosted:
            content.background(fill.opacity(0.35), in: shape).background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(t.dark ? 0.16 : 0.6), lineWidth: 1)).modifier(Lift())
        case .liquid:
            let body = content.background {
                // Stops short of the edge and is soft there, so the edge stays clear glass.
                // No line around it: the bend of the glass is the edge, and it melts into the page.
                RoundedRectangle(cornerRadius: max(0, radius - 7), style: .continuous)
                    .fill((t.dark ? t.page.color : .white).opacity(tint * (0.75 + prefs.glassTint) * (t.dark ? 1 : 1.5))).padding(7).blur(radius: 6)
            }
            if #available(macOS 26.0, *) {
                // On a layer of its own: on the words it would wash out their colours.
                // The system draws a bright line on the rim of its glass. The glass is made a little larger and that line cut off,
                // so the page bends into the edge and nothing marks it.
                let cut: CGFloat = 1.5
                body.background {
                    Color.clear.glassEffect(.clear, in: RoundedRectangle(cornerRadius: radius + cut, style: .continuous)).padding(-cut).clipShape(shape)
                }
                .modifier(Lift())
            } else {
                body.background(.ultraThinMaterial, in: shape).modifier(Lift())
            }
        }
    }

    private struct Lift: ViewModifier {
        func body(content: Content) -> some View { content.shadow(color: .black.opacity(0.26), radius: 18, y: 10) }
    }
}

extension View {
    func liquidGlass(_ radius: CGFloat, _ t: Tones, tint: Double = 0.42) -> some View { modifier(LiquidGlass(radius: radius, t: t, tint: tint)) }
}
