// Static app icon (Finder / first launch): the ticket in pink and black. The Dock icon then
// follows the user's choice and macOS's appearance at runtime (App/AppIcon.swift).
// build.sh compiles this together with Sources/Encore/App/IconArt.swift.
import AppKit
// A look can be named after the output file: `make_icon out.png dark`.
let look = CommandLine.arguments.count > 2 ? IconLook(rawValue: CommandLine.arguments[2])! : .pink
let cg = IconArt.cgImage(symbol: .ticket, look: look, size: 1024)!
try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
