import { supabase } from "@/lib/supabase";
import { parseNightOutFromRow } from "@/lib/guest-post/nightOut";
import type { Shop, VibePost } from "@/lib/home/types";
import { fetchAcceptedBuddyIds } from "@/lib/drinkBuddies/api";
import { filterPostsByAudience } from "@/lib/drinkBuddies/visibility";

import {
  parseTonightSocialContextFromProfile,
  type MergeAttitude,
  type VibeScale,
} from "@/lib/profile/tonightSocialContext";
import { userFacingMessage } from "@/lib/errors/userFacing";
import {
  labelForDrinkingStrength,
  normalizeDrinkingStrength,
  normalizeFavoriteDrink,
  normalizeFavoriteDrinkAreas,
  type DrinkingStrength,
} from "@/lib/profile/drinkProfile";

export type PublicGuestProfile = {
  id: string;
  display_name: string;
  profile_image: string | null;
  user_type: string;
  created_at: string | null;
  bio: string | null;
  mergeAttitude: MergeAttitude | null;
  vibeScale: VibeScale | null;
  favoriteDrink: string | null;
  drinkingStrength: DrinkingStrength | null;
  drinkingStrengthLabel: string | null;
  favoriteDrinkAreas: string | null;
};

const GUEST_POST_SELECT = `
  id,
  shop_id,
  comment,
  moods,
  images,
  video_url,
  posted_at,
  hashtags,
  media_type,
  is_guest_post,
  author_id,
  stop_number,
  visit_order,
  drink_name,
  drink_cups,
  drink_count,
  party_size,
  audience,
  shops ( id, name, address, genre, open_hours, latitude, longitude, nearest_station )
`;

const GUEST_POST_SELECT_LEGACY = `
  id,
  shop_id,
  comment,
  moods,
  images,
  video_url,
  posted_at,
  hashtags,
  media_type,
  is_guest_post,
  author_id,
  stop_number,
  visit_order,
  drink_name,
  drink_cups,
  drink_count,
  party_size,
  shops ( id, name, address, genre, open_hours, latitude, longitude, nearest_station )
`;

export async function fetchPublicGuestProfile(userId: string): Promise<{
  data: PublicGuestProfile | null;
  error: string | null;
}> {
  let { data, error } = await supabase
    .from("profiles")
    .select(
      "id, display_name, profile_image, user_type, created_at, bio, merge_attitude, vibe_scale, tonight_social_mood, favorite_drink, drinking_strength, favorite_drink_areas",
    )
    .eq("id", userId)
    .maybeSingle();

  if (error?.message.includes("merge_attitude")) {
    const legacy = await supabase
      .from("profiles")
      .select(
        "id, display_name, profile_image, user_type, created_at, tonight_social_mood",
      )
      .eq("id", userId)
      .maybeSingle();
    data = legacy.data as typeof data;
    error = legacy.error;
  }

  if (error?.message.includes("favorite_drink")) {
    const legacy = await supabase
      .from("profiles")
      .select(
        "id, display_name, profile_image, user_type, created_at, bio, merge_attitude, vibe_scale, tonight_social_mood",
      )
      .eq("id", userId)
      .maybeSingle();
    data = legacy.data as typeof data;
    error = legacy.error;
  }

  if (error) return { data: null, error: userFacingMessage(error, "load") };
  if (!data) return { data: null, error: null };

  const displayName =
    typeof data.display_name === "string" && data.display_name.trim()
      ? data.display_name.trim()
      : "ゲスト";

  const social = parseTonightSocialContextFromProfile(data);

  return {
    data: {
      id: data.id,
      display_name: displayName,
      profile_image: data.profile_image ?? null,
      user_type: data.user_type ?? "guest",
      created_at: data.created_at ?? null,
      bio:
        typeof data.bio === "string" && data.bio.trim()
          ? data.bio.trim()
          : null,
      mergeAttitude: social.mergeAttitude,
      vibeScale: social.vibeScale,
      favoriteDrink: normalizeFavoriteDrink(
        (data as { favorite_drink?: unknown }).favorite_drink,
      ),
      drinkingStrength: normalizeDrinkingStrength(
        (data as { drinking_strength?: unknown }).drinking_strength,
      ),
      drinkingStrengthLabel: labelForDrinkingStrength(
        normalizeDrinkingStrength(
          (data as { drinking_strength?: unknown }).drinking_strength,
        ),
      ),
      favoriteDrinkAreas: normalizeFavoriteDrinkAreas(
        (data as { favorite_drink_areas?: unknown }).favorite_drink_areas,
      ),
    },
    error: null,
  };
}

