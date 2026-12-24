import AppKit

// Moves Encore from its disk image to Applications, when you say yes to the app's
// question (Sources/Encore/App/MoveToApplications.swift). It takes two steps, because
// a disk image can't be ejected while a program inside it is running:
//   1. this helper, still on the disk image, copies the app and starts the copy's helper;
//   2. that second helper opens Encore, ejects the disk image and moves it to the Trash.

let applications = URL(fileURLWithPath: "/Applications")

func giveUpInstalling(_ why: String) -> Never {
    log("install failed: \(why)")
    let alert = NSAlert()
    alert.messageText = "Encore couldn't move itself"
    alert.informativeText = "Drag it into your Applications folder instead."
    NSApplication.shared.activate(ignoringOtherApps: true)
    alert.runModal()
    exit(1)
}

/// Step 1.
func install(_ source: URL, afterQuitOf pid: Int32) -> Never {
    let files = FileManager.default
    let target = applications.appendingPathComponent(source.lastPathComponent)
    guard bundleID(of: source) == appBundleID else { giveUpInstalling("\(source.path) isn't Encore") }
    if files.fileExists(atPath: target.path), bundleID(of: target) != appBundleID {
        giveUpInstalling("a different app is at \(target.path)")
    }

    // Copy under another name first, so a failed copy never costs you the old version.
    let copy = applications.appendingPathComponent(".Encore-\(UUID().uuidString).app")
    guard run("/usr/bin/ditto", [source.path, copy.path]).0 == 0,
          run("/usr/bin/codesign", ["--verify", "--deep", "--strict", copy.path]).0 == 0 else {
        try? files.removeItem(at: copy)
        giveUpInstalling("the copy didn't work")
    }
    // macOS already asked you about this app when you opened it from the disk image.
    run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", copy.path])

    for _ in 0..<480 where kill(pid, 0) == 0 { Thread.sleep(forTimeInterval: 0.25) }
    do {
        if files.fileExists(atPath: target.path) { try files.trashItem(at: target, resultingItemURL: nil) }
        try files.moveItem(at: copy, to: target)
    } catch {
        try? files.removeItem(at: copy)
        giveUpInstalling("\(error)")
    }
    log("installed \(target.path)")

    let helper = target.appendingPathComponent("Contents/Helpers/Encore Updater.app")
    run("/usr/bin/open", ["-n", helper.path, "--args", "--finish-install", target.path] + (diskImage(with: source.lastPathComponent) ?? []))
    exit(0)
}

/// The disk image that holds Encore: where it is mounted, and its file.
func diskImage(with appName: String) -> [String]? {
    let list = Data(run("/usr/bin/hdiutil", ["info", "-plist"]).1.utf8)
    let info = (try? PropertyListSerialization.propertyList(from: list, format: nil)) as? [String: Any]
    for image in info?["images"] as? [[String: Any]] ?? [] {
        guard let file = image["image-path"] as? String, file.hasSuffix(".dmg") else { continue }
        for part in image["system-entities"] as? [[String: Any]] ?? [] {
            if let mount = part["mount-point"] as? String,
               bundleID(of: URL(fileURLWithPath: mount).appendingPathComponent(appName)) == appBundleID { return [mount, file] }
        }
    }
    return nil
}

/// Step 2. `arguments`: the installed app, then the disk image's folder and file (if there is one).
func finishInstall(_ arguments: [String]) -> Never {
    reopen(URL(fileURLWithPath: arguments[0]))
    guard arguments.count == 3 else { exit(0) }
    // The first helper may need a moment to quit.
    for _ in 0..<20 {
        if run("/usr/bin/hdiutil", ["detach", arguments[1]]).0 == 0 {
            do { try FileManager.default.trashItem(at: URL(fileURLWithPath: arguments[2]), resultingItemURL: nil) }
            catch { log("couldn't move the disk image to the Trash: \(error)") }
            exit(0)
        }
        Thread.sleep(forTimeInterval: 0.5)
    }
    log("couldn't eject \(arguments[1])")
    exit(1)
}
