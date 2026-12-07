"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { usePathname } from "next/navigation";
import { supabase } from "@/lib/supabase";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import LoginRequiredPanel from "@/components/auth/LoginRequiredPanel";
import {
  fetchCommentsForPost,
  insertComment,
} from "@/lib/comments/api";
import type { VibePostComment } from "@/lib/comments/types";
import { formatPostedAt } from "@/lib/home/types";
import { FeedCommentIcon } from "@/components/icons/FeedActionIcons";
import { CloseIcon } from "@/components/icons/MazareIcons";
import { userFacingMessage } from "@/lib/errors/userFacing";

type VibePostCommentSheetProps = {
  vibePostId: string;
  open: boolean;
  onClose: () => void;
  onCountChange?: (count: number) => void;
};

function authorInitial(name: string) {
  return (name.trim().charAt(0) || "ゲ").toUpperCase();
}

function CommentAvatar({
  name,
  imageUrl,
  sizeClass,
}: {
  name: string;
  imageUrl: string | null;
  sizeClass: string;
}) {
  if (imageUrl) {
    return (
      // eslint-disable-next-line @next/next/no-img-element
      <img
        src={imageUrl}
        alt=""
        className={`${sizeClass} shrink-0 rounded-full object-cover`}
      />
    );
  }

  return (
    <span
      className={`${sizeClass} flex shrink-0 items-center justify-center rounded-full bg-[#ff3d00] text-[10px] font-extrabold text-white`}
    >
      {authorInitial(name)}
    </span>
  );
}

