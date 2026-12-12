import SwiftUI

/// ⌘K: type a few letters of any page or action, press Return to run it.
struct CommandPalette: View {
    @ObservedObject private var model = AppModel.shared
    @State private var query = ""
    @State private var selected = 0
    @FocusState private var focused: Bool

    private struct Command: Identifiable {
        let id: String
        let title: String
        let symbol: String
        var keys: String? = nil
        let run: @MainActor () -> Void
    }

    private var commands: [Command] {
        let model = model
        var out = BuiltinDestination.all.map { d in
            Command(id: "go." + d.key, title: d.title, symbol: d.symbol) {
                model.showNowPlaying = false; model.selection = d.item
            }
        }
        for a in ShortcutAction.allCases where a != .commandMenu {
            out.append(Command(id: a.rawValue, title: a.title, symbol: "command", keys: ShortcutStore.shared.combo(a)?.display) {
                ShortcutStore.shared.perform(a)
            })
        }
        return out
    }

    private var matches: [Command] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return commands }
        // Words in any order: "vol up" finds "Volume up".
        let words = q.split(separator: " ")
        return commands.filter { c in words.allSatisfy { c.title.lowercased().contains($0) } }
    }

    var body: some View {
        let list = matches
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "command").foregroundStyle(.secondary)
                TextField("Go to a page or run an action", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($focused)
                    .onSubmit { run(list) }
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            Divider().opacity(0.5)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, c in
                            row(c, on: i == selected)
                                .onTapGesture { selected = i; run(list) }
                        }
                        if list.isEmpty {
                            Text("No matches").foregroundStyle(.secondary).padding(.vertical, 18)
                        }
                    }
                    .padding(6)
                }
                .frame(height: min(CGFloat(max(list.count, 1)) * 32 + 12, 320))
                .onChange(of: selected) { if list.indices.contains(selected) { proxy.scrollTo(list[selected].id) } }
            }
        }
        .frame(width: 460)
        .readablePanel(16)
        // Take the cursor from the search field (macOS keeps it there otherwise).
        .task {
            NSApp.keyWindow?.makeFirstResponder(nil)
            try? await Task.sleep(nanoseconds: 50_000_000)
            focused = true
        }
        .onChange(of: query) { selected = 0 }
        .onKeyPress(.downArrow) { selected = min(selected + 1, max(list.count - 1, 0)); return .handled }
        .onKeyPress(.upArrow) { selected = max(selected - 1, 0); return .handled }
        .onExitCommand { close() }
    }

    private func row(_ c: Command, on: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: c.symbol).frame(width: 18).foregroundStyle(.secondary)
            Text(c.title)
            Spacer()
            if let k = c.keys { Text(k).foregroundStyle(.secondary).monospacedDigit() }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Color.primary.opacity(0.1) : .clear))
        .contentShape(Rectangle())
    }

    private func run(_ list: [Command]) {
        guard list.indices.contains(selected) else { return }
        let c = list[selected]
        close()
        c.run()
    }

    private func close() { model.showCommandMenu = false }
}
