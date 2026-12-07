"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { supabase } from "@/lib/supabase";
import { fetchBrowseVibePostsBundleCached } from "@/lib/home/api";
import type { VibePost } from "@/lib/home/types";
import {
  cancelInterest,
  fetchTonightInterests,
  updateInterestNote,
} from "@/lib/mypage/api";
import type { TodayInterestRow } from "@/lib/home/types";
import GuestLayout from "@/components/layout/GuestLayout";
import LoadingScreen from "@/components/layout/LoadingScreen";
import TonightInterestCard from "@/components/interests/TonightInterestCard";
import TonightInterestsShareButton from "@/components/interests/TonightInterestsShareButton";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import { useAuthPrompt } from "@/components/auth/AuthPromptProvider";
import { isCurrentlyInTonightInterestHours } from "@/lib/home/dates";
import { FeedPeopleIcon } from "@/components/icons/FeedActionIcons";
import { userFacingMessage } from "@/lib/errors/userFacing";

export default function TonightPage() {
  const { openFormalRegistrationPrompt } = useAuthPrompt();
  const { user: authUser, ready: authReady, isAnonymous } = useAnonymousAuth();
  const [items, setItems] = useState<TodayInterestRow[]>([]);
  const [sidebarPosts, setSidebarPosts] = useState<VibePost[]>([]);
  const [loading, setLoading] = useState(true);
  const [cancelingId, setCancelingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [userId, setUserId] = useState<string | null>(null);
  const inTonightHours = isCurrentlyInTonightInterestHours();

  useEffect(() => {
    async function load() {
      const {
        data: { session },
      } = await supabase.auth.getSession();

      const user = session?.user ?? authUser;
      if (!user) {
        setLoading(false);
        return;
      }

      if (authReady && isAnonymous) {
        openFormalRegistrationPrompt({
          title: "行くかも履歴を見る",
          description:
            "「行くかも」したお店の履歴を確認・保存するには正式登録（Google またはメール）が必要です。",
          returnPath: "/tonight",
        });
        setLoading(false);
        return;
      }

      setUserId(user.id);

      const [interestsResult, browseResult] = await Promise.all([
        fetchTonightInterests(user.id),
        fetchBrowseVibePostsBundleCached(),
      ]);

      if (interestsResult.error) setError(userFacingMessage(interestsResult.error, "load"));

      setItems(interestsResult.data);
      setSidebarPosts(browseResult.data?.posts ?? []);
      setLoading(false);
    }

    load();
  }, [authReady, authUser, isAnonymous, openFormalRegistrationPrompt]);

  async function handleCancel(interestId: string) {
    const {
      data: { session },
    } = await supabase.auth.getSession();

    if (!session?.user) return;

    setCancelingId(interestId);
    setError(null);

    const { error: cancelError } = await cancelInterest(
      interestId,
      session.user.id,
    );

    setCancelingId(null);

    if (cancelError) {
      setError(cancelError);
      return;
    }

    setItems((prev) => prev.filter((item) => item.id !== interestId));
  }

  async function handleNoteSave(interestId: string, note: string | null) {
    if (!userId) return "ログインが必要です";

    const { error: saveError } = await updateInterestNote(
      interestId,
      userId,
      note,
    );

    if (saveError) return saveError;

    setItems((prev) =>
      prev.map((item) =>
        item.id === interestId
          ? { ...item, note: note?.trim() || null }
          : item,
      ),
    );

    return null;
  }

  if (loading) return <LoadingScreen />;

  return (
    <GuestLayout
      mobileTitle="行くかも"
      menuOnly
      showFilters={false}
      showRightSidebar
      showMobileSearch={false}
      posts={sidebarPosts}
      filteredCount={sidebarPosts.length}
    >
      <div className="md:max-w-3xl">
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <h1 className="text-xl font-black">今夜の行くかも</h1>
            <p className="mt-1 text-sm text-[#9994a8]">
              17:00〜翌5:00に「行くかも」したお店のリスト
            </p>
          </div>
          {items.length > 0 && <TonightInterestsShareButton items={items} />}
        </div>

        {!inTonightHours && (
          <p className="mt-3 rounded-xl border border-[#ffaa00]/20 bg-[#ffaa00]/10 px-4 py-3 text-xs text-[#ffaa00]">
            今は追加時間外です（17:00〜翌5:00）。下のリストは前夜分です。
          </p>
        )}

        {error && (
          <p className="mt-4 rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-400">
            {error}
          </p>
        )}

        <div className="mt-6 space-y-3">
          {items.length === 0 ? (
            <div className="rounded-2xl border border-white/7 bg-[#111118] p-8 text-center">
              <FeedPeopleIcon size={48} color="#5a5668" />
              <p className="mt-4 text-sm font-bold text-[#eeeaf4]">
                今夜の行くかもはまだありません
              </p>
              <p className="mt-2 text-sm text-[#9994a8]">
                気になるお店の投稿から「行くかも」を押すと、ここに追加されます
              </p>
              <Link
                href="/home"
                className="mt-5 inline-block rounded-[13px] bg-[#ff3d00] px-5 py-2.5 text-sm font-bold text-white transition hover:bg-[#e63600]"
              >
                お店を探す
              </Link>
            </div>
          ) : (
            items.map((item) => (
              <TonightInterestCard
                key={item.id}
                item={item}
                onCancel={handleCancel}
                onNoteSave={handleNoteSave}
                canceling={cancelingId === item.id}
                showMemo
              />
            ))
          )}
        </div>
      </div>
    </GuestLayout>
  );
}
