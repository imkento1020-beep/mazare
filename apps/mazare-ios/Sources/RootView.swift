import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if !appState.isReady {
                LaunchLoadingView()
            } else if appState.isSignedIn {
                AccountComplianceGate {
                    MainTabView()
                }
            } else {
                WelcomeView()
            }
        }
        .background(MazareTheme.background)
    }
}

struct LaunchLoadingView: View {
    var body: some View {
        ZStack {
            MazareTheme.background.ignoresSafeArea()
            ProgressView()
                .tint(MazareTheme.accent)
        }
    }
}