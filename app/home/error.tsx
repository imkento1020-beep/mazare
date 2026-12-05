"use client";

import { useEffect } from "react";
import Link from "next/link";
import { markGuestOnboardingCompleted } from "@/lib/onboarding/guestOnboarding";

export default function HomeError({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <div className="flex min-h-dvh flex-col items-center justify-center bg-[#080810] px-6 text-center text-[#eeeaf4]">
      <p className="text-sm font-semibold text-[#ffaa00]">
        フィードを開けませんでした
      </p>
      <p className="mt-3 max-w-sm text-sm leading-relaxed text-[#9994a8]">
        読み込みに失敗しました。もう一度試すか、トップから開き直してください。
      </p>
      <div className="mt-8 flex flex-wrap items-center justify-center gap-3">
        <button
          type="button"
          onClick={() => {
            markGuestOnboardingCompleted();
            reset();
          }}
          className="rounded-lg bg-[#ff3d00] px-5 py-2.5 text-sm font-bold text-white"
        >
          もう一度試す
        </button>
        <Link
          href="/home"
          className="rounded-lg border border-white/15 bg-[#111118] px-5 py-2.5 text-sm font-bold"
          onClick={() => markGuestOnboardingCompleted()}
        >
          ホームを開き直す
        </Link>
        <Link
          href="/"
          className="text-sm font-semibold text-[#9994a8] hover:text-[#eeeaf4]"
        >
          トップへ戻る
        </Link>
      </div>
    </div>
  );
}