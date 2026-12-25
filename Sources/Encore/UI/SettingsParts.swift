// The building blocks of a settings page: card, row, switch, help text.

import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// A settings group: small heading, rows separated by hairlines — no boxes.
struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.look) private var look
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) { self.title = title; self.content = content }
    var body: some View {
        if look.isClassic { classic } else {
            VStack(alignment: .leading, spacing: 0) {
                // The page is already called this.
                if title != AppModel.shared.settingsSection.rawValue { Text(title).letters(17, .bold).padding(.bottom, 12).accessibilityAddTraits(.isHeader) }
                content()
            }
            .buttonStyle(CapsuleButtonStyle(prominent: false))
        }
    }
    private var classic: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 6)
            Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 0.5)
            VStack(alignment: .leading, spacing: 0) { content() }
                .buttonStyle(CapsuleButtonStyle(prominent: false))
        }
    }
}

struct SettingsRow<Control: View>: View {
    let label: String
    let detail: String?
    @ViewBuilder let control: () -> Control
    @Environment(\.look) private var look
    init(_ label: String, detail: String? = nil, @ViewBuilder control: @escaping () -> Control) {
        let d = detail ?? SettingsHelp.text[label]
        self.label = label; self.detail = (d?.isEmpty ?? true) ? nil : d; self.control = control
    }
    var body: some View { if look.isClassic { classic } else { ThemedRow(label: label, detail: detail) { control().labelsHidden() } } }
    private var classic: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(size: 13, weight: .medium))
                if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 12)
            control().labelsHidden()
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 0.5) }
    }
}

struct SettingsToggle: View {
    let label: String
    let detail: String?
    @Binding var isOn: Bool
    @Environment(\.look) private var look
    init(_ label: String, _ isOn: Binding<Bool>, detail: String? = nil) {
        self.label = label; self._isOn = isOn; self.detail = detail ?? SettingsHelp.text[label]
    }
    var body: some View {
        SettingsRow(label, detail: detail) {
            if look.isClassic { Toggle("", isOn: $isOn).toggleStyle(.switch) } else { Toggle(label, isOn: $isOn).toggleStyle(ThemedSwitch()) }
        }
    }
}

/// One-line explanations shown under each setting.
enum SettingsHelp {
    static let text: [String: String] = [
        "Appearance": "Dark suits the artwork background best. System follows your Mac.",
        "Panels": "Liquid Glass refracts the background; Frosted is a classic blur; Solid is opaque and lightest on the GPU.",
        "Accent colour": "Colour of selections, the progress bar, active buttons and links.",
        "Artwork size": "Size of album and playlist tiles on Home, Explore and other pages.",
        "Animated artwork background": "The current song's artwork, blurred into colour, slowly moving behind everything.",
        "Motion": "How fast the background drifts and turns.",
        "Follow the cursor (parallax)": "The background and Now Playing artwork shift gently with your pointer.",
        "Dimming": "Darkens the background so text stays easy to read.",
        "Lyrics source": "Where lyrics come from. Word-synced lyrics light up exactly in time with each word.",
        "Highlight": "Letter sweep fills each letter as it's sung; Word fade lights whole words; Whole line just brightens the line.",
        "Alignment": "Position of the lyrics in Now Playing.",
        "Text size": "Size of the lyrics in Now Playing.",
        "Glow on the word being sung": "A soft light that travels with the singing.",
        "Blur lines that aren't playing": "Softens the other lines so the current one stands out.",
        "Sync offset": "Moves lyrics earlier (+) or later (−) if they don't line up with what you hear.",
        "Autoplay similar music when the queue ends": "Keeps the music going with a radio based on what you just played.",
        "Playback speed": "Plays songs and podcasts faster or slower.",
        "Remember queue and position after quitting": "Reopens with the same song, queue and position.",
        "Sleep timer": "Pauses playback after a set time or at the end of the current song.",
        "Show Speed Dial": "A grid of your go-to music at the top of Home.",
        "Add my last 3 played songs to Speed Dial": "Empty spots are filled from what you play most (counted only on this Mac).",
        "Show mood chips (Relax, Energize…)": "Quick mood filters at the top of Home.",
        "Show player in the menu bar": "A small player in the menu bar with controls, progress and volume.",
        "Notify when the song changes (while in background)": "A notification with the song name when the app isn't in front.",
        "Single-key shortcuts (Space, R, S, L)": "Space plays/pauses, R repeats, S shuffles, L likes — when you're not typing.",
        "Signed in as": "The YouTube Music account this app uses.",
    ]
}

struct SettingsNote: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10)
            .orThemed { _ in Text(text).letters(13).opacity(0.8).fixedSize(horizontal: false, vertical: true).padding(.vertical, 10) }
    }
}


/// Hex colour entry with a live swatch; commits on Return.
struct HexField: View {
    @Binding var hex: String
    @State private var text = ""
    var body: some View {
        TextField("#RRGGBB", text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .frame(width: 78)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(Color.primary.opacity(0.09)))
            .overlay(Capsule().strokeBorder(Color(hex: text) == nil && !text.isEmpty ? Color.red.opacity(0.7) : .white.opacity(0.1), lineWidth: 0.8))
            .orThemed { _ in
                TextField("#RRGGBB", text: $text).modifier(ThemedField(width: 108))
                    .overlay(Capsule().strokeBorder(Color(hex: text) == nil && !text.isEmpty ? Color.red.opacity(0.7) : .clear, lineWidth: 1.5))
            }
            .onAppear { text = hex }
            .onChange(of: hex) { text = hex }
            .onSubmit { hex = text }
    }
}


/// Buttons laid out in a row with consistent spacing (never stacked tight).
struct ButtonRow<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.look) private var look
    var body: some View {
        HStack(spacing: look.isClassic ? 12 : 8) { content() }
            .buttonStyle(CapsuleButtonStyle(prominent: false))
            .controlSize(look.isClassic ? .large : .regular)
            .padding(.vertical, 14)
    }
}

/// Consistent, bold reset action.
struct ResetButton: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        Button(action: action) { Label(title, systemImage: "arrow.counterclockwise").font(.system(size: 12.5, weight: .bold)) }
            .buttonStyle(CapsuleButtonStyle(prominent: false))
            .controlSize(.large)
    }
}
