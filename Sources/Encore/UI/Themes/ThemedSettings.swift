// The controls of Settings as the themes draw them: rows, switches, choices, sliders, and the themes and colours to pick from.
// Classic keeps its own look in SettingsParts.swift and Theme.swift; those views pick between the two.

import SwiftUI

extension View {
    /// Swaps a Classic control for the themes' own version of it.
    func orThemed<V: View>(@ViewBuilder _ themed: @escaping (Tones) -> V) -> some View { modifier(OrThemed(themed: themed)) }
}

private struct OrThemed<V: View>: ViewModifier {
    let themed: (Tones) -> V
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View { if look.isClassic { content } else { themed(look.tones(scheme)) } }
}

/// One setting: its name (and what it does) at the left, its control at the right, or below when there's no room beside it.
struct ThemedRow<Control: View>: View {
    let label: String
    var detail: String? = nil
    /// Off for the first row of a page, which has nothing above it.
    var line = true
    @ViewBuilder let control: () -> Control
    @Environment(\.paint) private var paint

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { words; control() }
            VStack(alignment: .leading, spacing: 8) { words; control() }
        }
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading).padding(.vertical, 9)
        .overlay(alignment: .top) { if line { Rectangle().fill(paint.opacity(0.16)).frame(height: 1) } }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).letters(14, .semibold)
            if let detail { Text(detail).letters(12.5).opacity(0.75) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(minWidth: 90, idealWidth: 190, maxWidth: .infinity, alignment: .leading)
    }
}

/// A switch in the theme's colours.
struct ThemedSwitch: ToggleStyle {
    /// 1 is the size in Settings; lists use a smaller one.
    var scale: CGFloat = 1
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, scale: scale) }

    private struct Face: View {
        let configuration: Configuration
        let scale: CGFloat
        @Environment(\.look) private var look
        @Environment(\.colorScheme) private var scheme
        @Environment(\.paint) private var paint
        var body: some View {
            let on = configuration.isOn
            Button { withAnimation(.easeOut(duration: 0.16)) { configuration.isOn.toggle() } } label: {
                Circle().fill(on ? Color.ink : .white).frame(width: 22 * scale, height: 22 * scale)
                    .padding(3 * scale).frame(width: 46 * scale, height: 28 * scale, alignment: on ? .trailing : .leading)
                    .background(on ? look.tones(scheme).pill.color : paint.opacity(0.26), in: Capsule()).contentShape(Capsule())
            }
            .buttonStyle(Lively())
            .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
        }
    }
}

/// A row of choices with the chosen one in the theme's button colour. Too many for the room: a menu.
struct ThemedPips<Value: Hashable>: View {
    @Binding var chosen: Value
    let options: [(Value, String)]
    let t: Tones
    @Environment(\.paint) private var paint

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ForEach(options, id: \.0) { v, name in
                    Button { withAnimation(.easeOut(duration: 0.16)) { chosen = v } } label: {
                        Text(name).letters(13, .semibold).lineLimit(1).fixedSize().padding(.horizontal, 13).frame(height: 30)
                            .foregroundStyle(v == chosen ? Color.ink : paint)
                            .background(v == chosen ? t.pill.color : .clear, in: Capsule()).contentShape(Capsule())
                    }
                    .buttonStyle(Lively()).accessibilityAddTraits(v == chosen ? .isSelected : [])
                }
            }
            .padding(3).background(paint.opacity(0.12), in: Capsule())
            ThemedMenu(chosen: $chosen, options: options)
        }
    }
}

/// The same choice as a menu.
struct ThemedMenu<Value: Hashable>: View {
    @Binding var chosen: Value
    let options: [(Value, String)]
    @Environment(\.paint) private var paint

    var body: some View {
        Menu {
            Picker("", selection: $chosen) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 8) { Text(options.first { $0.0 == chosen }?.1 ?? "").letters(13, .semibold).lineLimit(1); Icon("down", 14) }
                .padding(.horizontal, 15).frame(height: 34).background(paint.opacity(0.14), in: Capsule()).contentShape(Capsule())
        }
        .menuStyle(.button).buttonStyle(Lively()).menuIndicator(.hidden).fixedSize()
    }
}

