import SwiftUI
import AppKit

@main
struct ChikuToolboxApp: App {
    // App-level so recording / keep-awake survive switching tools.
    @StateObject private var recorder = AudioRecorder()
    @StateObject private var keepAwake = KeepAwake()

    init() { NSApplication.shared.setActivationPolicy(.regular) }

    var body: some Scene {
        WindowGroup("Chiku Toolbox") {
            ContentView()
                .environmentObject(recorder)
                .environmentObject(keepAwake)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 980, height: 640)
    }
}
