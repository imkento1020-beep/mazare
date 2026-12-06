import Foundation
import Supabase

@MainActor
final class ProfileRepository {
    static let shared = ProfileRepository()
    private let client = SupabaseService.shared.client

    func ensureGuestProfile(userId: String) async {
        struct Row: Encodable { let id: String; let user_type: String }
        _ = try? await client
            .from("profiles")
            .upsert(Row(id: userId, user_type: "guest"), onConflict: "id", ignoreDuplicates: true)
            .execute()
    }

    enum DrinkProfileError: LocalizedError {
        case migrationRequired
        case saveFailed(String)

        var migrationRequired: Bool {
            if case .migrationRequired = self { return true }
            return false
        }

        var errorDescription: String? {
            switch self {
            case .migrationRequired:
                return "いまは保存できない。あとでもう一度試してね"
            case .saveFailed(_):
                return "保存できなかった。もう一度試してね"
            }
        }
    }

    struct DrinkProfileFetch {
        let profile: GuestDrinkProfileFields
        let migrationRequired: Bool
    }

    struct GuestDrinkProfileFields {
        var favoriteDrink: String?
        var drinkingStrength: Int?
        var favoriteDrinkAreas: String?

        var drinkingStrengthLevel: DrinkingStrength? {
            DrinkProfileLogic.normalizeStrength(drinkingStrength)
        }
    }

    func fetchProfile(userId: String) async throws -> MazareProfile {
        await ensureGuestProfile(userId: userId)

        let selects = [
            "id, user_type, profile_image, display_name, bio, favorite_drink, drinking_strength, favorite_drink_areas",
            "id, user_type, profile_image, display_name, bio",
            "id, user_type, profile_image, display_name",
            "id, user_type, display_name",
        ]

        for select in selects {
            do {
                if let row: MazareProfile = try await client
                    .from("profiles")
                    .select(select)
                    .eq("id", value: userId)
                    .maybeSingle()
                    .execute()
                    .value {
                    return row
                }
            } catch {
                continue
            }
        }

        return MazareProfile(
            id: userId,
            displayName: nil,
            bio: nil,
            profileImage: nil,
            userType: "guest",
            favoriteDrink: nil,
            drinkingStrength: nil,
            favoriteDrinkAreas: nil
        )
    }

    func fetchDrinkProfile(userId: String) async throws -> DrinkProfileFetch {
        struct Row: Decodable {
            let favoriteDrink: String?
            let drinkingStrength: Int?
            let favoriteDrinkAreas: String?

            enum CodingKeys: String, CodingKey {
                case favoriteDrink = "favorite_drink"
                case drinkingStrength = "drinking_strength"
                case favoriteDrinkAreas = "favorite_drink_areas"
            }
        }

        do {
            let row: Row? = try await client
                .from("profiles")
                .select("favorite_drink, drinking_strength, favorite_drink_areas")
                .eq("id", value: userId)
                .maybeSingle()
                .execute()
                .value

            let drink = row?.favoriteDrink?.trimmingCharacters(in: .whitespacesAndNewlines)
            let areas = row?.favoriteDrinkAreas?.trimmingCharacters(in: .whitespacesAndNewlines)
            return DrinkProfileFetch(
                profile: GuestDrinkProfileFields(
                    favoriteDrink: drink?.isEmpty == false ? drink : nil,
                    drinkingStrength: row?.drinkingStrength,
                    favoriteDrinkAreas: areas?.isEmpty == false ? areas : nil
                ),
                migrationRequired: false
            )
        } catch {
            let message = error.localizedDescription
            if message.contains("favorite_drink") {
                print("[ProfileRepository] Drink profile columns missing; run supabase/profile-drink-prefs.sql")
                return DrinkProfileFetch(
                    profile: GuestDrinkProfileFields(),
                    migrationRequired: true
                )
            }
            throw error
        }
    }

    func updateDrinkProfile(
        userId: String,
        favoriteDrink: String,
        strength: DrinkingStrength?,
        favoriteAreas: String
    ) async throws {
        struct Payload: Encodable {
            let favorite_drink: String?
            let drinking_strength: Int?
            let favorite_drink_areas: String?
        }

        let payload = Payload(
            favorite_drink: DrinkProfileLogic.favoriteDrink(favoriteDrink),
            drinking_strength: strength?.rawValue,
            favorite_drink_areas: DrinkProfileLogic.favoriteAreas(favoriteAreas)
        )

        do {
            try await client
                .from("profiles")
                .update(payload)
                .eq("id", value: userId)
                .execute()
        } catch {
            let message = error.localizedDescription
            if message.contains("favorite_drink") {
                print("[ProfileRepository] Drink profile columns missing; run supabase/profile-drink-prefs.sql")
                throw DrinkProfileError.migrationRequired
            }
            print("[ProfileRepository] updateDrinkProfile failed: \(message)")
            throw DrinkProfileError.saveFailed(message)
        }
    }

