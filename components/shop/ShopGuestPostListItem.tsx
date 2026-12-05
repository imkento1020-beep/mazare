"use client";

import { formatRelativePostedAt } from "@/lib/home/formatRelativePostedAt";
import type { VibePost } from "@/lib/home/types";
import { resolvePostMedia } from "@/lib/guest-post/resolvePostMedia";
import GridMediaPreview from "@/components/media/GridMediaPreview";
import { FeedGlassIcon } from "@/components/icons/FeedActionIcons";
import { formatGuestPostBodyForDisplay } from "@/lib/guest-post/composeBody";

type ShopGuestPostListItemProps = {
  post: VibePost;
  shopName: string;
  onSelect: () => void;
};

function listThumbMedia(post: VibePost) {
  const { images, videoUrl, mode } = resolvePostMedia(post);
  if (images[0]) return { kind: "image" as const, url: images[0] };
  if (videoUrl && (mode === "video" || mode === "mixed")) {
    return { kind: "video" as const, url: videoUrl };
  }
  return null;
}

export default function ShopGuestPostListItem({
  post,
  shopName,
  onSelect,
}: ShopGuestPostListItemProps) {
  const media = listThumbMedia(post);
  const name = post.author_display_name?.trim() || "ゲスト";
  const body = formatGuestPostBodyForDisplay(post.comment, post.hashtags);
  const when = post.posted_at
    ? formatRelativePostedAt(post.posted_at)
    : null;

  return (
    <button
      type="button"
      onClick={onSelect}
      className="flex w-full gap-3 rounded-[14px] border border-white/[0.07] bg-[#111118] p-3 text-left transition hover:border-[#ff3d00]/25"
    >
      <div className="relative h-[80px] w-[64px] shrink-0 overflow-hidden rounded-[10px] bg-[#18181f]">
        {media ? (
          <GridMediaPreview
            kind={media.kind}
            src={media.url}
            shopName={shopName}
            post={post}
            className="h-full w-full object-cover"
          />
        ) : (
          <div className="flex h-full flex-col items-center justify-center gap-1 px-1">
            <FeedGlassIcon size={20} color="rgba(255,61,0,0.5)" />
            <span className="line-clamp-2 text-center text-[9px] font-bold text-[#9994a8]">
              {shopName}
            </span>
          </div>
        )}
        {media?.kind === "video" ? (
          <span className="pointer-events-none absolute bottom-1 right-1 rounded-full bg-black/60 px-1.5 py-0.5 text-[8px] font-bold text-white">
            ▶
          </span>
        ) : null}
      </div>
      <div className="min-w-0 flex-1 space-y-1">
        <div className="flex items-baseline justify-between gap-2">
          <span className="truncate text-sm font-bold text-[#eeeaf4]">{name}</span>
          {when ? (
            <span className="shrink-0 text-[10px] text-[#5a5668]">{when}</span>
          ) : null}
        </div>
        <p className="line-clamp-2 text-xs leading-relaxed text-[#9994a8]">
          {body}
        </p>
        <span className="text-[10px] font-bold text-[#ff3d00]">
          タップで投稿を表示
        </span>
      </div>
    </button>
  );
}