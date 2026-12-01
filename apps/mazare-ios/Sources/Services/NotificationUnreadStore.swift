import Foundation

@MainActor
final class NotificationUnreadStore: ObservableObject {
    @Published private(set) var unreadCount = 0

    private var pollTask: Task<Void, Never>?

    func setActive(userId: String?) {
        pollTask?.cancel()
        pollTask = nil
        guard let userId else {
            unreadCount = 0
            return
        }

        pollTask = Task { [weak self] in
            guard let self else { return }
            await refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                if Task.isCancelled { break }
                await refresh()
            }
        }
    }

    func refresh() async {
        unreadCount = await NotificationRepository.shared.unreadCount()
    }
}