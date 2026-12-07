"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import PostComposeSheet from "@/components/guest-post/compose/PostComposeSheet";
import { supabase } from "@/lib/supabase";
import { userFacingMessage } from "@/lib/errors/userFacing";

export default function DeleteAccountSection() {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleDelete() {
    setSubmitting(true);
    setError(null);

    try {
      const {
        data: { session },
      } = await supabase.auth.getSession();
      if (!session?.access_token) {
        setError("ログインが必要です");
        return;
      }

      const res = await fetch("/api/account/delete", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${session.access_token}`,
        },
        body: JSON.stringify({ confirm: true }),
      });

      const json = (await res.json().catch(() => ({}))) as { error?: string };

      if (!res.ok) {
        setError(
          json.error
            ? userFacingMessage(json.error, "delete")
            : "削除に失敗しました",
        );
        return;
      }

      await supabase.auth.signOut();
      setOpen(false);
      router.replace("/login");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <>
      <div className="border-t border-white/[0.06] pt-8">
        <button
          type="button"
          onClick={() => {
            setError(null);
            setOpen(true);
          }}
          className="text-xs font-medium text-[#5a5668] transition hover:text-[#9994a8]"
        >
          アカウントを削除
        </button>
      </div>

      <PostComposeSheet
        open={open}
        title="アカウントを削除"
        onClose={() => !submitting && setOpen(false)}
      >
        <p className="text-xs leading-relaxed text-[#9994a8]">
          プロフィール・投稿・メッセージなど、あなたのアカウントに紐づくデータは削除されます。この操作は取り消せません。
        </p>
        {error ? (
          <p className="mt-3 rounded-lg border border-red-500/30 bg-red-500/10 px-3 py-2 text-xs text-red-400">
            {error}
          </p>
        ) : null}
        <button
          type="button"
          disabled={submitting}
          onClick={() => void handleDelete()}
          className="mt-4 w-full rounded-[14px] border border-red-500/40 bg-red-500/10 py-3 text-sm font-bold text-red-400 disabled:opacity-50"
        >
          {submitting ? "削除中…" : "削除する"}
        </button>
        <button
          type="button"
          disabled={submitting}
          onClick={() => setOpen(false)}
          className="mt-2 w-full rounded-[14px] border border-white/10 py-3 text-sm font-semibold text-[#eeeaf4] disabled:opacity-50"
        >
          キャンセル
        </button>
      </PostComposeSheet>
    </>
  );
}