/// A slider: a thin line, filled up to a white knob, with its value (or its two ends) in words.
struct ThemedSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    /// The value in words. Without one, the ends are named.
    var text: String? = nil
    var ends: (String, String)? = nil
    var width: CGFloat = 170
    let t: Tones
    @Environment(\.paint) private var paint
    @Environment(\.isEnabled) private var enabled

    /// The value at a part (0 to 1) of the line, on the nearest step.
    static func value(at part: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        let v = range.lowerBound + min(max(part, 0), 1) * (range.upperBound - range.lowerBound)
        guard let step else { return v }
        return min(range.upperBound, range.lowerBound + ((v - range.lowerBound) / step).rounded() * step)
    }

    private func move(_ direction: Double) {
        let span = range.upperBound - range.lowerBound
        value = min(max(value + direction * (step ?? span / 20), range.lowerBound), range.upperBound)
    }

    var body: some View {
        let part = min(max((value - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
        HStack(spacing: 12) {
            if let ends { Text(ends.0).opacity(0.75) }
            ZStack(alignment: .leading) {
                Capsule().fill(paint.opacity(0.22)).frame(height: 6)
                Capsule().fill(t.pill.color).frame(width: width * part, height: 6)
                Circle().fill(.white).frame(width: 18, height: 18).shadow(color: .black.opacity(0.4), radius: 2, y: 1).offset(x: width * part - 9)
            }
            .frame(width: width, height: 28).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value = Self.value(at: $0.location.x / width, in: range, step: step) })
            .focusable(interactions: .activate)
            .onKeyPress(.leftArrow) { move(-1); return .handled }.onKeyPress(.rightArrow) { move(1); return .handled }
            .accessibilityElement().accessibilityLabel(label)
            .accessibilityValue(text ?? "\(Int((part * 100).rounded()))%")
            .accessibilityAdjustableAction { move($0 == .increment ? 1 : -1) }
            if let ends { Text(ends.1).opacity(0.75) }
            if let text { Text(text).monospacedDigit().lineLimit(1).fixedSize().frame(minWidth: 34, alignment: .leading) }
        }
        .letters(13, .semibold).opacity(enabled ? 1 : 0.4)
    }
}

/// A line to type in, shaped like the buttons beside it.
struct ThemedField: ViewModifier {
    var width: CGFloat = 180
    @Environment(\.paint) private var paint
    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).letters(13, .semibold).padding(.horizontal, 15).frame(width: width, height: 34).background(paint.opacity(0.14), in: Capsule())
    }
}

// MARK: - Appearance

/// The first rows of Settings › Appearance: the design, its colour, light or dark, sizes and the icon.
struct ThemedAppearance: View {
    @ObservedObject private var prefs = Prefs.shared
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let t = look.tones(scheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text("Design").letters(14, .semibold); Spacer(); classic }.frame(height: 18).padding(.top, 6).padding(.bottom, 12)
            ThemeTiles(t: t).padding(.bottom, 18)
            ThemedRow(label: "Colour") { ColourDots(t: t) }
            ThemedRow(label: "Light and dark") { ThemedPips(chosen: $prefs.appearance, options: [(.system, "Same as Mac"), (.light, "Light"), (.dark, "Dark")], t: t) }.help(SettingsHelp.text["Appearance"] ?? "")
            ThemedRow(label: "Artwork size") { ThemedPips(chosen: $prefs.cardSize, options: [(.medium, "Medium"), (.small, "Small"), (.large, "Large")], t: t) }.help(SettingsHelp.text["Artwork size"] ?? "")
            ThemedRow(label: "Animated covers") { Toggle("Animated covers", isOn: $prefs.animatedCovers).toggleStyle(ThemedSwitch()) }.help("The cover slowly drifts and catches the light. Off when Reduce Motion is on.")
            ThemedRow(label: "Panels") { ThemedPips(chosen: $prefs.glassStyle, options: Prefs.GlassStyle.allCases.map { ($0, $0.rawValue) }, t: t) }.help(SettingsHelp.text["Panels"] ?? "")
            ThemedRow(label: "App icon") { ThemedPips(chosen: $prefs.appIconStyle, options: Prefs.AppIconStyle.allCases.map { ($0, $0.rawValue) }, t: t) }.help(AppIconSettings.styleHelp(prefs.appIconStyle))
            ThemedRow(label: "Picture on the icon") { IconSymbols(t: t) }
        }
    }

    /// The way back to Encore without a design.
    private var classic: some View {
        Button { withAnimation(.easeOut(duration: 0.2)) { prefs.theme = .classic } } label: { Text("Use the Classic look").letters(13, .semibold).underline().contentShape(Rectangle()) }
            .buttonStyle(Lively()).help(AppTheme.classic.blurb)
    }
}

/// The designs in Settings while Encore still has its Classic look.
struct ClassicThemePicker: View {
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        SettingsCard("Design") {
            VStack(alignment: .leading, spacing: 14) {
                Text("Choose a design to change how all of Encore looks. The Classic look stays one click away.").font(.system(size: 12)).foregroundStyle(.secondary)
                ThemeTiles(t: look.tones(scheme))
            }
            .padding(.vertical, 12)
        }
    }
}

/// Every design as a small picture of itself.
private struct ThemeTiles: View {
    let t: Tones
    @State private var width: CGFloat = 1090
    private let themes = AppTheme.allCases.filter { $0 != .classic }

    var body: some View {
        let n = width > 415 ? 5 : width > 330 ? 4 : 3
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: n), spacing: 12) {
            ForEach(themes) { ThemeTile(theme: $0, w: columnWidth(width, n, 12), t: t) }
        }
        .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { width = $1 } })
    }
}

/// A design in small: its page, its lettering and its covers.
private struct ThemeTile: View {
    let theme: AppTheme
    let w: CGFloat
    let t: Tones
    @ObservedObject private var prefs = Prefs.shared
    @ObservedObject private var model = AppModel.shared
    @ObservedObject private var previews = ThemePreviews.shared
    @Environment(\.look) private var look
    /// Light or dark as the window is, also where a theme draws its settings on a dark side.
    private var dark: Bool { prefs.colorScheme.map { $0 == .dark } ?? (NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua) }

