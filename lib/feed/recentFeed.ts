import { supabase } from "@/lib/supabase";
import { fetchShopsFromDb } from "@/lib/home/shops";
import { getRecentPostsWindowStart, isWithinRecentPostsWindow } from "@/lib/home/recentWindow";
import { getTrendingTagWindowJST } from "@/lib/home/recentWindow";
import { parseMediaTypeField } from "@/lib/guest-post/parseMediaTypeField";
import { parseNightOutFromRow } from "@/lib/guest-post/nightOut";
import { vibePostMazaruFieldsFromRow } from "@/lib/guest-post/mazaruSettings";
import type { MergeAttitude, VibeScale } from "@/lib/profile/tonightSocialContext";
import { attachAuthorDisplayNames } from "@/lib/profile/publicProfile";
import type { Shop, VibePost } from "@/lib/home/types";
import { userFacingMessage } from "@/lib/errors/userFacing";

export type RecentShopFeedItem = {
  shop: Shop;
  postCount: number;
  uniquePosterCount: number;
  latestPost: VibePost;
  latestHashtags: string[];
};

export type TrendingTag = {
  tag: string;
  count: number;
};

const POST_SELECT_BASE =
  "id, shop_id, comment, moods, images, video_url, posted_at, hashtags, media_type, is_guest_post, author_id, stop_number, visit_order, drink_name, drink_cups, drink_count, party_size";

const POST_SELECT_VARIANTS = [
  `${POST_SELECT_BASE}, mazaru_mode, mazaru_details, author_merge_attitude, author_vibe_scale`,
  POST_SELECT_BASE,
];

function normalizeHashtags(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  return raw.map(String).filter(Boolean);
}

export async function fetchRecentVibePosts(): Promise<{
  data: VibePost[];
  error: string | null;
}> {
  const since = getRecentPostsWindowStart().toISOString();
  const nowIso = new Date().toISOString();

  let postsResult: { data: unknown[] | null; error: { message: string } | null } = {
    data: null,
    error: null,
  };

  for (const select of POST_SELECT_VARIANTS) {
    postsResult = await supabase
      .from("vibe_posts")
      .select(select)
      .gte("posted_at", since)
      .lte("posted_at", nowIso)
      .eq("is_guest_post", true)
      .order("posted_at", { ascending: false });
    if (!postsResult.error) break;
    if (
      !postsResult.error.message.includes("mazaru_mode") &&
      !postsResult.error.message.includes("author_merge_attitude")
    ) {
      break;
    }
  }

  const [shopsResult] = await Promise.all([fetchShopsFromDb()]);

  if (postsResult.error) {
    return { data: [], error: userFacingMessage(postsResult.error, "load") };
  }
  if (shopsResult.error) {
    return { data: [], error: shopsResult.error };
  }

  const shopsMap = new Map(
    (shopsResult.data ?? []).map((shop) => [shop.id, shop as Shop]),
  );

  const rows = (postsResult.data ?? []).map((raw) => {
    const row = raw as Record<string, unknown>;
    const shopId = typeof row.shop_id === "string" ? row.shop_id : String(row.shop_id ?? "");
    return mapPostRow(row, shopsMap.get(shopId) ?? null);
  });
  const withAuthors = await attachAuthorDisplayNames(rows);
  return { data: withAuthors, error: null };
}

function mapPostRow(row: Record<string, unknown>, shop: Shop | null): VibePost {
  const images = Array.isArray(row.images) ? row.images.map(String) : [];
  const video_url = typeof row.video_url === "string" ? row.video_url : null;
  return {
    id: String(row.id),
    shop_id: String(row.shop_id),
    comment: String(row.comment ?? ""),
    moods: Array.isArray(row.moods) ? row.moods.map(String) : [],
    images,
    video_url,
    posted_at: typeof row.posted_at === "string" ? row.posted_at : null,
    hashtags: normalizeHashtags(row.hashtags),
    media_type: parseMediaTypeField(row.media_type, images, video_url),
    is_guest_post: Boolean(row.is_guest_post),
    author_id: typeof row.author_id === "string" ? row.author_id : null,
    shops: shop,
    ...parseNightOutFromRow(row),
    ...vibePostMazaruFieldsFromRow(row),
    author_merge_attitude:
      row.author_merge_attitude === "open" ||
      row.author_merge_attitude === "closed"
        ? (row.author_merge_attitude as MergeAttitude)
        : null,
    author_vibe_scale:
      row.author_vibe_scale === "solo" ||
      row.author_vibe_scale === "small" ||
      row.author_vibe_scale === "lively"
        ? (row.author_vibe_scale as VibeScale)
        : null,
  };
}