    func updateDisplayName(userId: String, displayName: String) async throws {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        struct Row: Encodable { let id: String; let user_type: String; let display_name: String }
        try await client
            .from("profiles")
            .upsert(Row(id: userId, user_type: "guest", display_name: trimmed), onConflict: "id")
            .execute()
    }

    func updateBio(userId: String, bio: String) async throws {
        let trimmed = String(bio.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
        struct Payload: Encodable { let bio: String }
        try await client
            .from("profiles")
            .update(Payload(bio: trimmed))
            .eq("id", value: userId)
            .execute()
    }

    func fetchUserGuestPosts(userId: String, limit: Int = 120) async throws -> [VibePost] {
        let select = """
        id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id,
        stop_number, party_size, drink_name, drink_cups, audience,
        shops ( id, name, address, genre, open_hours, latitude, longitude, nearest_station )
        """
        return try await client
            .from("vibe_posts")
            .select(select)
            .eq("author_id", value: userId)
            .order("posted_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func fetchTonightInterests(userId: String) async -> [UserInterestRow] {
        let window = MazareDates.tonightInterestWindow()
        let formatter = ISO8601DateFormatter()
        struct NestedShop: Decodable { let name: String? }
        struct NestedPost: Decodable {
            let comment: String?
            let shops: NestedShop?
        }
        struct Row: Decodable {
            let id: String
            let shopId: String
            let vibePostId: String
            let createdAt: String?
            let note: String?
            let vibePosts: NestedPost?

            enum CodingKeys: String, CodingKey {
                case id, note
                case shopId = "shop_id"
                case vibePostId = "vibe_post_id"
                case createdAt = "created_at"
                case vibePosts = "vibe_posts"
            }
        }

        do {
            let rows: [Row] = try await client
                .from("interests")
                .select("id, shop_id, vibe_post_id, created_at, note, vibe_posts(comment, shops(name))")
                .eq("user_id", value: userId)
                .gte("created_at", value: formatter.string(from: window.start))
                .lt("created_at", value: formatter.string(from: window.end))
                .order("created_at", ascending: false)
                .execute()
                .value

            return rows.map {
                UserInterestRow(
                    id: $0.id,
                    shopId: $0.shopId,
                    vibePostId: $0.vibePostId,
                    createdAt: $0.createdAt,
                    note: $0.note,
                    shopName: $0.vibePosts?.shops?.name,
                    postComment: $0.vibePosts?.comment
                )
            }
        } catch {
            return []
        }
    }

    func fetchInterestStats(userId: String) async -> (total: Int, visitedShops: Int) {
        async let interestCount = fetchInterestCount(userId: userId)
        async let visited = countVisitedShops(userId: userId)
        return (await interestCount, await visited)
    }

    func countVisitedShops(userId: String) async -> Int {
        struct Row: Decodable { let shopId: String; enum CodingKeys: String, CodingKey { case shopId = "shop_id" } }
        do {
            let rows: [Row] = try await client
                .from("checkins")
                .select("shop_id")
                .eq("user_id", value: userId)
                .execute()
                .value
            return Set(rows.map(\.shopId)).count
        } catch {
            return 0
        }
    }

    func fetchInterestCount(userId: String) async -> Int {
        do {
            let rows: [TonightInterest] = try await client
                .from("interests")
                .select("id, shop_id, vibe_post_id, created_at")
                .eq("user_id", value: userId)
                .execute()
                .value
            return rows.count
        } catch {
            return 0
        }
    }

    func hasAccountCompliance(userId: String) async -> Bool {
        struct Row: Decodable {
            let ageConfirmedAt: String?
            let termsAcceptedAt: String?

            enum CodingKeys: String, CodingKey {
                case ageConfirmedAt = "age_confirmed_at"
                case termsAcceptedAt = "terms_accepted_at"
            }
        }

        do {
            let row: Row = try await client
                .from("profiles")
                .select("age_confirmed_at, terms_accepted_at")
                .eq("id", value: userId)
                .single()
                .execute()
                .value
            return row.ageConfirmedAt != nil && row.termsAcceptedAt != nil
        } catch {
            return false
        }
    }

    func recordAccountCompliance(userId: String) async throws {
        struct Row: Encodable {
            let id: String
            let age_confirmed_at: String
            let terms_accepted_at: String
        }
        let now = ISO8601DateFormatter().string(from: Date())
        try await client
            .from("profiles")
            .upsert(Row(id: userId, age_confirmed_at: now, terms_accepted_at: now))
            .execute()
    }
}