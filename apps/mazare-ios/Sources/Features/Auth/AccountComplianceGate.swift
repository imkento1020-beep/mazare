import SwiftUI

struct AccountComplianceGate<Content: View>: View {
    @EnvironmentObject private var appState: AppState
  @State private var loading = true
    @State private var needsCompliance = false
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        Group {
            if !appState.isRegisteredUser {
                content
            } else if loading {
                LaunchLoadingView()
            } else if needsCompliance, let userId = appState.userId {
                AccountComplianceView(userId: userId) {
                    needsCompliance = false
                }
            } else {
                content
            }
        }
        .task(id: appState.userId) {
            await refresh()
        }
    }

    private func refresh() async {
        guard appState.isRegisteredUser, let userId = appState.userId else {
            loading = false
            needsCompliance = false
            return
        }
        loading = true
        let compliant = await ProfileRepository.shared.hasAccountCompliance(userId: userId)
        needsCompliance = !compliant
        loading = false
    }
}