type PostsQueryResult = {
  data: unknown[] | null;
  error: { message: string } | null;
};

async function queryPostsWithSelect(
  build: (select: string) => PromiseLike<PostsQueryResult>,
): Promise<PostsQueryResult> {
  for (const select of POST_SELECT_VARIANTS) {
    const result = await build(select);
    if (!result.error) return result;
    if (
      !result.error.message.includes("mazaru_mode") &&
      !result.error.message.includes("author_merge_attitude")
    ) {
      return result;
    }
  }
  return { data: [], error: { message: "投稿の取得に失敗しました" } };
}

async function fetchPostsInWindow(filters: {
  sinceIso: string;
  beforeIso?: string;
  hashtag?: string;
}): Promise<{ data: VibePost[]; error: string | null }> {
  const postsResult = await queryPostsWithSelect((select) => {
    let query = supabase
      .from("vibe_posts")
      .select(select)
      .gte("posted_at", filters.sinceIso)
      .eq("is_guest_post", true)
      .order("posted_at", { ascending: false });

    if (filters.beforeIso) {
      query = query.lt("posted_at", filters.beforeIso);
    }
    if (filters.hashtag) {
      query = query.contains("hashtags", [filters.hashtag]);
    }
    return query;
  });

  const [shopsResult] = await Promise.all([fetchShopsFromDb()]);

  if (postsResult.error) {
    return { data: [], error: userFacingMessage(postsResult.error, "load") };
  }
  if (shopsResult.error) {
    return { data: [], error: shopsResult.error };
  }

  const shopsMap = new Map(
    (shopsResult.data ?? []).map((shop) => [shop.id, shop as Shop]),
  );

  return {
    data: (postsResult.data ?? []).map((raw) => {
      const row = raw as Record<string, unknown>;
      const shopId =
        typeof row.shop_id === "string" ? row.shop_id : String(row.shop_id ?? "");
      return mapPostRow(row, shopsMap.get(shopId) ?? null);
    }),
    error: null,
  };
}

export function buildRecentShopFeed(posts: VibePost[]): RecentShopFeedItem[] {
  const byShop = new Map<
    string,
    {
      shop: Shop;
      posts: VibePost[];
      authors: Set<string>;
    }
  >();

  for (const post of posts) {
    if (!isWithinRecentPostsWindow(post.posted_at)) continue;
    const shop = post.shops;
    if (!shop) continue;

    const bucket = byShop.get(post.shop_id) ?? {
      shop,
      posts: [],
      authors: new Set<string>(),
    };
    bucket.posts.push(post);
    if (post.author_id) bucket.authors.add(post.author_id);
    byShop.set(post.shop_id, bucket);
  }

  const items: RecentShopFeedItem[] = [];

  for (const entry of byShop.values()) {
    const latestPost = entry.posts[0];
    if (!latestPost) continue;

    items.push({
      shop: entry.shop,
      postCount: entry.posts.length,
      uniquePosterCount: entry.authors.size,
      latestPost,
      latestHashtags: latestPost.hashtags ?? [],
    });
  }

  return items.sort((a, b) => {
    if (b.postCount !== a.postCount) return b.postCount - a.postCount;
    return (
      new Date(b.latestPost.posted_at ?? 0).getTime() -
      new Date(a.latestPost.posted_at ?? 0).getTime()
    );
  });
}

export function countTrendingTags(
  posts: VibePost[],
  limit = 5,
): TrendingTag[] {
  const counts = new Map<string, number>();
  for (const post of posts) {
    if (!isWithinRecentPostsWindow(post.posted_at)) continue;
    for (const tag of post.hashtags ?? []) {
      const normalized = tag.startsWith("#") ? tag : `#${tag}`;
      counts.set(normalized, (counts.get(normalized) ?? 0) + 1);
    }
  }

  return [...counts.entries()]
    .map(([tag, count]) => ({ tag, count }))
    .sort((a, b) => b.count - a.count)
    .slice(0, limit);
}

