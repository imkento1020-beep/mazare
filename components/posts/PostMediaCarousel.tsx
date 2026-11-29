"use client";

import { useRef, useState } from "react";
import type { VibePost } from "@/lib/home/types";
import { resolvePostMedia } from "@/lib/guest-post/resolvePostMedia";
import { FeedGlassIcon } from "@/components/icons/FeedActionIcons";

function FeedPreviewVideo({
  src,
  className = "",
  objectFit = "cover",
  isActive = true,
}: {
  src: string;
  className?: string;
  objectFit?: "cover" | "contain";
  isActive?: boolean;
}) {
  const rootRef = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);

  return (
    <div ref={rootRef} className={`h-full w-full ${className}`.trim()}>
      <video
        ref={videoRef}
        src={src}
        className={
          objectFit === "contain"
            ? "pointer-events-none h-full w-full bg-black object-contain"
            : "pointer-events-none h-full w-full object-cover"
        }
        muted
        playsInline
        loop
        autoPlay={isActive}
        preload="metadata"
      />
    </div>
  );
}

type PostMediaCarouselProps = {
  post: VibePost;
  mediaFit?: "cover" | "contain";
  className?: string;
  /** ホームリール: アクティブスライドのみ動画再生 */
  isActive?: boolean;
};

/** 投稿内の写真・動画（横スワイプカルーセル）。投稿間の遷移とは別。 */
export default function PostMediaCarousel({
  post,
  mediaFit = "cover",
  className = "",
  isActive = true,
}: PostMediaCarouselProps) {
  const mediaClass =
    mediaFit === "contain"
      ? "pointer-events-none h-full w-full object-contain bg-[#080810]"
      : "pointer-events-none h-full w-full object-cover";
  const scrollRef = useRef<HTMLDivElement>(null);
  const [activeIndex, setActiveIndex] = useState(0);
  const { mode, videoUrl, images } = resolvePostMedia(post);

  const slideCount =
    mode === "mixed"
      ? (videoUrl ? 1 : 0) + images.length
      : mode === "video"
        ? 1
        : images.length;

  function handleScroll() {
    const el = scrollRef.current;
    if (!el || slideCount <= 1) return;
    const index = Math.round(el.scrollLeft / el.clientWidth);
    setActiveIndex(Math.min(index, slideCount - 1));
  }

  if (mode === "mixed" && videoUrl) {
    return (
      <div className={`absolute inset-0 ${className}`.trim()}>
        <div
          ref={scrollRef}
          onScroll={handleScroll}
          className="flex h-full snap-x snap-mandatory overflow-x-auto scroll-smooth [-ms-overflow-style:none] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
        >
          <div className="relative h-full w-full shrink-0 snap-center">
            <FeedPreviewVideo
              src={videoUrl}
              objectFit={mediaFit}
              isActive={isActive && activeIndex === 0}
            />
          </div>
          {images.map((src, index) => (
            <div
              key={`${src}-${index}`}
              className="relative h-full w-full shrink-0 snap-center"
            >
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={src} alt="" loading="lazy" className={mediaClass} />
            </div>
          ))}
        </div>
        {slideCount > 1 && (
          <div className="pointer-events-none absolute bottom-20 left-1/2 flex -translate-x-1/2 gap-1.5">
            {Array.from({ length: slideCount }).map((_, index) => (
              <span
                key={index}
                className={`h-1.5 rounded-full transition-all ${
                  index === activeIndex ? "w-4 bg-white" : "w-1.5 bg-white/40"
                }`}
              />
            ))}
          </div>
        )}
      </div>
    );
  }

  if (mode === "video" && videoUrl) {
    return (
      <div className={`absolute inset-0 ${className}`.trim()}>
        <FeedPreviewVideo src={videoUrl} objectFit={mediaFit} isActive={isActive} />
      </div>
    );
  }

  if (images.length > 1) {
    return (
      <div className={`absolute inset-0 ${className}`.trim()}>
        <div
          ref={scrollRef}
          onScroll={handleScroll}
          className="flex h-full snap-x snap-mandatory overflow-x-auto scroll-smooth [-ms-overflow-style:none] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
        >
          {images.map((src, index) => (
            <div
              key={`${src}-${index}`}
              className="relative h-full w-full shrink-0 snap-center"
            >
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={src} alt="" loading="lazy" className={mediaClass} />
            </div>
          ))}
        </div>
        <div className="pointer-events-none absolute bottom-20 left-1/2 flex -translate-x-1/2 gap-1.5">
          {images.map((_, index) => (
            <span
              key={index}
              className={`h-1.5 rounded-full transition-all ${
                index === activeIndex ? "w-4 bg-white" : "w-1.5 bg-white/40"
              }`}
            />
          ))}
        </div>
      </div>
    );
  }

  if (images[0]) {
    return (
      // eslint-disable-next-line @next/next/no-img-element
      <img
        src={images[0]}
        alt=""
        className={`absolute inset-0 ${mediaClass} ${className}`.trim()}
      />
    );
  }

  return (
    <div
      className={`absolute inset-0 flex items-center justify-center bg-gradient-to-br from-[#0d0d14] via-[#111118] to-[#1a0800] ${className}`.trim()}
    >
      <FeedGlassIcon size={56} color="rgba(255,61,0,0.45)" />
    </div>
  );
}