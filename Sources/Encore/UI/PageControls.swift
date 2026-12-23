// Small controls the pages share: filter field, row of chips, pill button.

import SwiftUI

struct ChipStyle: ButtonStyle {
    var selected: Bool
    var fill = false
    func makeBody(configuration: Configuration) -> some View { ChipBody(configuration: configuration, selected: selected, fill: fill) }

    private struct ChipBody: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        let fill: Bool
        @State private var hover = false
        var body: some View {
            configuration.label
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 14).padding(.vertical, fill ? 9 : 6)
                .frame(maxWidth: fill ? .infinity : nil)
                .foregroundStyle(selected ? Color(nsColor: .windowBackgroundColor) : .primary)
                .background(Capsule().fill(selected ? Color.primary : Color.primary.opacity(configuration.isPressed ? 0.26 : (hover ? 0.2 : 0.08))))
                .overlay(Capsule().strokeBorder(Color.white.opacity(hover ? 0.3 : 0.06), lineWidth: 0.7))
                .cursorSheen(Capsule(), strength: selected ? 0.1 : 0.22)
                .contentShape(Capsule())
                .scaleEffect(configuration.isPressed ? 0.97 : (hover ? 1.03 : 1))
                .animation(.easeOut(duration: 0.15), value: hover)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .onHover { hover = $0 }
        }
    }
}

/// Compact search capsule for filtering a list in place.
struct FilterField: View {
    @Binding var text: String
    var prompt = "Filter songs"
    @FocusState private var focused: Bool
    @State private var hover = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(focused ? Color.accentColor : .secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 12))
                }
                .accessibilityLabel("Clear")
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(Capsule().fill(Color.primary.opacity(focused ? 0.12 : (hover ? 0.1 : 0.07))))
        .overlay(Capsule().strokeBorder(focused ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: focused ? 1 : 0.6))
        .contentShape(Capsule())
        .onHover { hover = $0 }
        .onTapGesture { focused = true }
        .animation(.easeOut(duration: 0.15), value: focused)
        .animation(.easeOut(duration: 0.15), value: text.isEmpty)
    }
}

/// Mood/genre chips in one row that scrolls sideways (trackpad swipe or arrows).
struct ChipScroller: View {
    let chips: [Chip]
    let selected: String?
    let onTap: (Chip) -> Void
    @State private var pos: String?
    static let chipWidth: CGFloat = 128

    var body: some View {
        GeometryReader { g in
            let perPage = max(1, Int((g.size.width - 80) / (Self.chipWidth + 8)))
            let index = chips.firstIndex { $0.title == pos } ?? 0
            HStack(spacing: 10) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(chips) { c in
                            Button(c.title) { onTap(c) }
                                .buttonStyle(ChipStyle(selected: selected == c.title, fill: true))
                                .frame(width: Self.chipWidth)
                                .id(c.title)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.never)
                .scrollPosition(id: $pos, anchor: .leading)
                .scrollTargetBehavior(.viewAligned)
                // Soft fade where chips run off the edge.
                .mask(HStack(spacing: 0) {
                    LinearGradient(gradient: .easedFade(.black, opacity: 0...1), startPoint: .leading, endPoint: .trailing)
                        .frame(width: index > 0 ? 18 : 0)
                    Color.black
                    LinearGradient(gradient: .easedFade(.black, opacity: 0...1, reversed: true), startPoint: .leading, endPoint: .trailing)
                        .frame(width: index + perPage < chips.count ? 18 : 0)
                })
                HStack(spacing: 2) {
                    Button { scroll(to: max(0, index - perPage)) } label: { Image(systemName: "chevron.left") }
                        .disabled(index == 0)
                    Button { scroll(to: min(chips.count - 1, index + perPage)) } label: { Image(systemName: "chevron.right") }
                        .disabled(index + perPage >= chips.count)
                }
                .buttonStyle(BarIconStyle(size: 13))
                .pinnedToTrailingEdge()
            }
        }
        .frame(height: 34)
    }

    private func scroll(to i: Int) {
        withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3)) { pos = chips[i].title }
    }
}

/// High-contrast white pill (e.g. "Subscribe"): clearly different from the quiet
/// glass "Subscribed" state.
struct SolidPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Capsule().fill(.white.opacity(configuration.isPressed ? 0.8 : 0.95)))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}
