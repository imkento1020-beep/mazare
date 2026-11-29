"use client";

import { useState } from "react";
import type {
  DrinkLogLifetimeStats,
  VisitedShopSummary,
} from "@/lib/profile/drinkLogStats";
import VisitedShopsSheet from "@/components/mypage/VisitedShopsSheet";

type DrinkLogStatsCardProps = {
  lifetime: DrinkLogLifetimeStats;
  visitedShops: VisitedShopSummary[];
};

function StatCell({
  label,
  value,
  onClick,
}: {
  label: string;
  value: string | number;
  onClick?: () => void;
}) {
  const inner = (
    <>
      <p className="text-lg font-black tabular-nums text-[#eeeaf4]">{value}</p>
      <p className="mt-0.5 text-[10px] font-semibold text-[#5a5668]">{label}</p>
    </>
  );

  if (onClick) {
    return (
      <button
        type="button"
        onClick={onClick}
        className="text-center transition hover:opacity-90"
      >
        {inner}
      </button>
    );
  }

  return <div className="text-center">{inner}</div>;
}

export default function DrinkLogStatsCard({
  lifetime,
  visitedShops,
}: DrinkLogStatsCardProps) {
  const [shopsOpen, setShopsOpen] = useState(false);

  return (
    <>
      <section className="rounded-2xl border border-white/[0.07] bg-[#111118] p-4">
        <button
          type="button"
          className="flex w-full items-center justify-between gap-2 text-left"
          onClick={() => setShopsOpen(true)}
          aria-label="行ったお店一覧を見る"
        >
          <h2 className="text-sm font-black text-[#eeeaf4]">あなたの飲みログ</h2>
          <span className="text-[11px] font-bold text-[#ff3d00]">
            {lifetime.activeDays}日外出
          </span>
        </button>
        <div className="mt-4 grid grid-cols-3 gap-3 border-b border-white/[0.06] pb-4">
          <StatCell label="累計投稿" value={lifetime.totalPosts} />
          <StatCell
            label="訪問店"
            value={lifetime.uniqueShopCount}
            onClick={() => setShopsOpen(true)}
          />
          <StatCell label="投稿日数" value={lifetime.activeDays} />
        </div>
        <dl className="mt-3 text-sm">
          <div className="rounded-xl bg-[#0d0d12] px-3 py-2.5">
            <dt className="text-[10px] font-bold uppercase tracking-wide text-[#5a5668]">
              よく行くエリア
            </dt>
            <dd className="mt-0.5 font-bold text-[#eeeaf4]">
              {lifetime.topArea ?? "—"}
            </dd>
          </div>
        </dl>
      </section>

      <VisitedShopsSheet
        open={shopsOpen}
        shops={visitedShops}
        onClose={() => setShopsOpen(false)}
      />
    </>
  );
}