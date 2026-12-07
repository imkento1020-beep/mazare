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

enum AuthErrorContext {
    case login
    case signup
    case resend
    case reset
}

enum AuthErrorMessages {
    /// Web `lib/auth/errors.ts` の `getAuthErrorMessage` と同等の文言。
    static func message(for error: Error, context: AuthErrorContext = .login) -> String {
        let lower = error.localizedDescription.lowercased()
        let code = (error as NSError).userInfo["code"].map { "\($0)".lowercased() } ?? ""

        if code == "email_not_confirmed" || lower.contains("email not confirmed") {
            return "メールアドレスが確認されていません。確認メール内のリンクをクリックするか、再送してください。"
        }

        if code == "invalid_credentials"
            || lower.contains("invalid login credentials")
            || lower.contains("invalid email or password")
        {
            return "メールアドレスまたはパスワードが正しくありません。入力内容をご確認ください。"
        }

        if code == "over_email_send_rate_limit"
            || code == "over_request_rate_limit"
            || lower.contains("rate limit")
            || lower.contains("too many requests")
            || lower.contains("email rate limit")
        {
            if context == .resend {
                return "確認メールの送信回数が上限に達しました。しばらく待ってから再度お試しください。"
            }
            return "リクエストが多すぎます。しばらく待ってから再度お試しください。"
        }

        if code == "user_already_exists"
            || lower.contains("user already registered")
            || lower.contains("already been registered")
        {
            return "このメールアドレスは既に登録されています。ログインしてください。"
        }

        if lower.contains("password should be at least") || lower.contains("password is too short") {
            return "パスワードは6文字以上で入力してください。"
        }

        if lower.contains("failed to fetch") || lower.contains("network") || lower.contains("networkerror") {
            return "ネットワークエラーが発生しました。接続を確認して再度お試しください。"
        }

        switch context {
        case .login:
            return "ログインに失敗しました。もう一度お試しください。"
        case .signup:
            return "アカウントの作成に失敗しました。もう一度お試しください。"
        case .reset:
            return "パスワードの再設定に失敗しました。もう一度お試しください。"
        case .resend:
            return "エラーが発生しました。もう一度お試しください。"
        }
    }
}