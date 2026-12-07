"use client";

import { useCallback, useEffect, useState } from "react";
import {
  fetchDrinkBuddies,
  respondDrinkBuddy,
} from "@/lib/drinkBuddies/api";
import type { DrinkBuddyLink } from "@/lib/drinkBuddies/types";
import Link from "next/link";
import { userFacingMessage } from "@/lib/errors/userFacing";

type DrinkBuddiesSectionProps = {
  userId: string;
};

export default function DrinkBuddiesSection({ userId }: DrinkBuddiesSectionProps) {
  const [buddies, setBuddies] = useState<DrinkBuddyLink[]>([]);
  const [incoming, setIncoming] = useState<DrinkBuddyLink[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const load = useCallback(async () => {
    const result = await fetchDrinkBuddies(userId);
    if (result.error) setError(userFacingMessage(result.error, "load"));
    setBuddies(result.buddies);
    setIncoming(result.incoming);
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  async function handleRespond(otherId: string, accept: boolean) {
    setBusyId(otherId);
  setError(null);
    const { error: err } = await respondDrinkBuddy(userId, otherId, accept);
    setBusyId(null);
    if (err) setError(err);
    else await load();
  }

  return (
    <section className="space-y-3 rounded-2xl border border-white/[0.07] bg-[#111118] p-4">
      <div>
        <h2 className="text-sm font-black text-[#eeeaf4]">飲み友</h2>
        <p className="mt-1 text-xs text-[#9994a8]">
          相互承認した相手だけに「飲み友だけ」投稿が届きます。
        </p>
      </div>

      {error ? (
        <p className="text-xs text-red-400">{error}</p>
      ) : null}

      {incoming.length > 0 ? (
        <div className="space-y-2">
          <p className="text-xs font-bold text-[#ff3d00]">
            届いた申請 {incoming.length}件
          </p>
          {incoming.map((row) => (
            <div
              key={`${row.user_a}-${row.user_b}`}
              className="rounded-xl border border-white/10 bg-[#0d0d12] p-3"
            >
              <Link
                href={`/user/${row.buddy_id}`}
                className="text-sm font-bold text-[#eeeaf4]"
              >
                {row.buddy_display_name ?? "ゲスト"}
              </Link>
              <div className="mt-2 flex gap-2">
                <button
                  type="button"
                  disabled={busyId === row.buddy_id}
                  onClick={() => void handleRespond(row.buddy_id, true)}
                  className="flex-1 rounded-lg bg-[#00e87a] py-2 text-xs font-bold text-[#080810]"
                >
                  承認
                </button>
                <button
                  type="button"
                  disabled={busyId === row.buddy_id}
                  onClick={() => void handleRespond(row.buddy_id, false)}
                  className="flex-1 rounded-lg border border-white/15 py-2 text-xs font-bold text-[#9994a8]"
                >
                  辞退
                </button>
              </div>
            </div>
          ))}
        </div>
      ) : null}

      {buddies.length === 0 ? (
        <p className="text-xs text-[#9994a8]">まだ飲み友はいません</p>
      ) : (
        <ul className="space-y-2">
          {buddies.map((row) => (
            <li key={`${row.user_a}-${row.user_b}`}>
              <Link
                href={`/user/${row.buddy_id}`}
                className="flex items-center justify-between rounded-xl border border-white/10 bg-[#0d0d12] px-3 py-2.5"
              >
                <span className="text-sm font-bold text-[#eeeaf4]">
                  {row.buddy_display_name ?? "ゲスト"}
                </span>
                <span className="text-[10px] font-bold text-[#00e87a]">飲み友</span>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}