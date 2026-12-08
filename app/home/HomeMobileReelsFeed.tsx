"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useSearchParams } from "next/navigation";
import { invalidateCachedPrefix } from "@/lib/cache/clientCache";
import { supabase } from "@/lib/supabase";
import {
  fetchHomeReelsFeed,
  type HomeReelsPost,
} from "@/lib/home/fetchHomeReelsFeed";
import { ensureFreshSession } from "@/lib/auth/session";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import { useContactAuthPrompt } from "@/hooks/useContactAuthPrompt";
import { buildTonightCumulativeCupTotals } from "@/lib/guest-post/tonightCups";
import { fetchCommentCountsByPostIds } from "@/lib/comments/api";
import {
  createContactRequest,
  fetchContactRequestCountsByPostIds,
  fetchUserContactedAuthorIds,
} from "@/lib/matching/contactRequests";
import { isPostOpenForContact } from "@/lib/profile/buildPostSocialContext";
import { useUserLocation } from "@/hooks/useUserLocation";
import HomeReelsScroller from "@/components/home/reels/HomeReelsScroller";
import BottomNav from "@/components/BottomNav";
import LoadingScreen from "@/components/layout/LoadingScreen";
import NativeInboxActions from "@/components/native/NativeInboxActions";
import { useNativeApp } from "@/hooks/useNativeApp";
import type { User } from "@supabase/supabase-js";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import {
  mergeShopNearestStations,
  useEnrichShopNearestStations,
} from "@/hooks/useEnrichShopNearestStations";
import type { Shop } from "@/lib/home/types";
import { attachAuthorTonightMoods } from "@/lib/search/postSearch";
import { userFacingMessage } from "@/lib/errors/userFacing";
import {
  MOBILE_HOME_FEED_BOTTOM,
  MOBILE_HOME_FEED_TOP,
} from "@/lib/layout/nav";

