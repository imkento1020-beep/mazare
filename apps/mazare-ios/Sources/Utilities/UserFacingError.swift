import Foundation

enum UserFacingErrorContext {
    case generic
    case load
    case save
    case send
    case search
    case delete
    case auth
    case signup
}

enum UserFacingError {
    /// アプリ内でユーザーに見せる文言に変換する（生の `localizedDescription` は使わない）。
    static func message(for error: Error, context: UserFacingErrorContext = .generic) -> String {
        if let trusted = trustedLocalizedDescription(for: error) {
            return trusted
        }

        if context == .auth || context == .signup || isAuthRelated(error) {
            let authContext: AuthErrorContext = context == .signup ? .signup : .login
            return AuthErrorMessages.message(for: error, context: authContext)
        }

        if let mapped = mapKnownInfrastructureMessage(error) {
            return mapped
        }

        return fallback(context)
    }

  private static func trustedLocalizedDescription(for error: Error) -> String? {
        guard let localized = error as? LocalizedError,
              let text = localized.errorDescription?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty,
              containsJapanese(text),
              !looksTechnical(text)
        else {
            return nil
        }
        return text
    }

    private static func isAuthRelated(_ error: Error) -> Bool {
        let lower = error.localizedDescription.lowercased()
        let code = (error as NSError).userInfo["code"].map { "\($0)".lowercased() } ?? ""
        if code.contains("auth") || code.contains("jwt") || code.contains("session") { return true }
        return lower.contains("jwt")
            || lower.contains("invalid login")
            || lower.contains("email not confirmed")
            || lower.contains("refresh token")
    }

    private static func mapKnownInfrastructureMessage(_ error: Error) -> String? {
        let lower = error.localizedDescription.lowercased()
        let code = (error as NSError).userInfo["code"].map { "\($0)".lowercased() } ?? ""

        if lower.contains("jwt issued at future") {
            return "認証の時刻がずれています。端末の日時を確認し、一度ログアウトしてから再度お試しください。"
        }
        if lower.contains("jwt expired") || lower.contains("token is expired") || lower.contains("session expired") {
            return "セッションの有効期限が切れました。再度ログインしてください。"
        }
        if lower.contains("invalid jwt") {
            return "ログイン状態を確認できませんでした。再度ログインしてください。"
        }

        if code == "over_request_rate_limit"
            || code == "over_email_send_rate_limit"
            || lower.contains("rate limit")
            || lower.contains("too many requests")
        {
            return "リクエストが多すぎます。しばらく待ってから再度お試しください。"
        }

        if lower.contains("failed to fetch")
            || lower.contains("network")
            || lower.contains("networkconnection lost")
            || lower.contains("timed out")
            || lower.contains("timeout")
            || lower.contains("offline")
            || (error as NSError).domain == NSURLErrorDomain
        {
            return "ネットワークエラーが発生しました。接続を確認して再度お試しください。"
        }

        if lower.contains("schema cache")
            || lower.contains("could not find the table")
            || lower.contains("does not exist")
            || lower.contains("could not find the function")
        {
            return "いまはこの機能を利用できません。しばらくしてからもう一度お試しください。"
        }

        if lower.contains("bucket not found") {
            return "メディアの保存先を準備中です。しばらくしてからもう一度お試しください。"
        }

        if lower.contains("duplicate") || code == "23505" {
            return "すでに処理済みです。"
        }

        if lower.contains("row-level security") || lower.contains("permission denied") || code == "42501" {
            return "操作を行う権限がありません。"
        }

        return nil
    }

    private static func fallback(_ context: UserFacingErrorContext) -> String {
        switch context {
        case .generic:
            return "うまくいきませんでした。もう一度お試しください。"
        case .load:
            return "読み込みに失敗しました。もう一度お試しください。"
        case .save:
            return "保存に失敗しました。もう一度お試しください。"
        case .send:
            return "送信に失敗しました。もう一度お試しください。"
        case .search:
            return "検索に失敗しました。もう一度お試しください。"
        case .delete:
            return "削除に失敗しました。もう一度お試しください。"
        case .auth:
            return "ログインに失敗しました。もう一度お試しください。"
        case .signup:
            return "アカウントの作成に失敗しました。もう一度お試しください。"
        }
    }

    private static func containsJapanese(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3040 ... 0x30FF, 0x3400 ... 0x9FFF, 0xFF66 ... 0xFF9D:
                return true
            default:
                return false
            }
        }
    }

    private static func looksTechnical(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("select ")
            || lower.contains("insert ")
            || lower.contains("relation ")
            || lower.contains("column ")
            || lower.contains("violates")
            || lower.contains("postgres")
            || lower.contains("supabase")
            || lower.contains("http ")
            || lower.contains("error:")
    }
}