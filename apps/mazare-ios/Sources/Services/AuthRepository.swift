import Foundation
import Supabase

enum UserRole: String, CaseIterable, Identifiable {
    case guest = "guest"
    case owner = "owner"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .guest: return "飲みに行く人"
        case .owner: return "お店を運営している"
        }
    }

    var subtitle: String {
        switch self {
        case .guest: return "今夜、最高に盛り上がれる場所を探す"
        case .owner: return "お店の盛り上がりを発信する"
        }
    }
}

struct SignUpForm {
    var username: String = ""
    var email: String = ""
    var password: String = ""
    var role: UserRole = .guest
}

@MainActor
final class AuthRepository {
    static let shared = AuthRepository()

    private let client = SupabaseService.shared.client

    func signIn(email: String, password: String) async throws {
        try await client.auth.signIn(email: email, password: password)
    }

    func signUp(form: SignUpForm) async throws {
        _ = try await client.auth.signUp(
            email: form.email,
            password: form.password,
            data: [
                "username": .string(form.username),
                "role": .string(form.role.rawValue),
            ]
        )
    }

    func continueAsGuest() async throws {
        _ = try await client.auth.signInAnonymously()
    }
}