    var body: some View {
        let on = look.theme == theme, h = w / 1.6, side = h * 0.46, shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let palette = prefs.themeUsesAccent ? ThemePalette(from: prefs.chosenAccent) : theme.colours
        let small = ThemeLook(theme: theme, palette: palette), picture = previews.pictures[ThemePreviews.key(small, dark: dark)]
        Button { withAnimation(.easeOut(duration: 0.2)) { prefs.theme = theme } } label: {
            VStack(spacing: 8) {
                VStack(alignment: .leading, spacing: h * 0.06) {
                    Text(theme.rawValue).font(theme.poster(h * 0.22)).lineLimit(1).fixedSize().foregroundStyle(palette.words[0])
                    HStack(spacing: h * 0.06) {
                        ForEach(model.welcomeArt.prefix(4), id: \.self) { Artwork(url: $0, cornerRadius: theme == .bubble ? side / 2 : 5, size: side).frame(width: side, height: side) }
                    }
                    .fixedSize()
                }
                .padding(h * 0.1).frame(width: w, height: h, alignment: .topLeading)
                .background(palette.page)
                .overlay { if let picture { Image(decorative: picture, scale: 2).resizable().interpolation(.high).transition(.opacity) } }
                .animation(.easeOut(duration: 0.3), value: picture == nil)
                .clipShape(shape)
                .background { if on { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(t.pill.color).padding(-3) } }
                Text(theme.rawValue).letters(13, on ? .bold : .medium).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Lively())
        .environment(\.look, small)
        .task(id: "\(ThemePreviews.key(small, dark: dark))|\(model.welcomeItems.isEmpty)") { previews.want(small, dark: dark) }
        .help(theme.blurb).accessibilityLabel("\(theme.rawValue). \(theme.blurb)").accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The colours a theme can take: an accent colour, or the ones it comes with.
private struct ColourDots: View {
    let t: Tones
    @ObservedObject private var prefs = Prefs.shared
    @Environment(\.paint) private var paint

    var body: some View {
        HStack(spacing: 9) {
            ForEach(Prefs.accents, id: \.0) { name, colour in dot(name, ThemePalette(from: colour)) }
            Button { withAnimation(.easeOut(duration: 0.2)) { prefs.themeUsesAccent = false } } label: {
                let on = !prefs.themeUsesAccent
                Text("The theme's own").letters(13, .semibold).lineLimit(1).fixedSize().padding(.horizontal, 13).frame(height: 30)
                    .foregroundStyle(on ? Color.ink : paint).background(on ? t.pill.color : .clear, in: Capsule())
                    .padding(3).background(paint.opacity(0.12), in: Capsule()).contentShape(Capsule())
            }
            .buttonStyle(Lively()).accessibilityAddTraits(prefs.themeUsesAccent ? [] : .isSelected)
        }
    }

    private func dot(_ name: String, _ p: ThemePalette) -> some View {
        let on = prefs.themeUsesAccent && prefs.accent == name
        return Button { withAnimation(.easeOut(duration: 0.2)) { prefs.accent = name } } label: {
            Circle().fill(LinearGradient(stops: [.init(color: p.block, location: 0.5), .init(color: p.bright, location: 0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .environment(\.colorScheme, .light) // the full colours, also in dark mode
                .frame(width: 28, height: 28).overlay { if on { Circle().strokeBorder(paint, lineWidth: 2).padding(-2) } }
        }
        .buttonStyle(Lively(grows: 1.08)).hoverTip(name).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The five pictures the Dock icon can have.
private struct IconSymbols: View {
    let t: Tones
    @ObservedObject private var prefs = Prefs.shared
    var body: some View {
        HStack(spacing: 9) {
            ForEach(IconSymbol.allCases) { symbol in
                let on = prefs.appIconSymbol == symbol
                Button { withAnimation(.easeOut(duration: 0.2)) { prefs.appIconSymbol = symbol } } label: {
                    IconPreview(symbol: symbol, look: AppIcon.look(for: prefs.appIconStyle, symbol: symbol), tick: 0).frame(width: 46, height: 46)
                        .overlay { if on { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(t.pill.color, lineWidth: 3).padding(-3) } }
                }
                .buttonStyle(Lively(grows: 1.05)).help(symbol.rawValue).accessibilityLabel("\(symbol.rawValue) icon").accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// A colour of a well-known app.
struct PopularColour: View {
    let name: String
    let colour: Color
    let on: Bool
    let t: Tones
    @Environment(\.paint) private var paint
    var body: some View {
        HStack(spacing: 9) { Circle().fill(colour).frame(width: 16, height: 16); Text(name).letters(13, .semibold).lineLimit(1); Spacer(minLength: 0) }
            .padding(.horizontal, 13).frame(height: 34).foregroundStyle(on ? Color.ink : paint).background(on ? t.pill.color : paint.opacity(0.1), in: Capsule()).contentShape(Capsule())
    }
}
