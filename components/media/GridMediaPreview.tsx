"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import {
  buildGridPreviewImageCandidates,
  gridPreviewVideoFrameSource,
} from "@/lib/media/buildGridPreviewCandidates";
import { captureRemoteVideoPosterDataUrl } from "@/lib/media/captureRemoteVideoPoster";
import type { VibePost } from "@/lib/home/types";
import { FeedGlassIcon } from "@/components/icons/FeedActionIcons";

type GridMediaPreviewProps = {
  kind: "image" | "video";
  src: string;
  shopName?: string;
  className?: string;
  /** 店舗カバーなど追加フォールバック用 */
  post?: Pick<VibePost, "images" | "video_url" | "media_type" | "shops">;
};

/** グリッド用: サムネ／ポスター → 本体画像 → 店舗画像 → 動画フレーム */
export default function GridMediaPreview({
  kind,
  src,
  shopName,
  className = "h-full w-full object-cover",
  post,
}: GridMediaPreviewProps) {
  const candidates = useMemo(
    () =>
      buildGridPreviewImageCandidates({
        post: post ?? { images: [], video_url: null, media_type: null, shops: null },
        primary: { kind, src },
      }),
    [post, kind, src],
  );

  const videoFrameSrc = useMemo(
    () =>
      gridPreviewVideoFrameSource({
        post: post ?? { images: [], video_url: null, media_type: null },
        primary: { kind, src },
      }),
    [post, kind, src],
  );

  const [index, setIndex] = useState(0);
  const [videoPoster, setVideoPoster] = useState<string | null>(null);
  const [videoFrameFailed, setVideoFrameFailed] = useState(false);
  const [imageFailed, setImageFailed] = useState(false);

  const activeSrc = candidates[index] ?? null;

  useEffect(() => {
    setIndex(0);
    setVideoPoster(null);
    setVideoFrameFailed(false);
    setImageFailed(false);
  }, [candidates.join("|"), videoFrameSrc]);

  useEffect(() => {
    if (imageFailed || !videoFrameSrc || videoPoster || videoFrameFailed) return;
    let cancelled = false;
    void captureRemoteVideoPosterDataUrl(videoFrameSrc).then((dataUrl) => {
      if (cancelled) return;
      if (dataUrl) setVideoPoster(dataUrl);
      else setVideoFrameFailed(true);
    });
    return () => {
      cancelled = true;
    };
  }, [imageFailed, videoFrameSrc, videoPoster, videoFrameFailed]);

  const onError = useCallback(() => {
    if (index + 1 < candidates.length) {
      setIndex((i) => i + 1);
      return;
    }
    setImageFailed(true);
  }, [index, candidates.length]);

  const displaySrc = !imageFailed ? activeSrc : videoPoster;

  if (!displaySrc || (imageFailed && videoFrameFailed && !videoPoster)) {
    return (
      <div className="flex h-full flex-col items-center justify-center gap-2 bg-[#18181f] px-2 text-center">
        <FeedGlassIcon size={22} color="rgba(255,61,0,0.5)" />
        {shopName ? (
          <span className="line-clamp-3 text-[10px] font-bold leading-snug text-[#eeeaf4]">
            {shopName}
          </span>
        ) : null}
      </div>
    );
  }

  if (imageFailed && !videoPoster) {
    return (
      <div className="flex h-full items-center justify-center bg-[#18181f]">
        <div className="h-5 w-5 animate-spin rounded-full border-2 border-[#ff3d00]/30 border-t-[#ff3d00]" />
      </div>
    );
  }

  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img
      src={displaySrc}
      alt=""
      loading="lazy"
      decoding="async"
      className={className}
      onError={onError}
    />
  );
}