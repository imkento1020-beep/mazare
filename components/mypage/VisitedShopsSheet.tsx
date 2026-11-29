"use client";

import Link from "next/link";
import type { VisitedShopSummary } from "@/lib/profile/drinkLogStats";
import { formatPostedAt } from "@/lib/home/types";

type VisitedShopsSheetProps = {
  open: boolean;
  shops: VisitedShopSummary[];
  onClose: () => void;
};

export default function VisitedShopsSheet({
  open,
  shops,
  onClose,
}: VisitedShopsSheetProps) {
  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-[220] flex items-end justify-center bg-black/60 p-4 sm:items-center"
      role="dialog"
      aria-modal
      aria-labelledby="visited-shops-title"
    >
      <div className="max-h-[min(75dvh,560px)] w-full max-w-md overflow-hidden rounded-2xl border border-white/10 bg-[#111118]">
        <div className="flex items-center justify-between border-b border-white/[0.06] px-4 py-3">
          <h3 id="visited-shops-title" className="text-sm font-black text-[#eeeaf4]">
            行ったお店
          </h3>
          <button
            type="button"
            onClick={onClose}
            className="text-xs font-bold text-[#9994a8]"
          >
            閉じる
          </button>
        </div>
        <ul className="max-h-[calc(75dvh-52px)] space-y-2 overflow-y-auto p-4">
          {shops.length === 0 ? (
            <li className="text-sm text-[#9994a8]">まだ記録がありません</li>
          ) : (
            shops.map((shop) => (
              <li key={shop.shopId}>
                <Link
                  href={`/shop/${shop.shopId}`}
                  onClick={onClose}
                  className="flex items-center justify-between gap-3 rounded-xl border border-white/10 bg-[#0d0d12] px-3 py-2.5 transition hover:border-[#ff3d00]/30"
                >
                  <span className="min-w-0 flex-1 truncate text-sm font-bold text-[#eeeaf4]">
                    {shop.name}
                  </span>
                  <span className="shrink-0 text-[10px] font-bold text-[#5a5668]">
                    {shop.visitCount}回
                    {shop.lastVisitedAt
                      ? ` · ${formatPostedAt(shop.lastVisitedAt)}`
                      : null}
                  </span>
                </Link>
              </li>
            ))
          )}
        </ul>
      </div>
    </div>
  );
}