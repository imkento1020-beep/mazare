"use client";

import { useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { supabase } from "@/lib/supabase";
import PostComposeSheet from "@/components/guest-post/compose/PostComposeSheet";
import { blockUser } from "@/lib/safety/userBlocks";
import { userFacingMessage } from "@/lib/errors/userFacing";

const REASONS: { id: string; label: string }[] = [
  { id: "harassment", label: "嫌がらせ・いじめ" },
  { id: "sexual", label: "性的な内容" },
  { id: "spam", label: "スパム" },
  { id: "violence", label: "暴力・危険" },
  { id: "minor", label: "未成年に関する懸念" },
  { id: "other", label: "その他" },
];

function EllipsisHorizontalIcon() {
  return (
    <svg
      width="16"
      height="16"
      viewBox="0 0 24 24"
      fill="currentColor"
      aria-hidden
    >
      <circle cx="5" cy="12" r="1.6" />
      <circle cx="12" cy="12" r="1.6" />
      <circle cx="19" cy="12" r="1.6" />
    </svg>
  );
}

type SafetyActionMenuProps = {
  targetUserId: string;
  targetPostId?: string;
  userLabel?: string;
  className?: string;
  /** 動画・写真オーバーレイ上（フィードカード／リール） */
  onMedia?: boolean;
};

export default function SafetyActionMenu({
  targetUserId,
  targetPostId,
  userLabel = "このユーザー",
  className = "",
  onMedia = true,
}: SafetyActionMenuProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  const [viewerId, setViewerId] = useState<string | null>(null);
  const [menuOpen, setMenuOpen] = useState(false);
  const [reportOpen, setReportOpen] = useState(false);
  const [reason, setReason] = useState(REASONS[0].id);
  const [submitting, setSubmitting] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const [portalReady, setPortalReady] = useState(false);

  useEffect(() => {
    setPortalReady(true);
  }, []);

  useEffect(() => {
    void supabase.auth.getSession().then(({ data: { session } }) => {
      setViewerId(session?.user?.id ?? null);
    });
  }, []);

  useEffect(() => {
    if (!menuOpen) return;
    function onPointerDown(e: MouseEvent | TouchEvent) {
      const el = rootRef.current;
      if (!el || (e.target instanceof Node && el.contains(e.target))) return;
      setMenuOpen(false);
    }
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("touchstart", onPointerDown);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("touchstart", onPointerDown);
    };
  }, [menuOpen]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 2800);
    return () => clearTimeout(t);
  }, [toast]);

  if (!viewerId || viewerId === targetUserId) {
    return null;
  }

  const triggerClass = onMedia
    ? "text-white/45 hover:text-white/80 active:bg-black/30"
    : "text-[#9994a8] hover:text-[#eeeaf4] hover:bg-[#111118]";

  async function submitReport() {
    setSubmitting(true);
    try {
      const {
        data: { session },
      } = await supabase.auth.getSession();
      if (!session?.access_token) {
        setToast("ログインが必要です");
        return;
      }

      const res = await fetch("/api/reports", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${session.access_token}`,
        },
        body: JSON.stringify({
          targetType: targetPostId ? "post" : "user",
          targetId: targetPostId ?? targetUserId,
          reason,
        }),
      });

      if (!res.ok) {
        const json = (await res.json().catch(() => ({}))) as { error?: string };
        setToast(
          json.error
            ? userFacingMessage(json.error, "send")
            : "送信に失敗しました",
        );
        return;
      }

      setReportOpen(false);
      setToast("通報を受け付けました");
    } finally {
      setSubmitting(false);
    }
  }

  async function handleBlock() {
    setMenuOpen(false);
    const { error } = await blockUser(viewerId!, targetUserId);
    if (error) {
      setToast(userFacingMessage(error, "send"));
      return;
    }
    setToast(`${userLabel}をブロックしました`);
  }

  const toastNode =
    toast && portalReady ? (
      <div
        className="pointer-events-none fixed bottom-[max(5.5rem,env(safe-area-inset-bottom)+4.5rem)] left-1/2 z-[210] max-w-[min(90vw,18rem)] -translate-x-1/2 rounded-[14px] border border-white/10 bg-[#111118] px-4 py-2.5 text-center text-xs font-medium text-[#eeeaf4] shadow-[0_12px_40px_rgba(0,0,0,0.55)]"
        role="status"
      >
        {toast}
      </div>
    ) : null;

  return (
    <>
      <div ref={rootRef} className={`relative ${className}`}>
        <button
          type="button"
          onClick={(e) => {
            e.stopPropagation();
            setMenuOpen((v) => !v);
          }}
          className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full transition ${triggerClass}`}
          aria-label="その他の操作"
          aria-expanded={menuOpen}
        >
          <EllipsisHorizontalIcon />
        </button>

        {menuOpen ? (
          <div
            role="menu"
            className="absolute right-0 top-[calc(100%+6px)] z-30 w-44 overflow-hidden rounded-[14px] border border-white/10 bg-[#111118] py-1 shadow-[0_12px_40px_rgba(0,0,0,0.55)]"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              role="menuitem"
              className="block w-full px-4 py-2.5 text-left text-xs font-semibold text-[#eeeaf4] transition hover:bg-[#18181f]"
              onClick={() => {
                setMenuOpen(false);
                setReportOpen(true);
              }}
            >
              通報する
            </button>
            <button
              type="button"
              role="menuitem"
              className="block w-full px-4 py-2.5 text-left text-xs font-semibold text-[#eeeaf4] transition hover:bg-[#18181f]"
              onClick={() => void handleBlock()}
            >
              ブロック
            </button>
          </div>
        ) : null}
      </div>

      {toastNode ? createPortal(toastNode, document.body) : null}

      <PostComposeSheet
        open={reportOpen}
        title="通報する"
        onClose={() => setReportOpen(false)}
      >
        <p className="text-xs text-[#9994a8]">理由を選択してください。</p>
        <div className="mt-3 space-y-2">
          {REASONS.map((r) => (
            <button
              key={r.id}
              type="button"
              onClick={() => setReason(r.id)}
              className={`block w-full rounded-xl border px-3 py-2.5 text-left text-xs font-bold transition ${
                reason === r.id
                  ? "border-[#ff3d00]/50 bg-[#ff3d00]/10 text-[#ff3d00]"
                  : "border-white/10 bg-transparent text-[#eeeaf4] hover:border-white/15"
              }`}
            >
              {r.label}
            </button>
          ))}
        </div>
        <button
          type="button"
          disabled={submitting}
          onClick={() => void submitReport()}
          className="mt-4 w-full rounded-[14px] bg-[#ff3d00] py-3 text-sm font-black text-white disabled:opacity-50"
        >
          {submitting ? "送信中…" : "通報を送る"}
        </button>
      </PostComposeSheet>
    </>
  );
}