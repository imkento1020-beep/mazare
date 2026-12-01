import SwiftUI

@main
struct MazareApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var appNavigation = AppNavigation()
    @StateObject private var notificationUnread = NotificationUnreadStore()

    init() {
        URLCache.shared = URLCache(
            memoryCapacity: 48 * 1024 * 1024,
            diskCapacity: 256 * 1024 * 1024
        )
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(appNavigation)
                .environmentObject(notificationUnread)
                .preferredColorScheme(.dark)
        }
    }
}