export async function fetchTonightTrendingTags(limit = 50): Promise<{
  data: TrendingTag[];
  error: string | null;
}> {
  const { start, end } = getTrendingTagWindowJST();

  const { data, error } = await supabase
    .from("vibe_posts")
    .select("hashtags, posted_at")
    .gte("posted_at", start.toISOString())
    .lt("posted_at", end.toISOString())
    .eq("is_guest_post", true);

  if (error) {
    return { data: [], error: userFacingMessage(error, "load") };
  }

  const counts = new Map<string, number>();
  for (const row of data ?? []) {
    for (const tag of normalizeHashtags(row.hashtags)) {
      const normalized = tag.startsWith("#") ? tag : `#${tag}`;
      counts.set(normalized, (counts.get(normalized) ?? 0) + 1);
    }
  }

  const ranked = [...counts.entries()]
    .map(([tag, count]) => ({ tag, count }))
    .sort((a, b) => b.count - a.count)
    .slice(0, limit);

  return { data: ranked, error: null };
}

export async function fetchPostsByHashtag(tag: string): Promise<{
  data: VibePost[];
  error: string | null;
}> {
  const normalized = tag.startsWith("#") ? tag : `#${tag}`;
  const { start, end } = getTrendingTagWindowJST();

  return fetchPostsInWindow({
    sinceIso: start.toISOString(),
    beforeIso: end.toISOString(),
    hashtag: normalized,
  });
}

export type MapShopActivity = {
  shopId: string;
  shop: Shop;
  uniquePosterCount: number;
  postCount: number;
  latestHashtags: string[];
  latestPostId: string;
};

export function buildMapShopActivity(
  posts: VibePost[],
  windowMs: number,
): MapShopActivity[] {
  const byShop = new Map<
    string,
    {
      shop: Shop;
      posts: VibePost[];
      authors: Set<string>;
    }
  >();

  for (const post of posts) {
    if (!post.posted_at) continue;
    const t = new Date(post.posted_at).getTime();
    const now = Date.now();
    if (t < now - windowMs || t > now) continue;
    const shop = post.shops;
    if (!shop) continue;

    const bucket = byShop.get(post.shop_id) ?? {
      shop,
      posts: [],
      authors: new Set<string>(),
    };
    bucket.posts.push(post);
    if (post.author_id) bucket.authors.add(post.author_id);
    byShop.set(post.shop_id, bucket);
  }

  const activities: MapShopActivity[] = [];

  for (const [shopId, entry] of byShop) {
    entry.posts.sort(
      (a, b) =>
        new Date(b.posted_at ?? 0).getTime() -
        new Date(a.posted_at ?? 0).getTime(),
    );
    const latest = entry.posts[0];
    if (!latest) continue;
    activities.push({
      shopId,
      shop: entry.shop,
      uniquePosterCount: entry.authors.size,
      postCount: entry.posts.length,
      latestHashtags: latest.hashtags ?? [],
      latestPostId: latest.id,
    });
  }

  return activities;
}

/** 地図ピンのサイズ段階（選択時間内の投稿数ベース） */
export function mapPinTier(postCount: number): 0 | 1 | 2 | 3 {
  if (postCount <= 0) return 0;
  if (postCount <= 3) return 1;
  if (postCount <= 9) return 2;
  return 3;
}

export function buildMapShopActivityFromCheckins(
  shops: Shop[],
  checkinCounts: Map<string, number>,
): MapShopActivity[] {
  const activities: MapShopActivity[] = [];

  for (const shop of shops) {
    const count = checkinCounts.get(shop.id) ?? 0;
    if (count <= 0) continue;
    if (shop.latitude == null || shop.longitude == null) continue;

    activities.push({
      shopId: shop.id,
      shop,
      uniquePosterCount: count,
      postCount: count,
      latestHashtags: [],
      latestPostId: "",
    });
  }

  return activities.sort((a, b) => b.postCount - a.postCount);
}