function mapPublicPostRow(row: Record<string, unknown>): VibePost {
  const shopRaw = row.shops;
  const shopEntry = Array.isArray(shopRaw) ? shopRaw[0] : shopRaw;
  const shop =
    shopEntry && typeof shopEntry === "object" ? (shopEntry as Shop) : null;

  return {
    id: String(row.id),
    shop_id: String(row.shop_id),
    comment: String(row.comment ?? ""),
    moods: Array.isArray(row.moods) ? row.moods.map(String) : [],
    images: Array.isArray(row.images) ? row.images.map(String) : [],
    video_url: typeof row.video_url === "string" ? row.video_url : null,
    posted_at: typeof row.posted_at === "string" ? row.posted_at : null,
    hashtags: Array.isArray(row.hashtags) ? row.hashtags.map(String) : [],
    media_type:
      row.media_type === "image" || row.media_type === "video"
        ? row.media_type
        : null,
    is_guest_post: Boolean(row.is_guest_post),
    author_id: typeof row.author_id === "string" ? row.author_id : null,
    shops: shop,
    audience:
      row.audience === "buddies" || row.audience === "network"
        ? row.audience
        : "network",
    ...parseNightOutFromRow(row),
  };
}

export async function fetchPublicGuestPosts(
  userId: string,
  options?: { viewerId?: string | null; limit?: number },
): Promise<{
  data: VibePost[];
  error: string | null;
}> {
  const limit = options?.limit ?? 60;
  const viewerId = options?.viewerId ?? null;

  let { data, error } = await supabase
    .from("vibe_posts")
    .select(GUEST_POST_SELECT)
    .eq("author_id", userId)
    .eq("is_guest_post", true)
    .order("posted_at", { ascending: false })
    .limit(limit);

  if (error?.message.includes("audience")) {
    const legacy = await supabase
      .from("vibe_posts")
      .select(GUEST_POST_SELECT_LEGACY)
      .eq("author_id", userId)
      .eq("is_guest_post", true)
      .order("posted_at", { ascending: false })
      .limit(limit);
    data = legacy.data as typeof data;
    error = legacy.error;
  }

  if (error) return { data: [], error: userFacingMessage(error, "load") };

  let posts = (data ?? []).map((row) =>
    mapPublicPostRow(row as Record<string, unknown>),
  );

  if (viewerId !== userId) {
    let buddyIds = new Set<string>();
    if (viewerId) {
      const buddies = await fetchAcceptedBuddyIds(viewerId);
      buddyIds = new Set(buddies.ids);
    }
    posts = filterPostsByAudience(posts, viewerId, buddyIds);
  }

  return { data: posts, error: null };
}

export async function fetchAuthorDisplayNames(
  userIds: string[],
): Promise<Map<string, string>> {
  const ids = [...new Set(userIds.filter(Boolean))];
  const map = new Map<string, string>();
  if (ids.length === 0) return map;

  const { data, error } = await supabase
    .from("profiles")
    .select("id, display_name")
    .in("id", ids);

  if (error) return map;

  for (const row of data ?? []) {
    const name =
      typeof row.display_name === "string" && row.display_name.trim()
        ? row.display_name.trim()
        : "ゲスト";
    map.set(row.id, name);
  }

  return map;
}

export async function attachAuthorDisplayNames<T extends VibePost>(
  posts: T[],
): Promise<T[]> {
  const ids = posts
    .map((post) => post.author_id)
    .filter((id): id is string => Boolean(id));
  const names = await fetchAuthorDisplayNames(ids);

  return posts.map((post) => ({
    ...post,
    author_display_name: post.author_id
      ? (names.get(post.author_id) ?? "ゲスト")
      : null,
  }));
}
