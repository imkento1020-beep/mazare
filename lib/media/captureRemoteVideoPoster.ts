const MAX_EDGE = 480;
const JPEG_QUALITY = 0.78;

const posterDataUrlCache = new Map<string, string>();

/** グリッド用: 公開動画 URL から 1 フレームを JPEG data URL 化（メモリキャッシュ） */
export async function captureRemoteVideoPosterDataUrl(
  videoSrc: string,
): Promise<string | null> {
  const trimmed = videoSrc.trim();
  if (!trimmed) return null;

  const cached = posterDataUrlCache.get(trimmed);
  if (cached) return cached;

  try {
    const video = document.createElement("video");
    video.preload = "auto";
    video.muted = true;
    video.playsInline = true;
    video.crossOrigin = "anonymous";

    await new Promise<void>((resolve, reject) => {
      const done = () => {
        video.removeEventListener("loadeddata", onReady);
        video.removeEventListener("error", onError);
      };
      const onReady = () => {
        done();
        resolve();
      };
      const onError = () => {
        done();
        reject(new Error("video load failed"));
      };
      video.addEventListener("loadeddata", onReady);
      video.addEventListener("error", onError);
      video.src = trimmed;
    });

    const duration = Number.isFinite(video.duration) ? video.duration : 1;
    video.currentTime = Math.min(0.08, duration * 0.05);

    await new Promise<void>((resolve) => {
      video.onseeked = () => resolve();
      setTimeout(resolve, 500);
    });

    const w = video.videoWidth;
    const h = video.videoHeight;
    if (!w || !h) return null;

    const scale = Math.min(1, MAX_EDGE / Math.max(w, h));
    const cw = Math.max(1, Math.round(w * scale));
    const ch = Math.max(1, Math.round(h * scale));

    const canvas = document.createElement("canvas");
    canvas.width = cw;
    canvas.height = ch;
    const ctx = canvas.getContext("2d");
    if (!ctx) return null;
    ctx.drawImage(video, 0, 0, cw, ch);

    const dataUrl = canvas.toDataURL("image/jpeg", JPEG_QUALITY);
    if (dataUrl.startsWith("data:image/")) {
      posterDataUrlCache.set(trimmed, dataUrl);
      return dataUrl;
    }
    return null;
  } catch {
    return null;
  }
}