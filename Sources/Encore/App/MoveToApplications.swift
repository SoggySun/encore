import AppKit

/// When you open Encore straight from the disk image, it offers to move itself to
/// Applications. The app is sandboxed and can't write there, so the update helper
/// (Sources/EncoreUpdater/Install.swift) does the work after Encore quits.
@MainActor
enum MoveToApplications {
    /// macOS runs a freshly downloaded app from a hidden "AppTranslocation" copy.
    private static var isInstalled: Bool {
        let path = Bundle.main.bundlePath
        return !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/")
    }

    static func offerIfNeeded() {
        // The helper only knows the standard bundle ID, like for updates.
        guard !isInstalled, Bundle.main.bundleIdentifier == "local.ytmusicmac" else { return }
        let alreadyThere = FileManager.default.fileExists(atPath: "/Applications/" + Bundle.main.bundleURL.lastPathComponent)
        let alert = NSAlert()
        alert.messageText = "Move \(AppInfo.name) to your Applications folder?"
        alert.informativeText = "\(AppInfo.name) will reopen from there, and the disk image goes to the Trash."
            + (alreadyThere ? " The copy that's there now goes to the Trash too." : "")
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try startHelper()
        } catch {
            let problem = NSAlert()
            problem.messageText = "\(AppInfo.name) couldn't move itself"
            problem.informativeText = "Drag it into your Applications folder instead."
            problem.runModal()
        }
    }

    private static func startHelper() throws {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
        let request: [String: Any] = ["install": Bundle.main.bundlePath, "pid": Int(ProcessInfo.processInfo.processIdentifier)]
        try JSONSerialization.data(withJSONObject: request).write(to: caches.appendingPathComponent("EncoreUpdate.json"), options: .atomic)
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        options.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Updater.shared.helperURL, configuration: options)
        // The helper waits for this app to quit. A moment's pause lets it start first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { NSApp.terminate(nil) }
    }
}
