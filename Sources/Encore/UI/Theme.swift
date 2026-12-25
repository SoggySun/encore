import QuartzCore
import SwiftUI
import AppKit
import Combine

// MARK: - Liquid Glass

/// Liquid Glass on macOS 26+, frosted material with a hairline edge before that.
struct GlassPanel: ViewModifier {
    var radius: CGFloat
    var tint: Color? = nil
    var interactive = false
    /// Bars that content scrolls under use the denser "regular" glass for legibility.
    var dense = false
    /// The sidebar and player bar: frosted or clear glass, per Settings.
    var bar = false
    @ObservedObject private var prefs = Prefs.shared

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if prefs.glassStyle == .solid {
            content
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.96), in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.08), lineWidth: 0.5))
        } else if prefs.glassStyle == .frosted {
            content
                .background(.regularMaterial.opacity(0.6 + prefs.glassTint), in: shape)
                .background((tint ?? .clear), in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.6))
        } else if #available(macOS 26.0, *) {
            if bar && prefs.barSurface == .frosted {
                // Frosted under the glass: what's behind is blurred, not readable.
                content
                    .background(.thinMaterial, in: shape)
                    .glassEffect(glass, in: .rect(cornerRadius: radius))
            } else {
                content.glassEffect(glass, in: .rect(cornerRadius: radius))
            }
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .background((tint ?? .clear), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.06)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 0.7))
        }
    }

    @available(macOS 26.0, *)
    private var glass: Glass {
        // "Clear" glass: more transparent and refractive (true liquid look) than the
        // frosted "regular" variant; a light dark tint keeps text readable.
        // Always the clear (lensing) variant, like Apple Music's floating bars; the
        // transparency setting controls how much tint sits in the glass everywhere.
        var g = Glass.clear
        // Clear Liquid Glass bars get a lighter tint, so they stay see-through.
        let clearBar = bar && prefs.barSurface == .liquid
        g = g.tint(Color.black.opacity(min(0.85, prefs.glassTint * (clearBar ? 0.6 : 1) + (dense && !clearBar ? 0.14 : 0) + (tint == nil ? 0 : 0.04))))
        if interactive { g = g.interactive() }
        return g
    }
}

extension View {
    /// Light, static surface for cards that scroll (glass inside scrolling
    /// content has to be re-rendered every frame; this doesn't).
    func cardSurface(_ radius: CGFloat = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(shape.fill(Color.primary.opacity(0.07)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.04)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 0.6))
    }

    func glassPanel(_ radius: CGFloat = 18, tint: Color? = nil, interactive: Bool = false, dense: Bool = false, bar: Bool = false) -> some View {
        modifier(GlassPanel(radius: radius, tint: tint, interactive: interactive, dense: dense, bar: bar))
    }

    /// Frosted-glass panel for lists that float over busy content (the queue): a
    /// blur strong enough that text behind can't be read, without darkening it.
    func readablePanel(_ radius: CGFloat = 20) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(Color.white.opacity(0.06), in: shape)
            .background(.regularMaterial, in: shape)
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.06)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 0.7))
    }

    /// Capsule buttons used across the app: `prominent` is a solid accent pill
    /// for the main action, otherwise a soft translucent pill.
    func glassButton(prominent: Bool = false) -> some View {
        buttonStyle(CapsuleButtonStyle(prominent: prominent))
    }
}

// MARK: - Scroll activity

/// Tracks whether the user is scrolling right now (any scroll view). Hover
/// effects and parallax pause during scrolls so every frame goes to scrolling.
/// Deliberately not observable: reading it never triggers a re-render.
@MainActor
enum ScrollActivity {
    private(set) static var isScrolling = false
    /// Set by the developer scroll test (PerfMonitor) while it scrolls the page.
    static func setTestScrolling(_ v: Bool) { isScrolling = v }
    private static var lastEvent = Date.distantPast
    private static var monitor: Any?

    static func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { e in
            lastEvent = Date()
            if !isScrolling { isScrolling = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                if Date().timeIntervalSince(lastEvent) >= 0.17 { isScrolling = false }
            }
            return e
        }
    }
}

// MARK: - Cursor tracking for the parallax background

@MainActor
final class PointerTracker: ObservableObject {
    static let shared = PointerTracker()
    /// Normalised pointer position (0…1) within the window.
    @Published private(set) var point = CGPoint(x: 0.5, y: 0.5)
    private var lastUpdate = Date.distantPast

    func update(_ p: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0, !ScrollActivity.isScrolling else { return }
        let now = Date()
        guard now.timeIntervalSince(lastUpdate) > 1.0 / 60 else { return }
        lastUpdate = now
        point = CGPoint(x: min(max(p.x / size.width, 0), 1), y: min(max(p.y / size.height, 0), 1))
    }

    func reset() { point = CGPoint(x: 0.5, y: 0.5) }
}

// MARK: - Pill selector