export default function HomeMobileReelsFeed() {
  const { isNative } = useNativeApp();
  const searchParams = useSearchParams();
  const { promptContactLogin } = useContactAuthPrompt();
  const { user: authUser, ready: authReady } = useAnonymousAuth();
  const [user, setUser] = useState<User | null>(null);
  const userRef = useRef<User | null>(null);
  const visibleChannelRef = useRef<ReturnType<typeof supabase.channel> | null>(
    null,
  );

  const [posts, setPosts] = useState<HomeReelsPost[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [submittingId, setSubmittingId] = useState<string | null>(null);
  const [contactedAuthorIds, setContactedAuthorIds] = useState<Set<string>>(
    new Set(),
  );
  const [contactCounts, setContactCounts] = useState<Map<string, number>>(
    new Map(),
  );
  const [commentCounts, setCommentCounts] = useState<Map<string, number>>(
    new Map(),
  );
  const { location: userLocation } = useUserLocation();

  const loadCounts = useCallback(
    async (postIds: string[]) => {
      if (postIds.length === 0) return;
      const activeUser = userRef.current;
      const [contacts, comments] = await Promise.all([
        fetchContactRequestCountsByPostIds(postIds),
        fetchCommentCountsByPostIds(postIds),
      ]);
      setContactCounts((prev) => {
        const next = new Map(prev);
        contacts.forEach((v, k) => next.set(k, v));
        return next;
      });
      setCommentCounts((prev) => {
        const next = new Map(prev);
        comments.forEach((v, k) => next.set(k, v));
        return next;
      });
    },
    [],
  );

  const reloadFeed = useCallback(
    async (activeUser: User | null) => {
      const { data, error: feedError } = await fetchHomeReelsFeed(
        activeUser?.id ?? null,
      );
      if (feedError) {
        setError(userFacingMessage(feedError, "load"));
        setPosts([]);
        return;
      }
      setError(null);
      const withMoods = await attachAuthorTonightMoods(data);
      setPosts(withMoods);

      const priorityIds = data.slice(0, 5).map((p) => p.id);
      void loadCounts(priorityIds);
      if (data.length > 5) {
        window.setTimeout(() => {
          void loadCounts(data.slice(5).map((p) => p.id));
        }, 400);
      }

      if (activeUser) {
        void fetchUserContactedAuthorIds(activeUser.id).then(
          setContactedAuthorIds,
        );
      } else {
        setContactedAuthorIds(new Set());
      }
    },
    [loadCounts],
  );

  useEffect(() => {
    userRef.current = user;
  }, [user]);

  useEffect(() => {
    if (!authReady) return;
    setUser(authUser);
    userRef.current = authUser;
    void reloadFeed(authUser);
  }, [authReady, authUser, reloadFeed]);

  useEffect(() => {
    const shouldRefresh =
      searchParams.get("posted") === "1" ||
      (typeof window !== "undefined" &&
        sessionStorage.getItem("mazare_feed_refresh") === "1");
    if (!shouldRefresh) return;
    sessionStorage.removeItem("mazare_feed_refresh");
    invalidateCachedPrefix("browse-vibe-posts");
    void reloadFeed(userRef.current);
  }, [searchParams, reloadFeed]);

  useEffect(() => {
    let cancelled = false;

    async function boot() {
      try {
        await Promise.race([
          reloadFeed(userRef.current),
          new Promise<void>((r) => setTimeout(r, 12_000)),
        ]);
      } catch {
        if (!cancelled) {
          setError("フィードを読み込めませんでした。再読み込みしてください。");
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void boot();
    void ensureFreshSession().catch(() => {});

    const feedChannel = supabase
      .channel("home-reels-feed")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "vibe_posts" },
        () => void reloadFeed(userRef.current),
      )
      .subscribe();

    return () => {
      cancelled = true;
      void supabase.removeChannel(feedChannel);
      if (visibleChannelRef.current) {
        void supabase.removeChannel(visibleChannelRef.current);
      }
    };
  }, [reloadFeed]);

  const tonightCupTotals = useMemo(
    () => buildTonightCumulativeCupTotals(posts),
    [posts],
  );

  const onVisiblePostChange = useCallback(
    (postId: string) => {
      void loadCounts([postId]);

      if (visibleChannelRef.current) {
        void supabase.removeChannel(visibleChannelRef.current);
      }

      visibleChannelRef.current = supabase
        .channel(`home-reels-visible-${postId}`)
        .on(
          "postgres_changes",
          {
            event: "*",
            schema: "public",
            table: "contact_requests",
            filter: `vibe_post_id=eq.${postId}`,
          },
          () => void loadCounts([postId]),
        )
        .on(
          "postgres_changes",
          {
            event: "*",
            schema: "public",
            table: "comments",
            filter: `vibe_post_id=eq.${postId}`,
          },
          () => void loadCounts([postId]),
        )
        .subscribe();
    },
    [loadCounts],
  );

  const onCommentCountChange = useCallback((postId: string, count: number) => {
    setCommentCounts((prev) => {
      if ((prev.get(postId) ?? 0) === count) return prev;
      const next = new Map(prev);
      next.set(postId, count);
      return next;
    });
  }, []);

  async function handleContact(post: HomeReelsPost, message: string) {
    if (submittingId) return;
    const shop = post.shops;
    const authorId = post.author_id;
    if (!shop || !authorId) return;

    if (!isPostOpenForContact(post)) {
      setError("この投稿者は今夜の合流・連絡を受け付けていません");
      return;
    }

    if (!isRegisteredUser(user)) {
      promptContactLogin("/home");
      return;
    }

    if (contactedAuthorIds.has(authorId)) {
      setError("このユーザーにはすでに連絡済みです");
      return;
    }

    setSubmittingId(post.id);
    const result = await createContactRequest({
      fromUserId: user!.id,
      toUserId: authorId,
      vibePostId: post.id,
      shopId: shop.id,
      message,
    });
    setSubmittingId(null);

    if (result.error) {
      setError(userFacingMessage(result.error, "load"));
      throw new Error(result.error);
    }

    setContactedAuthorIds((prev) => new Set(prev).add(authorId));
    void loadCounts([post.id]);
  }

  const stationMap = useEnrichShopNearestStations(
    useMemo(
      () =>
        posts
          .map((post) => post.shops)
          .filter((shop): shop is Shop => Boolean(shop)),
      [posts],
    ),
  );

  const enrichedPosts = useMemo(
    () =>
      posts.map((post) => ({
        ...post,
        shops: mergeShopNearestStations(post.shops, stationMap) ?? post.shops,
      })),
    [posts, stationMap],
  );

  useEffect(() => {
    document.documentElement.dataset.mazareHomeFeed = "1";
    return () => {
      delete document.documentElement.dataset.mazareHomeFeed;
    };
  }, []);

  if (loading) {
    return (
      <LoadingScreen
        branded
        message="フィードを読み込んでいます"
        submessage="今夜の投稿を集めています"
      />
    );
  }

  return (
    <div className="h-[100svh] overflow-hidden bg-[#080810] text-[#eeeaf4]">
      {error && (
        <p className="absolute inset-x-4 top-3 z-[120] rounded-lg border border-red-500/30 bg-red-500/10 px-3 py-2 text-center text-xs text-red-400">
          {error}
        </p>
      )}

      {/* 1投稿 = 1画面。safe-top〜タブ上までを固定し、はみ出しをクリップ */}
      <div
        className="fixed inset-x-0 z-0 flex justify-center overflow-hidden"
        style={{
          top: MOBILE_HOME_FEED_TOP,
          bottom: MOBILE_HOME_FEED_BOTTOM,
        }}
      >
        <NativeInboxActions floating className="absolute right-3 top-2 z-20" />
        <HomeReelsScroller
          className="w-full max-w-[480px]"
          posts={enrichedPosts}
          tonightCupTotals={tonightCupTotals}
          contactCounts={contactCounts}
          commentCounts={commentCounts}
          contactedAuthorIds={contactedAuthorIds}
          contactLoadingId={submittingId}
          userLocation={userLocation}
          onContact={handleContact}
          viewerCanContact={isRegisteredUser(user)}
          onContactLoginRequired={() => promptContactLogin("/home")}
          onVisiblePostChange={onVisiblePostChange}
          onCommentCountChange={onCommentCountChange}
        />
      </div>

      <BottomNav />
    </div>
  );
}
