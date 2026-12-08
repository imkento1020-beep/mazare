"use client";

import { useEffect, useRef, useState } from "react";
import RegisteredOnlyLink from "@/components/auth/RegisteredOnlyLink";
import type { HomeReelsPost } from "@/lib/home/fetchHomeReelsFeed";
import type { GeoPoint } from "@/lib/geo/haversine";
import HomeReelSlide from "@/components/home/reels/HomeReelSlide";
import { MOBILE_HOME_SLIDE_HEIGHT } from "@/lib/layout/nav";

const SLIDE_CLASS =
  "relative shrink-0 snap-start snap-always snap-stop-always overflow-hidden";

type HomeReelsScrollerProps = {
  posts: HomeReelsPost[];
  tonightCupTotals: Map<string, number>;
  contactCounts: Map<string, number>;
  commentCounts: Map<string, number>;
  contactedAuthorIds: Set<string>;
  contactLoadingId: string | null;
  userLocation: GeoPoint | null;
  onContact: (post: HomeReelsPost, message: string) => void | Promise<void>;
  viewerCanContact: boolean;
  onContactLoginRequired: () => void;
  onVisiblePostChange: (postId: string) => void;
  onCommentCountChange: (postId: string, count: number) => void;
};

export default function HomeReelsScroller({
  posts,
  tonightCupTotals,
  contactCounts,
  commentCounts,
  contactedAuthorIds,
  contactLoadingId,
  userLocation,
  onContact,
  viewerCanContact,
  onContactLoginRequired,
  onVisiblePostChange,
  onCommentCountChange,
}: HomeReelsScrollerProps) {
  const scrollRef = useRef<HTMLDivElement>(null);
  const [activeId, setActiveId] = useState<string | null>(posts[0]?.id ?? null);

  useEffect(() => {
    const first = posts[0]?.id ?? null;
    setActiveId(first);
    if (first) onVisiblePostChange(first);
  }, [posts, onVisiblePostChange]);

  useEffect(() => {
    const root = scrollRef.current;
    if (!root || posts.length === 0) return;

    const nodes = root.querySelectorAll<HTMLElement>("[data-reel-id]");
    const observer = new IntersectionObserver(
      (entries) => {
        let pick: { id: string; ratio: number } | null = null;
        for (const entry of entries) {
          if (!entry.isIntersecting) continue;
          const id = entry.target.getAttribute("data-reel-id");
          if (!id) continue;
          if (!pick || entry.intersectionRatio > pick.ratio) {
            pick = { id, ratio: entry.intersectionRatio };
          }
        }
        if (pick && pick.ratio >= 0.6) {
          setActiveId((prev) => {
            if (prev !== pick!.id) onVisiblePostChange(pick!.id);
            return pick!.id;
          });
        }
      },
      { root, threshold: [0.6, 0.85] },
    );

    nodes.forEach((n) => observer.observe(n));
    return () => observer.disconnect();
  }, [posts, onVisiblePostChange]);

  if (posts.length === 0) {
    return (
      <div
        className="flex flex-col items-center justify-center bg-[#080810] px-8 text-center"
        style={{ height: MOBILE_HOME_SLIDE_HEIGHT }}
      >
        <p className="text-lg font-bold text-[#eeeaf4]">
          今夜の様子を、最初に投稿しよう
        </p>
        <p className="mt-2 text-sm text-[#9994a8]">
          今いるお店の雰囲気をシェアして、街の夜を動かそう。
        </p>
        <RegisteredOnlyLink
          href="/post"
          className="mt-8 rounded-full bg-[#ff3d00] px-10 py-3.5 text-sm font-bold text-white shadow-[0_8px_32px_rgba(255,61,0,0.45)]"
        >
          投稿する
        </RegisteredOnlyLink>
      </div>
    );
  }

  const slideHeight = { height: MOBILE_HOME_SLIDE_HEIGHT };

  return (
    <div
      ref={scrollRef}
      className="scrollbar-hidden mx-auto w-full max-w-[480px] snap-y snap-mandatory scroll-smooth overflow-y-scroll overscroll-none bg-[#080810]"
      style={slideHeight}
    >
      {posts.map((post) => (
        <section
          key={post.id}
          data-reel-id={post.id}
          className={SLIDE_CLASS}
          style={slideHeight}
        >
          <HomeReelSlide
            post={post}
            isActive={activeId === post.id}
            tonightTotalCups={tonightCupTotals.get(post.id) ?? null}
            contactCount={contactCounts.get(post.id) ?? 0}
            commentCount={commentCounts.get(post.id) ?? 0}
            contacted={
              post.author_id
                ? contactedAuthorIds.has(post.author_id)
                : false
            }
            contactLoading={contactLoadingId === post.id}
            userLocation={userLocation}
            onContact={(message) => onContact(post, message)}
            viewerCanContact={viewerCanContact}
            onContactLoginRequired={onContactLoginRequired}
            onCommentCountChange={(n) => onCommentCountChange(post.id, n)}
          />
        </section>
      ))}
    </div>
  );
}
