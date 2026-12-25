// Where Encore starts.

import SwiftUI

@main
enum Start {
    static func main() {
        #if DEBUG
        // `Encore -snapshot <folder> …` draws pages to pictures instead of opening the app (see Snapshot.swift).
        if CommandLine.arguments.contains("-snapshot") { MainActor.assumeIsolated { Snapshot.run() } }
        #endif
        EncoreApp.main()
    }
}
