import type { VibePost } from "@/lib/home/types";

type PostLike = Pick<
  VibePost,
  "id" | "author_id" | "is_hidden" | "is_guest_post"
>;

export function filterPostsForViewer<T extends PostLike>(
  posts: T[],
  viewerId: string | null | undefined,
  blockedUserIds: Set<string>,
): T[] {
  return posts.filter((post) => {
    if (post.is_hidden === true) {
      if (!viewerId || post.author_id !== viewerId) return false;
    }

    const authorId = post.author_id;
    if (authorId && blockedUserIds.has(authorId)) {
      if (viewerId && authorId === viewerId) return true;
      return false;
    }

    return true;
  });
}

export function filterCommentsForViewer<
  T extends { author_id?: string | null; is_hidden?: boolean | null },
>(comments: T[], viewerId: string | null, blockedUserIds: Set<string>): T[] {
  return comments.filter((c) => {
    if (c.is_hidden === true) {
      if (!viewerId || c.author_id !== viewerId) return false;
    }
    const authorId = c.author_id;
    if (authorId && blockedUserIds.has(authorId)) {
      if (viewerId && authorId === viewerId) return true;
      return false;
    }
    return true;
  });
}