/// The app's segmented control: a soft capsule track with a sliding accent
/// pill behind the selected option (replaces the boxy system segmented style).
struct PillPicker<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, title: String, symbol: String?)]
    var compact = false
    /// Sitting on a glass capsule already: no extra track fill (avoids a double edge).
    var onGlass = false
    /// Icons only (the titles become tooltips and VoiceOver labels).
    var iconOnly = false
    var tipEdge: VerticalEdge = .top
    @Namespace private var ns
    @State private var hovered: Value?
    /// 0…1: how far the sliding pill is stretched along its travel (squash and stretch).
    @State private var stretch: CGFloat = 0

    init(selection: Binding<Value>, options: [(Value, String, String?)], compact: Bool = false, onGlass: Bool = false,
         iconOnly: Bool = false, tipEdge: VerticalEdge = .top) {
        self._selection = selection
        self.options = options.map { (value: $0.0, title: $0.1, symbol: $0.2) }
        self.compact = compact
        self.onGlass = onGlass
        self.iconOnly = iconOnly
        self.tipEdge = tipEdge
    }

    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if look.isClassic || iconOnly || onGlass { classic } else {
            ThemedPips(chosen: $selection, options: options.map { ($0.value, $0.title) }, t: look.tones(scheme))
        }
    }

    private var classic: some View {
        // One continuous track; the selected option slides as a single capsule and
        // a hovered option gets a fainter capsule of the same shape — no seams.
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { opt in
                let on = opt.value == selection
                let button = Button {
                    guard opt.value != selection else { return }
                    // Stretch as it sets off, glide over, settle back to round on arrival.
                    withAnimation(.easeOut(duration: 0.1)) { stretch = 1 }
                    withAnimation(.spring(duration: 0.3, bounce: 0)) { selection = opt.value }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.spring(duration: 0.3, bounce: 0)) { stretch = 0 }
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let s = opt.symbol {
                            // The chosen option's icon is filled, as elsewhere in the app.
                            Image(systemName: s)
                                .font(.system(size: iconOnly ? 14 : (compact ? 10 : 11), weight: iconOnly ? .medium : .semibold))
                                .symbolVariant(on ? .fill : .none)
                        }
                        if !iconOnly { Text(opt.title).lineLimit(1) }
                    }
                    .font(.system(size: compact ? 11 : 12, weight: .semibold))
                    .padding(.horizontal, iconOnly ? 12 : (compact ? 11 : 14))
                    .padding(.vertical, compact ? 5 : 7)
                    .foregroundStyle(on ? Color.primary : Color.secondary)
                    .background {
                        if on {
                            Capsule()
                                .fill(Color.primary.opacity(0.18))
                                .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                                .scaleEffect(x: 1 + 0.12 * stretch, y: 1 - 0.12 * stretch)
                                .matchedGeometryEffect(id: "pill", in: ns)
                        } else if hovered == opt.value {
                            Capsule().fill(Color.primary.opacity(0.08))
                        }
                    }
                    .contentShape(Capsule())
                    .onHover { h in withAnimation(.easeOut(duration: 0.12)) { if h { hovered = opt.value } else if hovered == opt.value { hovered = nil } } }
                }
                .buttonStyle(PillOptionStyle())
                .accessibilityLabel(opt.title)
                if iconOnly { button.hoverTip(opt.title, edge: tipEdge) } else { button }
            }
        }
        .padding(onGlass ? 2 : 3)
        .background { if !onGlass { Capsule().fill(Color.primary.opacity(0.06)) } }
        .cursorSheen(Capsule(), strength: 0.12)
        .fixedSize()
    }
}

private struct PillOptionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

struct CapsuleButtonStyle: ButtonStyle {
    var prominent: Bool
    func makeBody(configuration: Configuration) -> some View { CapsuleBody(configuration: configuration, prominent: prominent) }

    private struct CapsuleBody: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        @State private var hover = false
        @Environment(\.isEnabled) private var enabled
        @Environment(\.controlSize) private var size
        @Environment(\.look) private var look
        @Environment(\.paint) private var paint

        var body: some View { if look.isClassic || prominent { classic } else { themed } }

        /// A soft pill, as every small button of the themes.
        private var themed: some View {
            configuration.label
                .letters(13, .bold).labelStyle(.titleAndIcon)
                .padding(.horizontal, size == .small ? 14 : 15).frame(height: size == .small ? 30 : size == .large ? 36 : 34)
                .background(paint.opacity(hover ? 0.2 : 0.14), in: Capsule()).contentShape(Capsule())
                .scaleEffect(configuration.isPressed ? 0.96 : 1).opacity(enabled ? 1 : 0.4)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .onHover { hover = $0 }
        }

