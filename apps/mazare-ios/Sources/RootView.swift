import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    private var snapshotGuestPost: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-GuestPostSnapshot")
        #else
        false
        #endif
    }

    private var snapshotGuestPostLegacy: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-GuestPostSnapshotLegacy")
        #else
        false
        #endif
    }

    private var snapshotGuestPostDemo: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-GuestPostSnapshotMedia") || args.contains("-GuestPostSnapshotPreview")
        #else
        false
        #endif
    }

    var body: some View {
        #if DEBUG
        if snapshotGuestPostLegacy {
            GuestPostLegacySnapshotHost()
                .environmentObject(appState)
        } else if snapshotGuestPost || snapshotGuestPostDemo {
            GuestPostView()
                .environmentObject(appState)
                .onAppear { MazareTheme.palette = .refreshed }
        } else {
            signedInContent
        }
        #else
        signedInContent
        #endif
    }

    @ViewBuilder
    private var signedInContent: some View {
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

#if DEBUG
struct GuestPostLegacySnapshotHost: View {
    var body: some View {
        NavigationStack {
            GuestPostLegacyShopReferenceView()
                .navigationTitle("投稿")
                .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { MazareTheme.palette = .legacy }
    }
}
#endif