export default function VibePostCommentSheet({
  vibePostId,
  open,
  onClose,
  onCountChange,
}: VibePostCommentSheetProps) {
  const pathname = usePathname();
  const { user, ready: authReady } = useAnonymousAuth();
  const [comments, setComments] = useState<VibePostComment[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [draft, setDraft] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [viewerName, setViewerName] = useState("ゲスト");
  const listEndRef = useRef<HTMLDivElement>(null);
  const listRef = useRef<HTMLDivElement>(null);
  const onCountChangeRef = useRef(onCountChange);
  const [portalReady, setPortalReady] = useState(false);

  useEffect(() => {
    setPortalReady(true);
  }, []);

  useEffect(() => {
    onCountChangeRef.current = onCountChange;
  }, [onCountChange]);

  const publishCount = useCallback((count: number) => {
    onCountChangeRef.current?.(count);
  }, []);

  const mergeComments = useCallback(
    (next: VibePostComment[]) => {
      setComments(next);
      publishCount(next.length);
    },
    [publishCount],
  );

  const scrollToBottom = useCallback(() => {
    requestAnimationFrame(() => {
      listEndRef.current?.scrollIntoView({ behavior: "smooth" });
    });
  }, []);

  useEffect(() => {
    if (!open) {
      setComments([]);
      setLoading(false);
      setError(null);
      setDraft("");
      return;
    }

    let cancelled = false;

    async function load() {
      setLoading(true);
      setError(null);
      const result = await fetchCommentsForPost(vibePostId);
      if (cancelled) return;
      if (result.error) setError(userFacingMessage(result.error, "load"));
      mergeComments(result.data);
      setLoading(false);
      scrollToBottom();
    }

    void load();

    const channel = supabase
      .channel(`comments-${vibePostId}-${Math.random().toString(36).slice(2)}`)
      .on(
        "postgres_changes",
        {
          event: "INSERT",
          schema: "public",
          table: "comments",
          filter: `vibe_post_id=eq.${vibePostId}`,
        },
        () => {
          void fetchCommentsForPost(vibePostId).then((result) => {
            if (cancelled || result.error) return;
            mergeComments(result.data);
            scrollToBottom();
          });
        },
      )
      .subscribe();

    return () => {
      cancelled = true;
      void supabase.removeChannel(channel);
    };
  }, [open, vibePostId, mergeComments, scrollToBottom]);

  useEffect(() => {
    if (!open || !authReady) return;

    async function resolveViewer() {
      if (!isRegisteredUser(user)) return;

      const { data } = await supabase
        .from("profiles")
        .select("display_name")
        .eq("id", user!.id)
        .maybeSingle();

      const name =
        typeof data?.display_name === "string" && data.display_name.trim()
          ? data.display_name.trim()
          : "ゲスト";
      setViewerName(name);
    }

    void resolveViewer();
  }, [open, authReady, user]);

  useEffect(() => {
    if (!open) return;
    const prev = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.body.style.overflow = prev;
    };
  }, [open]);

  async function handleSubmit() {
    if (!draft.trim() || submitting) return;

    setSubmitting(true);
    setError(null);

    if (!isRegisteredUser(user)) {
      setSubmitting(false);
      return;
    }

    const result = await insertComment({
      vibePostId,
      userId: user.id,
      content: draft,
    });

    setSubmitting(false);

    if (result.error) {
      setError(userFacingMessage(result.error, "load"));
      return;
    }

    setDraft("");
    if (result.data) {
      setComments((prev) => {
        if (prev.some((c) => c.id === result.data!.id)) return prev;
        const next = [...prev, result.data!];
        publishCount(next.length);
        return next;
      });
      scrollToBottom();
    }
  }

  if (!open || !portalReady) return null;

  const returnPath = pathname || "/home";
  const canComment = isRegisteredUser(user);

  return createPortal(
    <div className="fixed inset-0 z-[120] flex flex-col justify-end">
      <button
        type="button"
        className="absolute inset-0 bg-black/60"
        aria-label="閉じる"
        onClick={onClose}
      />

      <div
        className="relative flex h-[70vh] w-full flex-col rounded-t-[16px] bg-[#111118] shadow-[0_-8px_40px_rgba(0,0,0,0.5)] transition-transform duration-300 ease-out animate-[sheet-up_0.3s_ease-out]"
        role="dialog"
        aria-modal="true"
        aria-labelledby="comment-sheet-title"
      >
        <header className="flex shrink-0 items-center justify-between border-b border-white/[0.07] px-4 py-3">
          <h2
            id="comment-sheet-title"
            className="flex items-center gap-2 text-sm font-bold text-[#eeeaf4]"
          >
            <FeedCommentIcon size={18} color="#eeeaf4" />
            コメント
          </h2>
          <button
            type="button"
            onClick={onClose}
            className="flex h-8 w-8 items-center justify-center rounded-full text-[#9994a8] transition hover:bg-white/10 hover:text-[#eeeaf4]"
            aria-label="閉じる"
          >
            <CloseIcon size={18} color="currentColor" />
          </button>
        </header>

        <div
          ref={listRef}
          className="min-h-0 flex-1 overflow-y-auto px-4 py-4"
        >
          {loading && (
            <p className="text-center text-sm text-[#9994a8]">読み込み中…</p>
          )}

          {!loading && comments.length === 0 && (
            <p className="py-12 text-center text-sm text-[#9994a8]">
              まだコメントがありません。最初のコメントを書いてみよう！
            </p>
          )}

          <ul className="space-y-4">
            {comments.map((item) => (
              <li key={item.id} className="flex gap-3">
                <CommentAvatar
                  name={item.author_display_name}
                  imageUrl={item.author_profile_image}
                  sizeClass="h-7 w-7"
                />
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-baseline gap-2">
                    <span className="text-xs font-semibold text-[#eeeaf4]">
                      {item.author_display_name}
                    </span>
                    <span className="text-[10px] text-[#9994a8]">
                      {formatPostedAt(item.created_at)}
                    </span>
                  </div>
                  <p className="mt-1 text-[13px] leading-normal text-[#eeeaf4]">
                    {item.content}
                  </p>
                </div>
              </li>
            ))}
          </ul>
          <div ref={listEndRef} />
        </div>

        {error && (
          <p className="shrink-0 px-4 pb-2 text-xs text-red-400">{error}</p>
        )}

        <footer className="shrink-0 border-t border-white/[0.07] px-4 py-3 pb-[max(0.75rem,env(safe-area-inset-bottom))]">
          {!canComment && authReady ? (
            <LoginRequiredPanel
              compact
              returnPath={returnPath}
              title="コメントするにはログイン"
              description="投稿へのコメントを書く・読むにはアカウントが必要です。"
              className="border-0 bg-[#18181f] py-5"
            />
          ) : (
            <div className="flex items-center gap-2">
              <CommentAvatar
                name={viewerName}
                imageUrl={null}
                sizeClass="h-6 w-6"
              />
              <input
                type="text"
                value={draft}
                onChange={(e) => setDraft(e.target.value.slice(0, 140))}
                placeholder="コメントを書く..."
                maxLength={140}
                disabled={!canComment || submitting}
                className="min-w-0 flex-1 rounded-[20px] border border-white/[0.12] bg-[#18181f] px-4 py-2.5 text-sm text-[#eeeaf4] outline-none placeholder:text-[#5a5668] focus:border-[#ff3d00]/40"
                onKeyDown={(e) => {
                  if (e.key === "Enter" && !e.nativeEvent.isComposing) {
                    e.preventDefault();
                    void handleSubmit();
                  }
                }}
              />
              <button
                type="button"
                disabled={!draft.trim() || submitting || !canComment}
                onClick={() => void handleSubmit()}
                className={`shrink-0 rounded-full px-4 py-2 text-xs font-bold transition ${
                  draft.trim()
                    ? "bg-[#ff3d00] text-white"
                    : "bg-[#18181f] text-[#5a5668]"
                } disabled:opacity-60`}
              >
                送信
              </button>
            </div>
          )}
        </footer>
      </div>
    </div>,
    document.body,
  );
}
