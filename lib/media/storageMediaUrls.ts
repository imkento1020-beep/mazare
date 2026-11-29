/** post-media の軽量プレビュー URL（アップロード時に別オブジェクトとして保存） */

export function deriveImageThumbUrl(fullUrl: string): string {
  const trimmed = fullUrl.trim();
  if (!trimmed) return trimmed;
  if (trimmed.includes("-thumb.")) return trimmed;
  return trimmed.replace(/\.(jpe?g|png|webp)(\?.*)?$/i, "-thumb.jpg$2");
}

export function deriveVideoPosterUrl(videoUrl: string): string {
  const trimmed = videoUrl.trim();
  if (!trimmed) return trimmed;
  if (trimmed.includes("-poster.") || trimmed.includes("-video-poster.")) {
    return trimmed;
  }
  if (/-video\.(mp4|mov)(\?.*)?$/i.test(trimmed)) {
    return trimmed.replace(
      /-video\.(mp4|mov)(\?.*)?$/i,
      "-video-poster.jpg$2",
    );
  }
  return trimmed.replace(/\.(mp4|mov)(\?.*)?$/i, "-poster.jpg$2");
}

export function gridPreviewImageUrl(fullUrl: string): string {
  return deriveImageThumbUrl(fullUrl);
}

export function gridPreviewVideoPosterUrl(videoUrl: string): string {
  return deriveVideoPosterUrl(videoUrl);
}