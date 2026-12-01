import SwiftUI

struct NotificationInboxToolbarButton: View {
    @EnvironmentObject private var notificationUnread: NotificationUnreadStore
    @State private var showInbox = false

    var body: some View {
        Button {
            showInbox = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "bell.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(MazareTheme.foreground)
                if notificationUnread.unreadCount > 0 {
                    Text(notificationUnread.unreadCount > 9 ? "9+" : "\(notificationUnread.unreadCount)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(MazareTheme.accent))
                        .offset(x: 8, y: -6)
                }
            }
            .frame(width: 32, height: 32)
        }
        .accessibilityLabel(
            notificationUnread.unreadCount > 0
                ? "通知（未読\(notificationUnread.unreadCount)件）"
                : "通知"
        )
        .sheet(isPresented: $showInbox, onDismiss: {
            Task { await notificationUnread.refresh() }
        }) {
            NavigationStack {
                NotificationsInboxView()
            }
        }
    }
}