import Foundation
import Combine
import Supabase

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var session: Session?
    @Published private(set) var isReady = false
    @Published var authError: String?

    var isSignedIn: Bool {
        guard let session else { return false }
        return !session.isExpired
    }

    var userId: String? {
        session?.user.id.uuidString
    }

    /// Web `isRegisteredUser`（匿名セッションは連絡不可）
    var isRegisteredUser: Bool {
        guard let session, !session.isExpired else { return false }
        return !session.user.isAnonymous
    }

    private var authTask: Task<Void, Never>?

  init() {
        authTask = Task { await bootstrapAuth() }
    }

    deinit {
        authTask?.cancel()
    }

    func bootstrapAuth() async {
        do {
            session = try await SupabaseService.shared.client.auth.session
        } catch {
            session = nil
        }
        isReady = true

        Task {
            for await (_, session) in SupabaseService.shared.client.auth.authStateChanges {
                await MainActor.run {
                    if let session, session.isExpired {
                        self.session = nil
                    } else {
                        self.session = session
                    }
                }
            }
        }
    }

    func signOut() async {
        authError = nil
        do {
            try await SupabaseService.shared.client.auth.signOut()
        } catch {
            authError = UserFacingError.message(for: error, context: .auth)
        }
    }
}