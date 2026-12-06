"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useSearchParams } from "next/navigation";
import {
  deriveLiveShopIdsFromPosts,
  fetchBrowseVibePostsBundleCached,
} from "@/lib/home/api";
import { AREA_FILTERS } from "@/lib/home/filters";
import type { VibePost } from "@/lib/home/types";
import GuestLayout from "@/components/layout/GuestLayout";
import LoadingScreen from "@/components/layout/LoadingScreen";
import SearchIcon from "@/components/icons/SearchIcon";
import SearchModeToggle, {
  type SearchMode,
} from "@/components/search/SearchModeToggle";
import SearchShopCard from "@/components/search/SearchShopCard";
import GuestPostFeedCard from "@/components/posts/GuestPostFeedCard";
import { resolvePostFeedSocialContext } from "@/lib/guest-post/postFeedMergeContext";
import MotionPanel from "@/components/ui/MotionPanel";
import TonightSocialContextBadges from "@/components/profile/TonightSocialContextBadges";
import {
  MERGE_ATTITUDES,
  VIBE_SCALES,
  type MergeAttitude,
  type VibeScale,
} from "@/lib/profile/tonightSocialContext";
import {
  buildShopSearchIndexFromShops,
  filterShopSearchItems,
  isDefaultShopBrowseFilters,
  rankShopSearchItemsForDefaultBrowse,
  sortShopSearchItemsByActivity,
  type ShopSearchItem,
} from "@/lib/search/shopSearch";
import { useUserLocation } from "@/hooks/useUserLocation";
import { getDistanceLabel } from "@/lib/geo/haversine";
import {
  attachAuthorSocialContext,
  filterPostSearchRows,
  type PartySizeFilter,
  type PostSearchRow,
} from "@/lib/search/postSearch";
import { buildTonightCumulativeCupTotals } from "@/lib/guest-post/tonightCups";
import { fetchInterestCountsByPostIds } from "@/lib/interests/postInterestCounts";
import { fetchCommentCountsByPostIds } from "@/lib/comments/api";
import SearchFilterSheet, {
  SearchFilterChip,
  SearchFilterGroup,
} from "@/components/search/SearchFilterSheet";
import {
  GENDER_MIX_OPTIONS,
  MERGE_MEETUP_OPTIONS,
  MERGE_MOOD_OPTIONS,
  type GenderMix,
  type MergeMeetup,
  type MergeMood,
} from "@/lib/guest-post/mazaruSettings";
import {
  defaultPostMazaruDetailFilters,
  MERGE_MAX_HEADCOUNT_FILTER_OPTIONS,
  type MergeMaxHeadcountFilter,
  type PostMazaruDetailFilters,
} from "@/lib/search/postMazaruSearchFilters";
import { isMazaruGenderPreferenceEnabled } from "@/lib/featureFlags/mazaruGenderPreference";
import { filterPostsForViewer } from "@/lib/safety/feedVisibility";
import { fetchMutualBlockUserIds } from "@/lib/safety/userBlocks";
import { supabase } from "@/lib/supabase";

