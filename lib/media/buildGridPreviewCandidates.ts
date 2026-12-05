import type { VibePost } from "@/lib/home/types";
import { getShopCoverImages } from "@/lib/home/types";
import { resolvePostMedia } from "@/lib/guest-post/resolvePostMedia";
import { deriveImageThumbUrl, deriveVideoPosterUrl } from "@/lib/media/storageMediaUrls";

function isHttpUrl(src: string) {
  const t = src.trim();
  return t.startsWith("http://") || t.startsWith("https://");
}

function pushUnique(list: string[], seen: Set<string>, raw: string | null | undefined) {
  const t = (raw ?? "").trim();
  if (!t || !isHttpUrl(t) || seen.has(t)) return;
  seen.add(t);
  list.push(t);
}

export function buildGridPreviewImageCandidates(input: {
  post: Pick<VibePost, "images" | "video_url" | "media_type" | "shops">;
  primary?: { kind: "image" | "video"; src: string } | null;
}): string[] {
  const { post, primary } = input;
  const out: string[] = [];
  const seen = new Set<string>();

  const { images, videoUrl, mode } = resolvePostMedia(post);
  const rawImages = (post.images ?? []).filter(isHttpUrl);

  if (primary?.src) {
    if (primary.kind === "video") {
      pushUnique(out, seen, deriveVideoPosterUrl(primary.src));
    } else {
      pushUnique(out, seen, deriveImageThumbUrl(primary.src));
      pushUnique(out, seen, primary.src);
    }
  }

  const imageList = images.length > 0 ? images : rawImages;
  for (const img of imageList) {
    pushUnique(out, seen, deriveImageThumbUrl(img));
    pushUnique(out, seen, img);
  }

  if (videoUrl && (mode === "video" || mode === "mixed" || !primary)) {
    pushUnique(out, seen, deriveVideoPosterUrl(videoUrl));
  }

  if (post.shops) {
    for (const cover of getShopCoverImages(post.shops)) {
      pushUnique(out, seen, cover);
    }
    pushUnique(out, seen, post.shops.cached_photo_url);
  }

  return out;
}

export function gridPreviewVideoFrameSource(input: {
  post: Pick<VibePost, "images" | "video_url" | "media_type">;
  primary?: { kind: "image" | "video"; src: string } | null;
}): string | null {
  const { post, primary } = input;
  if (primary?.kind === "video" && isHttpUrl(primary.src)) return primary.src.trim();

  const { videoUrl, mode } = resolvePostMedia(post);
  if (videoUrl && (mode === "video" || mode === "mixed")) return videoUrl;
  return null;
}