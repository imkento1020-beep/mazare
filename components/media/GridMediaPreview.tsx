"use client";

import { useCallback, useState } from "react";
import {
  deriveImageThumbUrl,
  deriveVideoPosterUrl,
} from "@/lib/media/storageMediaUrls";
import { FeedGlassIcon } from "@/components/icons/FeedActionIcons";

type GridMediaPreviewProps = {
  kind: "image" | "video";
  src: string;
  shopName?: string;
  className?: string;
};

/** グリッド用: サムネ／ポスター優先、無ければ従来 URL にフォールバック */
export default function GridMediaPreview({
  kind,
  src,
  shopName,
  className = "h-full w-full object-cover",
}: GridMediaPreviewProps) {
  const preview =
    kind === "video" ? deriveVideoPosterUrl(src) : deriveImageThumbUrl(src);
  const [activeSrc, setActiveSrc] = useState(preview);
  const [failed, setFailed] = useState(false);

  const onError = useCallback(() => {
    if (activeSrc !== src) {
      setActiveSrc(src);
      return;
    }
    setFailed(true);
  }, [activeSrc, src]);

  if (failed) {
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

  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img
      src={activeSrc}
      alt=""
      loading="lazy"
      decoding="async"
      className={className}
      onError={onError}
    />
  );
}