export default function SearchPageClient() {
  const searchParams = useSearchParams();
  const { location: userLocation } = useUserLocation();
  const [posts, setPosts] = useState<VibePost[]>([]);
  const [postRows, setPostRows] = useState<PostSearchRow[]>([]);
  const [shopItems, setShopItems] = useState<ShopSearchItem[]>([]);
  const [liveShopIds, setLiveShopIds] = useState<Set<string>>(new Set());
  const [loading, setLoading] = useState(true);
  const [mode, setMode] = useState<SearchMode>("shops");
  const [search, setSearch] = useState("");
  const [genres, setGenres] = useState<Set<string>>(new Set(["すべて"]));
  const [areas, setAreas] = useState<Set<string>>(new Set(["すべて"]));
  const [minTonightPosts, setMinTonightPosts] = useState(0);
  const [mergeFilters, setMergeFilters] = useState<Set<MergeAttitude>>(
    new Set(),
  );
  const [vibeFilters, setVibeFilters] = useState<Set<VibeScale>>(new Set());
  const [partySize, setPartySize] = useState<PartySizeFilter>("any");
  const [mazaruDetails, setMazaruDetails] = useState<PostMazaruDetailFilters>(
    defaultPostMazaruDetailFilters,
  );
  const [interestCounts, setInterestCounts] = useState<Map<string, number>>(
    new Map(),
  );
  const [commentCounts, setCommentCounts] = useState<Map<string, number>>(
    new Map(),
  );
  const countsRequestRef = useRef(0);
  const [viewerId, setViewerId] = useState<string | null>(null);
  const [blockedUserIds, setBlockedUserIds] = useState<Set<string>>(
    () => new Set(),
  );

  useEffect(() => {
    void supabase.auth.getSession().then(async ({ data: { session } }) => {
      const id = session?.user?.id ?? null;
      setViewerId(id);
      if (id) {
        setBlockedUserIds(await fetchMutualBlockUserIds(id));
      } else {
        setBlockedUserIds(new Set());
      }
    });
  }, []);

  useEffect(() => {
    const query = searchParams.get("q");
    setSearch(query ?? "");
    const m = searchParams.get("mode");
    if (m === "posts") setMode("posts");
    else if (m === "shops") setMode("shops");
  }, [searchParams]);

  useEffect(() => {
    async function load() {
      const bundleResult = await fetchBrowseVibePostsBundleCached();
      if (bundleResult.error || !bundleResult.data) {
        setLoading(false);
        return;
      }

      const { posts: list, shops } = bundleResult.data;
      setPosts(list);
      setLiveShopIds(deriveLiveShopIdsFromPosts(list));

      const [shopItemsNext, withMoods] = await Promise.all([
        Promise.resolve(buildShopSearchIndexFromShops(list, shops)),
        attachAuthorSocialContext(list),
      ]);
      setShopItems(shopItemsNext);
      setPostRows(withMoods);
      setLoading(false);
    }

    void load();
  }, []);

  const shopFilters = useMemo(
    () => ({ search, genres, areas, minTonightPosts }),
    [search, genres, areas, minTonightPosts],
  );

  const filteredShops = useMemo(
    () => filterShopSearchItems(shopItems, shopFilters),
    [shopItems, shopFilters],
  );

  const displayedShops = useMemo(() => {
    if (isDefaultShopBrowseFilters(shopFilters)) {
      return rankShopSearchItemsForDefaultBrowse(filteredShops, userLocation);
    }
    return sortShopSearchItemsByActivity(filteredShops);
  }, [filteredShops, shopFilters, userLocation]);

  const filteredPosts = useMemo(() => {
    const rows = filterPostSearchRows(postRows, {
      search,
      areas,
      mergeAttitudes: mergeFilters,
      vibeScales: vibeFilters,
      partySize,
      mazaruDetails,
    });
    return filterPostsForViewer(rows, viewerId, blockedUserIds);
  }, [
    postRows,
    search,
    areas,
    mergeFilters,
    vibeFilters,
    partySize,
    mazaruDetails,
    viewerId,
    blockedUserIds,
  ]);

  const tonightCupTotals = useMemo(
    () => buildTonightCumulativeCupTotals(filteredPosts),
    [filteredPosts],
  );

  const filteredPostIdsKey = useMemo(
    () => filteredPosts.map((p) => p.id).join(","),
    [filteredPosts],
  );

  useEffect(() => {
    if (mode !== "posts" || filteredPosts.length === 0) return;

    const requestId = ++countsRequestRef.current;
    const ids = filteredPosts.map((p) => p.id).slice(0, 48);

    void (async () => {
      const [interests, comments] = await Promise.all([
        fetchInterestCountsByPostIds(ids),
        fetchCommentCountsByPostIds(ids),
      ]);
      if (countsRequestRef.current !== requestId) return;
      setInterestCounts(interests);
      setCommentCounts(comments);
    })();
  }, [mode, filteredPostIdsKey, filteredPosts]);

  function toggleArea(id: string) {
    setAreas((prev) => {
      const next = new Set(prev);
      if (id === "すべて") return new Set(["すべて"]);
      next.delete("すべて");
      if (next.has(id)) next.delete(id);
      else next.add(id);
      if (next.size === 0) next.add("すべて");
      return next;
    });
  }

  function toggleMergeFilter(id: MergeAttitude) {
    setMergeFilters((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  function toggleVibeFilter(id: VibeScale) {
    setVibeFilters((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  function toggleMazaruMood(id: MergeMood) {
    setMazaruDetails((prev) => {
      const next = new Set(prev.mergeMoods);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return { ...prev, mergeMoods: next };
    });
  }

  function toggleMazaruMeetup(id: MergeMeetup) {
    setMazaruDetails((prev) => {
      const next = new Set(prev.mergeMeetups);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return { ...prev, mergeMeetups: next };
    });
  }

  function toggleMazaruGenderMix(id: GenderMix) {
    setMazaruDetails((prev) => {
      const next = new Set(prev.mergeGenderMix);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return { ...prev, mergeGenderMix: next };
    });
  }

  function setMergeMaxHeadcountFilter(id: MergeMaxHeadcountFilter) {
    setMazaruDetails((prev) => ({ ...prev, mergeMaxHeadcount: id }));
  }

  if (loading) {
    return (
      <LoadingScreen
        message="探す画面を準備しています"
        submessage="お店と投稿の一覧を読み込んでいます"
      />
    );
  }

  const resultCount =
    mode === "shops" ? displayedShops.length : filteredPosts.length;

  return (
    <GuestLayout
      mobileTitle="探す"
      search={search}
      onSearchChange={setSearch}
      genres={mode === "shops" ? genres : new Set(["すべて"])}
      moods={new Set()}
      areas={areas}
      onGenresChange={mode === "shops" ? setGenres : () => {}}
      onMoodsChange={() => {}}
      onAreasChange={setAreas}
      posts={posts}
      filteredCount={resultCount}
      showFilters={mode === "shops"}
      showRightSidebar
      hideMobileFilterButton={mode === "posts"}
    >
      <div className="mx-auto max-w-3xl space-y-5">
        <div>
          <h1 className="text-2xl font-black tracking-tight text-[#eeeaf4]">
            探す
          </h1>
        </div>

        <SearchModeToggle mode={mode} onChange={setMode} />

        {mode === "shops" && (
          <SearchFilterSheet title="今夜の盛り上がり">
            <SearchFilterGroup label="今夜の投稿数">
              {[
                { value: 0, label: "指定なし" },
                { value: 1, label: "1件以上" },
                { value: 3, label: "3件以上" },
              ].map((opt) => (
                <SearchFilterChip
                  key={opt.value}
                  active={minTonightPosts === opt.value}
                  onClick={() => setMinTonightPosts(opt.value)}
                >
                  {opt.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
          </SearchFilterSheet>
        )}

        {mode === "posts" && (
          <SearchFilterSheet title="今夜の気分で絞り込み">
            <SearchFilterGroup label="合流ステータス">
              {MERGE_ATTITUDES.map((m) => (
                <SearchFilterChip
                  key={m.id}
                  active={mergeFilters.has(m.id)}
                  accent="green"
                  onClick={() => toggleMergeFilter(m.id)}
                >
                  {m.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            <SearchFilterGroup label="今夜の飲みの気分">
              {MERGE_MOOD_OPTIONS.map((opt) => (
                <SearchFilterChip
                  key={opt.id}
                  active={mazaruDetails.mergeMoods.has(opt.id)}
                  accent="green"
                  onClick={() => toggleMazaruMood(opt.id)}
                >
                  {opt.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            <SearchFilterGroup label="どこで合流？">
              {MERGE_MEETUP_OPTIONS.map((opt) => (
                <SearchFilterChip
                  key={opt.id}
                  active={mazaruDetails.mergeMeetups.has(opt.id)}
                  accent="green"
                  onClick={() => toggleMazaruMeetup(opt.id)}
                >
                  {opt.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            <SearchFilterGroup label="合流後の最大人数">
              {MERGE_MAX_HEADCOUNT_FILTER_OPTIONS.map((opt) => (
                <SearchFilterChip
                  key={opt.id}
                  active={mazaruDetails.mergeMaxHeadcount === opt.id}
                  accent="green"
                  onClick={() => setMergeMaxHeadcountFilter(opt.id)}
                >
                  {opt.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            {isMazaruGenderPreferenceEnabled() ? (
              <SearchFilterGroup label="求める人数（男女）">
                {GENDER_MIX_OPTIONS.filter((o) => o.id !== "not_say").map(
                  (opt) => (
                    <SearchFilterChip
                      key={opt.id}
                      active={mazaruDetails.mergeGenderMix.has(opt.id)}
                      accent="green"
                      onClick={() => toggleMazaruGenderMix(opt.id)}
                    >
                      {opt.label}
                    </SearchFilterChip>
                  ),
                )}
              </SearchFilterGroup>
            ) : null}
            <SearchFilterGroup label="今の人数">
              {(
                [
                  ["any", "指定なし"],
                  ["solo", "1人"],
                  ["small", "2〜3人"],
                  ["large", "4人以上"],
                ] as const
              ).map(([id, label]) => (
                <SearchFilterChip
                  key={id}
                  active={partySize === id}
                  accent="green"
                  onClick={() => setPartySize(id)}
                >
                  {label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            <SearchFilterGroup label="席の人数感">
              {VIBE_SCALES.map((m) => (
                <SearchFilterChip
                  key={m.id}
                  active={vibeFilters.has(m.id)}
                  onClick={() => toggleVibeFilter(m.id)}
                >
                  {m.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
            <SearchFilterGroup label="エリア">
              {AREA_FILTERS.map((a) => (
                <SearchFilterChip
                  key={a.id}
                  active={areas.has(a.id)}
                  onClick={() => toggleArea(a.id)}
                >
                  {a.label}
                </SearchFilterChip>
              ))}
            </SearchFilterGroup>
          </SearchFilterSheet>
        )}

        <div className="flex items-end justify-between gap-3">
          <div>
            <p className="text-sm font-bold text-[#eeeaf4]">
              {mode === "shops" ? "お店一覧" : "投稿一覧"}
            </p>
            {search.trim() ? (
              <p className="mt-0.5 text-xs text-[#9994a8]">
                「{search.trim()}」で検索中
              </p>
            ) : !areas.has("すべて") && areas.size > 0 ? (
              <p className="mt-0.5 text-xs text-[#9994a8]">
                mazare に登録されたお店をエリアで絞り込み中（Google
                検索は投稿時のお店追加で利用）
              </p>
            ) : mode === "shops" && isDefaultShopBrowseFilters(shopFilters) ? (
              <p className="mt-0.5 text-xs text-[#9994a8]">
                近くの居酒屋・バーなど {displayedShops.length} 件
              </p>
            ) : null}
          </div>
          {mode === "posts" && (
            <span className="rounded-full bg-[#18181f] px-3 py-1 text-xs font-bold tabular-nums text-[#ff3d00]">
              {resultCount}件
            </span>
          )}
        </div>

        <MotionPanel panelKey={mode}>
          {mode === "shops" ? (
            <div className="flex flex-col gap-3">
              {displayedShops.length === 0 ? (
                <EmptySearch />
              ) : (
                displayedShops.map((item) => (
                  <SearchShopCard
                    key={item.shop.id}
                    item={item}
                    live={liveShopIds.has(item.shop.id)}
                    distanceLabel={getDistanceLabel(userLocation, item.shop)}
                  />
                ))
              )}
            </div>
          ) : (
            <div className="grid gap-5 sm:grid-cols-2">
              {filteredPosts.length === 0 ? (
                <EmptySearch />
              ) : (
                filteredPosts.map((post) => (
                  <article
                    key={post.id}
                    className="overflow-hidden rounded-2xl border border-white/[0.07] bg-[#111118]"
                  >
                    <GuestPostFeedCard
                      post={post}
                      authorSocialContext={resolvePostFeedSocialContext(post)}
                      tonightTotalCups={tonightCupTotals.get(post.id) ?? null}
                      interestCount={interestCounts.get(post.id) ?? 0}
                      commentCount={commentCounts.get(post.id) ?? 0}
                      showActions={false}
                    />
                  </article>
                ))
              )}
            </div>
          )}
        </MotionPanel>
      </div>
    </GuestLayout>
  );
}

function EmptySearch() {
  return (
    <div className="col-span-full rounded-2xl border border-dashed border-white/10 bg-[#111118] px-6 py-12 text-center">
      <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-[#18181f]">
        <SearchIcon size={28} color="#5a5668" />
      </div>
      <p className="mt-4 text-sm font-bold text-[#eeeaf4]">
        条件に合う結果がありません
      </p>
      <p className="mt-2 text-sm text-[#9994a8]">
        キーワードやフィルターを変えてみてください
      </p>
    </div>
  );
}
