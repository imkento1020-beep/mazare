import SwiftUI

@main
struct MazareApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var appNavigation = AppNavigation()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(appNavigation)
                .preferredColorScheme(.dark)
        }
    }
}