        private var classic: some View {
            let large = size == .large || size == .extraLarge
            return configuration.label
                .font(.system(size: large ? 13 : 12, weight: .semibold))
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, large ? 16 : 12)
                .padding(.vertical, large ? 8 : 5)
                .frame(minHeight: large ? 32 : 26)
                .foregroundStyle(prominent ? (look.isClassic ? Color.white : Color(light: "#FFFFFF", dark: "#17131A")) : Color.primary)
                .background {
                    if prominent {
                        // Themes: black on light grounds, white on dark ones, so it stands out on any colour.
                        Capsule().fill(look.isClassic ? Color.accentColor : Color(light: "#17131A", dark: "#EDE8EA"))
                    } else {
                        Capsule().fill(Color.primary.opacity(configuration.isPressed ? 0.2 : (hover ? 0.15 : 0.1)))
                    }
                }
                .overlay(Capsule().strokeBorder(.white.opacity(prominent ? 0 : (hover ? 0.18 : 0.08)), lineWidth: 0.6))
                .cursorSheen(Capsule(), strength: prominent ? 0.28 : 0.18)
                .brightness(prominent && hover ? 0.06 : 0)
                .scaleEffect(configuration.isPressed ? 0.95 : 1)
                .opacity(enabled ? 1 : 0.45)
                .contentShape(Capsule())
                .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hover)
                .onHover { hover = $0 }
        }
    }
}

/// Sheets are separate windows and don't inherit the app's accent; re-apply it.
struct AppAccent: ViewModifier {
    @ObservedObject private var prefs = Prefs.shared
    func body(content: Content) -> some View {
        content.environment(\.look, prefs.look).tint(prefs.accentColor).accentColor(prefs.accentColor).preferredColorScheme(prefs.colorScheme)
    }
}
extension View { func appAccent() -> some View { modifier(AppAccent()) } }

extension Gradient {
    /// `color` fading along an ease-in-out curve: a plain two-stop fade shows a hard
    /// line where it starts and ends.
    static func easedFade(_ color: Color, opacity o: ClosedRange<Double>, reversed: Bool = false,
                          over r: ClosedRange<CGFloat> = 0...1) -> Gradient {
        Gradient(stops: (0...8).map { i in
            let t = Double(i) / 8, e = t * t * (3 - 2 * t)
            let a = reversed ? o.upperBound - (o.upperBound - o.lowerBound) * e : o.lowerBound + (o.upperBound - o.lowerBound) * e
            return .init(color: color.opacity(a), location: r.lowerBound + (r.upperBound - r.lowerBound) * t)
        })
    }
}

// MARK: - Cursor sheen

/// A soft highlight that follows the pointer across a control (light catching
/// glass), so buttons visibly react to where the cursor is.
struct CursorSheen<S: Shape>: ViewModifier {
    let shape: S
    var strength: Double = 0.2
    @State private var point: CGPoint?

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { g in
                    if let p = point {
                        RadialGradient(colors: [.white.opacity(strength), .white.opacity(0)],
                                       center: UnitPoint(x: p.x / max(g.size.width, 1), y: p.y / max(g.size.height, 1)),
                                       startRadius: 0, endRadius: max(g.size.width, g.size.height) * 0.8)
                            .blendMode(.plusLighter)
                            .transition(.opacity)
                    }
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let p):
                    if point == nil { withAnimation(.easeOut(duration: 0.15)) { point = p } } else { point = p }
                case .ended:
                    withAnimation(.easeOut(duration: 0.25)) { point = nil }
                }
            }
    }
}

extension View {
    func cursorSheen<S: Shape>(_ shape: S, strength: Double = 0.2) -> some View { modifier(CursorSheen(shape: shape, strength: strength)) }
}

/// Motion used for sliding panels (sidebar, queue): a soft, slightly fluid spring.
enum Motion {
    static let panel = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// Everyday UI (dropdowns, popovers, presses, hovers): 250 ms, no overshoot.
    static let snappy = Animation.spring(duration: 0.25, bounce: 0)
    /// Popovers and menus grow from 95% (never from nothing) and leave faster than they came.
    static func popover(anchor: UnitPoint = .top) -> AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.95, anchor: anchor)),
                    removal: .opacity.animation(.easeIn(duration: 0.12)))
    }
}

/// Shared by the rows of one list, so only the first screenful animates on open;
/// rows scrolled back into view later (re-created by a lazy stack) just appear.
final class StaggerClock { var start: CFTimeInterval? }

/// The rows of a freshly shown list come in one after another.
struct StaggerIn: ViewModifier {
    let index: Int
    let clock: StaggerClock
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 6)
            .onAppear {
                guard !shown else { return }
                let now = CACurrentMediaTime()
                let start = clock.start ?? now
                clock.start = start
                guard index < 14, now - start < 0.4, !reduceMotion else { shown = true; return }
                withAnimation(.easeOut(duration: 0.25).delay(Double(index) * 0.025)) { shown = true }
            }
    }
}

extension View {
    func staggerIn(_ index: Int, _ clock: StaggerClock) -> some View { modifier(StaggerIn(index: index, clock: clock)) }
}
