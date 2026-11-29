"use client";

import { useEffect, useState } from "react";
import {
  buddyStatusWith,
  requestDrinkBuddy,
  respondDrinkBuddy,
} from "@/lib/drinkBuddies/api";

type DrinkBuddyProfileActionProps = {
  viewerId: string | null;
  profileUserId: string;
  displayName: string;
};

export default function DrinkBuddyProfileAction({
  viewerId,
  profileUserId,
  displayName,
}: DrinkBuddyProfileActionProps) {
  const [status, setStatus] = useState<
    "loading" | "none" | "pending_out" | "pending_in" | "accepted"
  >("loading");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!viewerId || viewerId === profileUserId) {
      setStatus("none");
      return;
    }
    void buddyStatusWith(viewerId, profileUserId).then(
      ({ status: s, requestedBy, error: e }) => {
        if (e) setError(e);
        if (s === "accepted") setStatus("accepted");
        else if (s === "pending") {
          setStatus(requestedBy === viewerId ? "pending_out" : "pending_in");
        } else setStatus("none");
      },
    );
  }, [viewerId, profileUserId]);

  if (!viewerId || viewerId === profileUserId) return null;

  async function request() {
    setBusy(true);
    setError(null);
    const { error: err } = await requestDrinkBuddy(viewerId!, profileUserId);
    setBusy(false);
    if (err) setError(err);
    else setStatus("pending_out");
  }

  async function respond(accept: boolean) {
    setBusy(true);
    setError(null);
    const { error: err } = await respondDrinkBuddy(
      viewerId!,
      profileUserId,
      accept,
    );
    setBusy(false);
    if (err) setError(err);
    else setStatus(accept ? "accepted" : "none");
  }

  return (
    <div className="mt-3">
      {status === "accepted" ? (
        <p className="rounded-xl border border-[#00e87a]/40 bg-[#00e87a]/10 px-3 py-2 text-center text-xs font-bold text-[#00e87a]">
          飲み友
        </p>
      ) : status === "pending_out" ? (
        <p className="text-center text-xs font-bold text-[#9994a8]">
          飲み友申請を送信済み
        </p>
      ) : status === "pending_in" ? (
        <div className="flex gap-2">
          <button
            type="button"
            disabled={busy}
            onClick={() => void respond(true)}
            className="flex-1 rounded-xl bg-[#00e87a] py-2.5 text-xs font-black text-[#080810]"
          >
            飲み友に承認
          </button>
          <button
            type="button"
            disabled={busy}
            onClick={() => void respond(false)}
            className="flex-1 rounded-xl border border-white/15 py-2.5 text-xs font-bold text-[#9994a8]"
          >
            辞退
          </button>
        </div>
      ) : (
        <button
          type="button"
          disabled={busy || status === "loading"}
          onClick={() => void request()}
          className="w-full rounded-xl border border-white/15 bg-[#111118] py-2.5 text-xs font-bold text-[#eeeaf4]"
        >
          {displayName}さんを飲み友に追加
        </button>
      )}
      {error ? <p className="mt-2 text-xs text-red-400">{error}</p> : null}
    </div>
  );
}