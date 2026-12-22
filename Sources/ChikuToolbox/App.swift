import SwiftUI
import AppKit

@main
struct ChikuToolboxApp: App {
    init() { NSApplication.shared.setActivationPolicy(.regular) }
    var body: some Scene {
        WindowGroup("Chiku Toolbox") { ContentView() }
            .windowResizability(.contentMinSize)
    }
}
