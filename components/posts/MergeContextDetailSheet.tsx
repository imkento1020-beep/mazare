"use client";

import PostComposeSheet from "@/components/guest-post/compose/PostComposeSheet";
import { MazaranaiIcon, MazaruIcon } from "@/components/icons/MazaruModeIcons";
import {
  buildMazaruDetailRows,
  type MergeDetailRow,
} from "@/lib/guest-post/mergeDetailContent";
import { labelForMergeAttitude } from "@/lib/profile/tonightSocialContext";
import type { PostMazaruSettings } from "@/lib/guest-post/mazaruSettings";
import type { TonightSocialContext } from "@/lib/profile/tonightSocialContext";

type MergeContextDetailSheetProps = {
  open: boolean;
  onClose: () => void;
  authorName: string;
  mazaru: Pick<PostMazaruSettings, "mode" | "details">;
  social: TonightSocialContext;
  partySize: number | null | undefined;
  /** 合流OKの投稿で、視聴者が連絡可能なとき */
  showContactButton?: boolean;
  contacted?: boolean;
  contactLoading?: boolean;
  onContact?: () => void;
};

function DetailBlock({
  title,
  description,
  children,
}: {
  title: string;
  description?: string | null;
  children?: React.ReactNode;
}) {
  return (
    <div className="rounded-xl border border-white/[0.08] bg-[#0d0d12] px-4 py-3.5">
      <p className="text-[11px] font-bold uppercase tracking-wide text-[#5a5668]">
        {title}
      </p>
      {children ? <div className="mt-2">{children}</div> : null}
      {description ? (
        <p className="mt-2 text-sm leading-relaxed text-[#9994a8]">
          {description}
        </p>
      ) : null}
    </div>
  );
}

function MazaruRows({ rows }: { rows: MergeDetailRow[] }) {
  if (rows.length === 0) {
    return (
      <p className="text-sm text-[#9994a8]">
        人数や雰囲気の細かい指定はありません。気になったらコメントや連絡で聞いてみましょう。
      </p>
    );
  }

  return (
    <dl className="space-y-2.5">
      {rows.map((row) => (
        <div key={row.label} className="flex gap-3 text-sm">
          <dt className="w-24 shrink-0 text-[#5a5668]">{row.label}</dt>
          <dd className="font-semibold text-[#eeeaf4]">{row.value}</dd>
        </div>
      ))}
    </dl>
  );
}

export default function MergeContextDetailSheet({
  open,
  onClose,
  authorName,
  mazaru,
  social,
  partySize,
  showContactButton = false,
  contacted = false,
  contactLoading = false,
  onContact,
}: MergeContextDetailSheetProps) {
  const mazaruRows =
    mazaru.mode === "mazaru" ? buildMazaruDetailRows(mazaru.details) : [];
  const mergeOpen =
    mazaru.mode === "mazaru" || social.mergeAttitude === "open";
  const showContactCta = mergeOpen && showContactButton;

  function handleContactClick() {
    onClose();
    onContact?.();
  }

  return (
    <PostComposeSheet
      open={open}
      title="今夜の気分"
      onClose={onClose}
    >
      {mazaru.mode === "mazaru" ? (
        <div className="flex items-center gap-2 rounded-xl border border-[#00e87a]/35 bg-[#00e87a]/10 px-4 py-3">
          <MazaruIcon size={22} className="text-[#00e87a]" />
          <p className="text-sm font-black text-[#00e87a]">合流OK</p>
        </div>
      ) : mazaru.mode === "mazaranai" ? (
        <div className="mt-4 flex items-center gap-2 rounded-xl border border-white/15 bg-white/[0.06] px-4 py-3">
          <MazaranaiIcon size={22} className="text-[#9994a8]" />
          <div>
            <p className="text-sm font-bold text-[#c4bfd6]">マザらない</p>
            <p className="text-[11px] text-[#9994a8]">今夜は投稿・記録のみ</p>
          </div>
        </div>
      ) : null}

      <div className="mt-4 space-y-3">
        {social.mergeAttitude ? (
          <DetailBlock title="合流OK">
            <p className="text-sm font-bold text-[#00e87a]">
              {labelForMergeAttitude(social.mergeAttitude)}
            </p>
          </DetailBlock>
        ) : null}

        {partySize != null && partySize >= 1 ? (
          <DetailBlock title="「誰と？」（投稿の同行人数）">
            <p className="text-sm font-bold text-[#eeeaf4]">{partySize}人</p>
          </DetailBlock>
        ) : null}

        {mazaru.mode === "mazaru" ? (
          <DetailBlock title="登録した合流の詳細">
            <MazaruRows rows={mazaruRows} />
          </DetailBlock>
        ) : null}

        {mergeOpen ? (
          <p className="text-xs leading-relaxed text-[#9994a8]">
            <span className="font-bold text-[#eeeaf4]">{authorName}</span>
            さんと合流したい場合、「連絡する」ボタンからメッセージを送れます。
            <span className="font-bold text-[#eeeaf4]">{authorName}</span>
            さんがあなたからのメッセージを承認した場合、連絡ができるようになります。
          </p>
        ) : null}

        {showContactCta ? (
          <button
            type="button"
            disabled={contactLoading || contacted}
            onClick={handleContactClick}
            className="mt-4 w-full rounded-[14px] bg-[#00e87a] py-3.5 text-sm font-black text-[#080810] transition active:scale-[0.99] disabled:opacity-50"
          >
            {contacted
              ? "連絡済み"
              : contactLoading
                ? "送信中…"
                : "連絡する"}
          </button>
        ) : null}
      </div>
    </PostComposeSheet>
  );
}