import type { PostAudience } from "@/lib/drinkBuddies/types";

export function normalizePostAudience(
  raw: unknown,
): PostAudience {
  return raw === "buddies" ? "buddies" : "network";
}

/** RLS 未適用環境でもクライアント側でフィルタ（本番は DB ポリシーが正） */
export function filterPostsByAudience<T extends {
  author_id?: string | null;
  audience?: PostAudience | string | null;
}>(
  posts: T[],
  viewerId: string | null,
  buddyIds: Set<string>,
): T[] {
  return posts.filter((post) => {
    const audience = normalizePostAudience(post.audience);
    if (audience === "network") return true;
    if (!post.author_id) return false;
    if (viewerId && post.author_id === viewerId) return true;
    if (!viewerId) return false;
    return buddyIds.has(post.author_id);
  });
}