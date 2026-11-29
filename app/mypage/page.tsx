"use client";

import { useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import RegisteredOnlyLink from "@/components/auth/RegisteredOnlyLink";
import { supabase } from "@/lib/supabase";
import { clearStoredAppMode, setStoredAppMode } from "@/lib/auth/mode";
import {
  cancelInterest,
  fetchGuestProfile,
  fetchTonightInterests,
  fetchUserGuestPosts,
  fetchUserInterestStats,
  fetchUserInterests,
} from "@/lib/mypage/api";
import ProfileHero from "@/components/profile/ProfileHero";
import ContactInboxSection from "@/components/mypage/ContactInboxSection";
import ProfileSection from "@/components/profile/ProfileSection";
import MyPageTabBar, { type MyPageTab } from "@/components/mypage/MyPageTabBar";
import DrinkLogStatsCard from "@/components/mypage/DrinkLogStatsCard";
import DrinkLogViewToggle, {
  type DrinkLogView,
} from "@/components/mypage/DrinkLogViewToggle";
import MotionPanel from "@/components/ui/MotionPanel";
import MyPostGrid from "@/components/mypage/MyPostGrid";
import DrinkLogCalendar from "@/components/mypage/DrinkLogCalendar";
import {
  computeDrinkLogLifetimeStats,
  listVisitedShopsFromPosts,
} from "@/lib/profile/drinkLogStats";
import { ensureFreshSession } from "@/lib/auth/session";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import NotificationsShortcut from "@/components/mypage/NotificationsShortcut";
import MyPageSkeleton from "@/components/ui/MyPageSkeleton";
import {
  acceptStaffInviteWithRole,
  fetchPendingInvitesForEmail,
  type StaffInvite,
} from "@/lib/staff/api";
import { syncPendingStaffInviteNotifications } from "@/lib/notifications/api";
import {
  fetchUserFavorites,
  removeFavoriteShop,
  type FavoriteShop,
} from "@/lib/favorites/api";
import {
  deriveLiveShopIdsFromPosts,
  fetchBrowseVibePostsBundleCached,
} from "@/lib/home/api";
import { formatPostedAt } from "@/lib/home/types";
import type { InterestRow, TodayInterestRow, VibePost } from "@/lib/home/types";
import GuestLayout from "@/components/layout/GuestLayout";
import { HeartIcon } from "@/components/icons/MazareIcons";
import FavoriteShopCard from "@/components/favorites/FavoriteShopCard";
import TonightInterestCard from "@/components/interests/TonightInterestCard";
import DrinkBuddiesSection from "@/components/mypage/DrinkBuddiesSection";
import AccountDrinkProfileSection from "@/components/mypage/AccountDrinkProfileSection";
import type { GuestProfile } from "@/lib/mypage/types";
import type { User } from "@supabase/supabase-js";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import LoginRequiredPanel from "@/components/auth/LoginRequiredPanel";

export default function MyPage() {
  const router = useRouter();
  const { user: authUser, ready: authReady } = useAnonymousAuth();
  const [user, setUser] = useState<User | null>(null);
  const [profile, setProfile] = useState<GuestProfile | null>(null);
  const [interests, setInterests] = useState<InterestRow[]>([]);
  const [todayInterests, setTodayInterests] = useState<TodayInterestRow[]>([]);
  const [favorites, setFavorites] = useState<FavoriteShop[]>([]);
  const [liveShopIds, setLiveShopIds] = useState<Set<string>>(new Set());
  const [sidebarPosts, setSidebarPosts] = useState<VibePost[]>([]);
  const [myPosts, setMyPosts] = useState<VibePost[]>([]);
  const [myPostsError, setMyPostsError] = useState<string | null>(null);
  const [stats, setStats] = useState({ totalInterests: 0, visitedShops: 0 });
  const [staffInvites, setStaffInvites] = useState<StaffInvite[]>([]);
  const [acceptingInviteId, setAcceptingInviteId] = useState<string | null>(null);
  const [cancelingInterestId, setCancelingInterestId] = useState<string | null>(null);
  const [removingFavoriteId, setRemovingFavoriteId] = useState<string | null>(null);
  const [inviteError, setInviteError] = useState<string | null>(null);
  const [favoriteError, setFavoriteError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [loggingOut, setLoggingOut] = useState(false);
  const [tab, setTab] = useState<MyPageTab>("drink_log");
  const [drinkLogView, setDrinkLogView] = useState<DrinkLogView>("grid");
  const drinkLogLifetime = useMemo(
    () => computeDrinkLogLifetimeStats(myPosts),
    [myPosts],
  );
  const visitedShops = useMemo(
    () => listVisitedShopsFromPosts(myPosts),
    [myPosts],
  );

  async function loadMyPageData(sessionUser: User) {
    void syncPendingStaffInviteNotifications();

    const [
      profileResult,
      interestsResult,
      todayInterestsResult,
      interestStats,
      browseResult,
      myPostsResult,
      invitesResult,
      favoritesResult,
    ] = await Promise.all([
      fetchGuestProfile(sessionUser),
      fetchUserInterests(sessionUser.id),
      fetchTonightInterests(sessionUser.id),
      fetchUserInterestStats(sessionUser.id),
      fetchBrowseVibePostsBundleCached(),
      fetchUserGuestPosts(sessionUser.id),
      sessionUser.email
        ? fetchPendingInvitesForEmail(sessionUser.email)
        : Promise.resolve({ data: [], error: null }),
      fetchUserFavorites(sessionUser.id),
    ]);

    setProfile(profileResult.data);
    setInterests(interestsResult.data);
    setTodayInterests(todayInterestsResult.data);
    setStats(interestStats);
    const sidebar = browseResult.data?.posts ?? [];
    setSidebarPosts(sidebar);
    setLiveShopIds(deriveLiveShopIdsFromPosts(sidebar));
    setMyPosts(myPostsResult.data);
    if (myPostsResult.error) setMyPostsError(myPostsResult.error);
    setStaffInvites(invitesResult.data);
    if (favoritesResult.error) setFavoriteError(favoritesResult.error);
    setFavorites(favoritesResult.data);
  }

  useEffect(() => {
    if (!authReady) return;

    async function load() {
      await ensureFreshSession().catch(() => {});
      const {
        data: { session },
      } = await supabase.auth.getSession();
      const active = session?.user ?? authUser;

      if (!active || !isRegisteredUser(active)) {
        setUser(active ?? null);
        setLoading(false);
        return;
      }

      setUser(active);

      await loadMyPageData(active);
      setLoading(false);
    }

    void load();
  }, [authReady, authUser]);

  useEffect(() => {
    if (!user || tab !== "tonight" || loading) return;
    void fetchTonightInterests(user.id).then((result) => {
      setTodayInterests(result.data);
    });
  }, [tab, user, loading]);

  useEffect(() => {
    if (!user || loading) return;

    const onFocus = () => {
      void ensureFreshSession()
        .catch(() => {})
        .then(() => loadMyPageData(user));
    };

    const onVis = () => {
      if (document.visibilityState === "visible") onFocus();
    };

    window.addEventListener("focus", onFocus);
    document.addEventListener("visibilitychange", onVis);
    return () => {
      window.removeEventListener("focus", onFocus);
      document.removeEventListener("visibilitychange", onVis);
    };
  }, [user, loading]);

  useEffect(() => {
    if (loading || staffInvites.length === 0) return;
    if (typeof window === "undefined") return;
    if (window.location.hash !== "#staff-invites") return;

    const timer = window.setTimeout(() => {
      document
        .getElementById("staff-invites")
        ?.scrollIntoView({ behavior: "smooth", block: "start" });
    }, 50);

    return () => window.clearTimeout(timer);
  }, [loading, staffInvites.length]);

  async function handleAcceptInvite(inviteId: string) {
    if (!user || acceptingInviteId) return;

    setAcceptingInviteId(inviteId);
    setInviteError(null);

    const { error } = await acceptStaffInviteWithRole(inviteId, user);

    setAcceptingInviteId(null);

    if (error) {
      setInviteError(error);
      return;
    }

    setStaffInvites((prev) => prev.filter((invite) => invite.id !== inviteId));
    setStoredAppMode("owner");
    router.replace("/owner/dashboard");
  }

  async function handleCancelTodayInterest(interestId: string) {
    if (!user || cancelingInterestId) return;

    setCancelingInterestId(interestId);

    const { error } = await cancelInterest(interestId, user.id);

    setCancelingInterestId(null);

    if (error) return;

    setTodayInterests((prev) => prev.filter((item) => item.id !== interestId));
    setInterests((prev) => prev.filter((item) => item.id !== interestId));
    setStats((prev) => ({
      ...prev,
      totalInterests: Math.max(0, prev.totalInterests - 1),
    }));
  }

  async function handleRemoveFavorite(shopId: string) {
    if (!user || removingFavoriteId) return;

    setRemovingFavoriteId(shopId);
    setFavoriteError(null);

    const { error } = await removeFavoriteShop(user.id, shopId);

    setRemovingFavoriteId(null);

    if (error) {
      setFavoriteError(error);
      return;
    }

    setFavorites((prev) => prev.filter((item) => item.shop_id !== shopId));
  }

  async function handleLogout() {
    setLoggingOut(true);
    clearStoredAppMode();
    await supabase.auth.signOut();
    router.replace("/");
  }

  if (loading) {
    return (
      <GuestLayout
        mobileTitle="マイページ"
        menuOnly
        showFilters={false}
        showRightSidebar={false}
        showMobileSearch={false}
      >
        <MyPageSkeleton />
      </GuestLayout>
    );
  }

  if (!isRegisteredUser(user)) {
    return (
      <GuestLayout
        mobileTitle="マイページ"
        menuOnly
        showFilters={false}
        showRightSidebar={false}
        showMobileSearch={false}
      >
        <div className="mx-auto max-w-lg px-2 pt-6">
          <LoginRequiredPanel
            returnPath="/mypage"
            title="マイページ"
            description="飲みログやプロフィール、お気に入りのお店を管理するにはログインしてください。"
          />
          <Link
            href="/home"
            className="mt-6 block text-center text-sm font-semibold text-[#9994a8] hover:text-[#eeeaf4]"
          >
            ホームに戻る
          </Link>
        </div>
      </GuestLayout>
    );
  }

  const displayName = profile?.display_name ?? "ゲスト";

  return (
    <GuestLayout
      mobileTitle="マイページ"
      menuOnly
      showFilters={false}
      showRightSidebar
      showMobileSearch={false}
      posts={sidebarPosts}
      filteredCount={sidebarPosts.length}
    >
      <div className="mx-auto max-w-2xl space-y-4">
      <ProfileHero
        displayName={displayName}
        avatarUrl={profile?.profile_image}
        bio={profile?.bio}
        footnote={user?.email ?? undefined}
        socialContext={{
          mergeAttitude: profile?.mergeAttitude ?? null,
          vibeScale: profile?.vibeScale ?? null,
        }}
        stats={[
          { value: myPosts.length, label: "投稿" },
          { value: stats.totalInterests, label: "行くかも" },
          { value: stats.visitedShops, label: "行った店" },
        ]}
        actions={
          <>
            <Link
              href="/mypage/edit"
              className="flex-1 rounded-xl border border-white/12 bg-[#18181f] px-4 py-2.5 text-center text-xs font-bold text-[#eeeaf4] transition hover:border-[#ff3d00]/35"
            >
              プロフィール編集
            </Link>
            <RegisteredOnlyLink
              href="/post"
              className="flex-1 rounded-xl bg-[#ff3d00] px-4 py-2.5 text-center text-xs font-bold text-white shadow-[0_4px_20px_rgba(255,61,0,0.35)] transition hover:bg-[#e63600]"
            >
              今夜を投稿
            </RegisteredOnlyLink>
          </>
        }
      />

      <div className="mt-2 rounded-2xl border border-white/[0.07] bg-[#111118] px-1">
        <MyPageTabBar active={tab} onChange={setTab} />
      </div>

      <MotionPanel panelKey={tab}>
      {tab === "drink_log" && (
        <div id="drink-log" className="mt-4 space-y-4 pb-4">
          {myPostsError && (
            <p className="rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-400">
              {myPostsError}
            </p>
          )}
          <DrinkLogStatsCard
            lifetime={drinkLogLifetime}
            visitedShops={visitedShops}
          />
          <div className="relative z-20 rounded-2xl border border-white/[0.07] bg-[#111118] p-1">
            <DrinkLogViewToggle view={drinkLogView} onChange={setDrinkLogView} />
          </div>
          {drinkLogView === "grid" ? (
            <div className="relative z-0">
              <MyPostGrid posts={myPosts} />
            </div>
          ) : (
            <DrinkLogCalendar posts={myPosts} />
          )}
        </div>
      )}

      {tab === "tonight" && (
        <div className="mt-4 space-y-4 pb-4">
          {user ? <ContactInboxSection userId={user.id} /> : null}
          <ProfileSection
            title="今夜の行くかも"
            description="17:00〜翌5:00に追加したお店"
            actionHref="/tonight"
            actionLabel="詳細"
          >
            <div className="space-y-2">
              {todayInterests.length === 0 ? (
                <p className="rounded-2xl border border-white/[0.07] bg-[#111118] p-5 text-sm text-[#9994a8]">
                  今夜の行くかもはまだありません。ホームで気になる投稿から追加してみましょう。
                </p>
              ) : (
                todayInterests.map((item) => (
                  <TonightInterestCard
                    key={item.id}
                    item={item}
                    onCancel={handleCancelTodayInterest}
                    canceling={cancelingInterestId === item.id}
                  />
                ))
              )}
            </div>
          </ProfileSection>
        </div>
      )}

      {tab === "account" && (
        <div className="mt-4 space-y-8 pb-4">
      <NotificationsShortcut />
      {user ? <DrinkBuddiesSection userId={user.id} /> : null}
      {user ? <AccountDrinkProfileSection userId={user.id} /> : null}

      {staffInvites.length > 0 && (
        <ProfileSection
          title="スタッフ招待"
          description="承認すると店舗管理画面が使えます"
          className="scroll-mt-24"
        >
          <div id="staff-invites" className="space-y-2">
            {staffInvites.map((invite) => (
              <div
                key={invite.id}
                className="rounded-2xl border border-[#ff3d00]/35 bg-[#ff3d00]/10 p-4"
              >
                <p className="font-bold text-[#eeeaf4]">
                  {invite.shops?.name ?? "お店"}
                </p>
                <p className="mt-1 text-sm text-[#9994a8]">
                  スタッフとして招待されています
                </p>
                <button
                  type="button"
                  onClick={() => handleAcceptInvite(invite.id)}
                  disabled={acceptingInviteId === invite.id}
                  className="mt-3 w-full rounded-xl bg-[#ff3d00] py-2.5 text-sm font-bold text-white transition hover:bg-[#e63600] disabled:opacity-60"
                >
                  {acceptingInviteId === invite.id ? "承認中..." : "招待を承認する"}
                </button>
              </div>
            ))}
          </div>
          {inviteError && (
            <p className="mt-3 rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-400">
              {inviteError}
            </p>
          )}
        </ProfileSection>
      )}

      <ProfileSection
        title="お気に入りのお店"
        actionHref={favorites.length > 0 ? "/favorites" : undefined}
        actionLabel={favorites.length > 0 ? "すべて" : undefined}
      >
        {favoriteError && (
          <p className="mb-3 rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-400">
            {favoriteError}
          </p>
        )}

        <div id="favorite-shops" className="grid gap-4 sm:grid-cols-2">
          {favorites.length === 0 ? (
            <div className="col-span-full rounded-2xl border border-white/[0.07] bg-[#111118] p-8 text-center">
              <div className="flex justify-center">
                <HeartIcon size={40} color="#5a5668" className="block" />
              </div>
              <p className="mt-3 text-sm font-bold text-[#eeeaf4]">
                お気に入りのお店はまだありません
              </p>
              <p className="mt-2 text-sm text-[#9994a8]">
                お店ページのハートボタンから保存できます
              </p>
              <Link
                href="/home"
                className="mt-4 inline-block text-sm font-semibold text-[#ff3d00] hover:underline"
              >
                お店を探す →
              </Link>
            </div>
          ) : (
            favorites.map((item) => (
              <FavoriteShopCard
                key={item.id}
                shop={item.shop}
                live={liveShopIds.has(item.shop_id)}
                onRemove={() => handleRemoveFavorite(item.shop_id)}
                removing={removingFavoriteId === item.shop_id}
              />
            ))
          )}
        </div>
      </ProfileSection>

      <ProfileSection title="行くかも履歴">
        <div className="space-y-2">
          {interests.length === 0 ? (
            <p className="rounded-2xl border border-white/[0.07] bg-[#111118] p-5 text-sm text-[#9994a8]">
              まだ行くかもしたお店はありません
            </p>
          ) : (
            interests.map((item) => (
              <Link
                key={item.id}
                href={`/shop/${item.shop_id}`}
                className="block rounded-2xl border border-white/[0.07] bg-[#111118] p-4 transition hover:border-[#ff3d00]/30"
              >
                <div className="flex items-start justify-between gap-2">
                  <h3 className="font-bold">
                    {item.vibe_posts?.shops?.name ?? "お店"}
                  </h3>
                  <span className="shrink-0 text-[10px] text-[#5a5668]">
                    {formatPostedAt(item.created_at)}
                  </span>
                </div>
                <p className="mt-2 line-clamp-2 text-sm text-[#9994a8]">
                  {item.vibe_posts?.comment ?? "—"}
                </p>
              </Link>
            ))
          )}
        </div>
      </ProfileSection>

      <button
        type="button"
        onClick={handleLogout}
        disabled={loggingOut}
        className="w-full rounded-2xl border border-white/10 bg-[#0d0d12] py-3.5 text-sm font-bold text-[#9994a8] transition hover:border-[#ff3d00]/30 hover:text-[#ff3d00] disabled:opacity-60"
      >
        {loggingOut ? "ログアウト中..." : "ログアウト"}
      </button>
        </div>
      )}
      </MotionPanel>
      </div>
    </GuestLayout>
  );
}
