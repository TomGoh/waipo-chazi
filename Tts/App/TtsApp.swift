import SwiftUI

@main
struct TtsApp: App {
    @StateObject private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .environmentObject(container)
                .environmentObject(container.tts)
                .tint(Theme.accent)
        }
    }
}
