import SwiftUI

@MainActor
final class NotificationsInboxViewModel: ObservableObject {
    @Published var items: [AppNotification] = []
    @Published var loading = false
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            items = try await NotificationRepository.shared.fetch()
            await NotificationRepository.shared.markAllRead()
        } catch {
            self.error = UserFacingError.message(for: error, context: .load)
        }
    }
}

struct NotificationsInboxView: View {
    @StateObject private var model = NotificationsInboxViewModel()
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var notificationUnread: NotificationUnreadStore

    var body: some View {
        Group {
            if !appState.isRegisteredUser {
                Text("通知を見るにはログインが必要です")
                    .foregroundStyle(MazareTheme.muted)
            } else if model.loading && model.items.isEmpty {
                ProgressView().tint(MazareTheme.accent)
            } else if model.items.isEmpty {
                Text("通知はまだありません")
                    .foregroundStyle(MazareTheme.muted)
            } else {
                List(model.items) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.subheadline.weight(.bold))
                        Text(item.body)
                            .font(.caption)
                            .foregroundStyle(MazareTheme.muted)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("通知")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.load()
            await notificationUnread.refresh()
        }
        .refreshable {
            await model.load()
            await notificationUnread.refresh()
        }
    }
}