import Foundation
import Supabase

enum SupabaseConfig {
    private static let secrets: [String: String] = {
        if let url = Bundle.main.url(forResource: "MazareSecrets", withExtension: "plist"),
           let data = try? Data(contentsOf: url),
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let dict = plist as? [String: String] {
            return dict
        }
        return [:]
    }()

    static var url: URL {
        let raw =
            secrets["SUPABASE_URL"]
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String)
        guard let raw, !raw.isEmpty, let url = URL(string: raw) else {
            fatalError("SUPABASE_URL missing。ターミナルで npm run ios:prepare のあと Xcode で再ビルド")
        }
        return url
    }

    static var anonKey: String {
        let key =
            secrets["SUPABASE_ANON_KEY"]
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String)
        guard let key, !key.isEmpty else {
            fatalError(
                "SUPABASE_ANON_KEY missing。ターミナルで: npm run ios:prepare のあと再ビルド"
            )
        }
        return key
    }
}

final class SupabaseService {
    static let shared = SupabaseService()

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey,
            options: SupabaseClientOptions(
                auth: .init(
                    flowType: .pkce,
                    autoRefreshToken: true,
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }
}