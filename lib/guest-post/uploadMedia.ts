import { userFacingMessage } from "@/lib/errors/userFacing";
import { supabase } from "@/lib/supabase";
import {
  validateImageFile,
  validateVideoFile,
} from "@/lib/upload/mediaValidation";
import {
  buildJpegThumbBlob,
  captureVideoPosterBlob,
} from "@/lib/upload/imageThumb";

const BUCKET = "post-media";

function thumbPathFromOriginal(path: string): string {
  const dot = path.lastIndexOf(".");
  if (dot === -1) return `${path}-thumb.jpg`;
  return `${path.slice(0, dot)}-thumb.jpg`;
}

function videoPosterPathFromOriginal(path: string): string {
  if (path.includes("-video.")) {
    return path.replace(/-video\.(mp4|mov)$/i, "-video-poster.jpg");
  }
  const dot = path.lastIndexOf(".");
  return dot === -1 ? `${path}-poster.jpg` : `${path.slice(0, dot)}-poster.jpg`;
}

async function uploadBytes(path: string, body: Blob, contentType: string) {
  return supabase.storage.from(BUCKET).upload(path, body, {
    contentType,
    upsert: false,
  });
}

export async function uploadGuestPostImages(input: {
  userId: string;
  files: File[];
}): Promise<{ urls: string[]; error: string | null }> {
  if (input.files.length > 3) {
    return { urls: [], error: "写真は最大3枚までです" };
  }

  const urls: string[] = [];

  for (let index = 0; index < input.files.length; index += 1) {
    const file = input.files[index];
    const imageError = await validateImageFile(file);
    if (imageError) {
      return { urls: [], error: imageError };
    }

    const ext = file.type === "image/png" ? "png" : file.type === "image/webp" ? "webp" : "jpg";
    const path = `${input.userId.toLowerCase()}/${Date.now()}-${index}.${ext}`;

    const { error } = await supabase.storage.from(BUCKET).upload(path, file, {
      contentType: file.type,
      upsert: false,
    });

    if (error) {
      return {
        urls: [],
        error: error.message.includes("Bucket not found")
          ? "メディアの保存先を準備中です。しばらくしてからもう一度お試しください。"
          : userFacingMessage(error, "upload"),
      };
    }

    const thumbBlob = await buildJpegThumbBlob(file);
    if (thumbBlob) {
      const thumbPath = thumbPathFromOriginal(path);
      await uploadBytes(thumbPath, thumbBlob, "image/jpeg");
    }

    const { data } = supabase.storage.from(BUCKET).getPublicUrl(path);
    urls.push(data.publicUrl);
  }

  return { urls, error: null };
}

export async function uploadGuestPostVideo(input: {
  userId: string;
  file: File;
}): Promise<{ url: string | null; error: string | null }> {
  const videoError = await validateVideoFile(input.file);
  if (videoError) {
    return { url: null, error: videoError };
  }

  const durationOk = await validateVideoDuration(input.file, 30);
  if (!durationOk) {
    return { url: null, error: "動画は30秒以内にしてください" };
  }

  const ext = input.file.type === "video/quicktime" ? "mov" : "mp4";
  const path = `${input.userId.toLowerCase()}/${Date.now()}-video.${ext}`;

  const { error } = await supabase.storage.from(BUCKET).upload(path, input.file, {
    contentType: input.file.type,
    upsert: false,
  });

  if (error) {
    return {
      url: null,
      error: error.message.includes("Bucket not found")
        ? "メディアの保存先を準備中です。しばらくしてからもう一度お試しください。"
        : userFacingMessage(error, "upload"),
    };
  }

  const posterBlob = await captureVideoPosterBlob(input.file);
  if (posterBlob) {
    const posterPath = videoPosterPathFromOriginal(path);
    await uploadBytes(posterPath, posterBlob, "image/jpeg");
  }

  const { data } = supabase.storage.from(BUCKET).getPublicUrl(path);
  return { url: data.publicUrl, error: null };
}

function validateVideoDuration(file: File, maxSeconds: number) {
  return new Promise<boolean>((resolve) => {
    const url = URL.createObjectURL(file);
    const video = document.createElement("video");
    video.preload = "metadata";
    video.onloadedmetadata = () => {
      URL.revokeObjectURL(url);
      resolve(video.duration <= maxSeconds);
    };
    video.onerror = () => {
      URL.revokeObjectURL(url);
      resolve(false);
    };
    video.src = url;
  });
}
