"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { GeoPoint } from "@/lib/geo/haversine";
import type { VibePost } from "@/lib/home/types";
import type { HomeReelsPost } from "@/lib/home/fetchHomeReelsFeed";
import HomeReelSlide from "@/components/home/reels/HomeReelSlide";

type ShopPostReelOverlayProps = {
  posts: VibePost[];
  startPostId: string;
  tonightCupTotals: Map<string, number>;
  contactCounts: Map<string, number>;
  commentCounts: Map<string, number>;
  contactedAuthorIds: Set<string>;
  userLocation: GeoPoint | null;
  viewerCanContact: boolean;
  onContactLoginRequired: () => void;
  onClose: () => void;
};

export default function ShopPostReelOverlay({
  posts,
  startPostId,
  tonightCupTotals,
  contactCounts,
  commentCounts,
  contactedAuthorIds,
  userLocation,
  viewerCanContact,
  onContactLoginRequired,
  onClose,
}: ShopPostReelOverlayProps) {
  const scrollRef = useRef<HTMLDivElement>(null);
  const [activeId, setActiveId] = useState(startPostId);
  const [localCommentCounts, setLocalCommentCounts] =
    useState<Map<string, number>>(commentCounts);

  useEffect(() => {
    setLocalCommentCounts(commentCounts);
  }, [commentCounts]);

  useEffect(() => {
    document.body.style.overflow = "hidden";
    return () => {
      document.body.style.overflow = "";
    };
  }, []);

  useEffect(() => {
    const root = scrollRef.current;
    if (!root) return;
    const target = root.querySelector<HTMLElement>(
      `[data-reel-id="${CSS.escape(startPostId)}"]`,
    );
    target?.scrollIntoView({ block: "start" });
  }, [startPostId]);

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
        if (pick && pick.ratio >= 0.5) {
          setActiveId(pick.id);
        }
      },
      { root, threshold: [0.5, 0.75] },
    );

    nodes.forEach((n) => observer.observe(n));
    return () => observer.disconnect();
  }, [posts]);

  const onCommentCountChange = useCallback((postId: string, count: number) => {
    setLocalCommentCounts((prev) => {
      const next = new Map(prev);
      next.set(postId, count);
      return next;
    });
  }, []);

  return (
    <div className="fixed inset-0 z-[220] bg-[#080810]">
      <button
        type="button"
        onClick={onClose}
        aria-label="閉じる"
        className="absolute left-4 top-[max(12px,env(safe-area-inset-top))] z-30 flex h-10 w-10 items-center justify-center rounded-full bg-black/50 text-lg text-white backdrop-blur-sm"
      >
        ×
      </button>
      <div
        ref={scrollRef}
        className="scrollbar-hidden mx-auto h-full w-full max-w-[480px] snap-y snap-mandatory overflow-y-scroll bg-[#080810]"
      >
        {posts.map((post) => (
          <section
            key={post.id}
            data-reel-id={post.id}
            className="relative h-[100dvh] shrink-0 snap-start snap-always"
          >
            <HomeReelSlide
              post={post as HomeReelsPost}
              isActive={activeId === post.id}
              tonightTotalCups={tonightCupTotals.get(post.id) ?? null}
              contactCount={contactCounts.get(post.id) ?? 0}
              commentCount={localCommentCounts.get(post.id) ?? 0}
              contacted={
                post.author_id
                  ? contactedAuthorIds.has(post.author_id)
                  : false
              }
              contactLoading={false}
              userLocation={userLocation}
              onContact={async () => {}}
              viewerCanContact={viewerCanContact}
              onContactLoginRequired={onContactLoginRequired}
              onCommentCountChange={(count) => onCommentCountChange(post.id, count)}
            />
          </section>
        ))}
      </div>
    </div>
  );
}