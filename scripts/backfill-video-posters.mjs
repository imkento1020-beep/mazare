/**
 * 既存の動画投稿用ポスター（-video-poster.jpg）を Supabase Storage に生成する。
 * 用法: node --env-file=.env.local scripts/backfill-video-posters.mjs [--limit=50]
 *
 * 必要: SUPABASE_SERVICE_ROLE_KEY
 * 推奨: ffmpeg が PATH にあること（無い場合はスキップ）
 */
import { createClient } from "@supabase/supabase-js";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
const limitArg = process.argv.find((a) => a.startsWith("--limit="));
const limit = limitArg ? Number(limitArg.split("=")[1]) : 100;

if (!url || !serviceKey) {
  console.error("NEXT_PUBLIC_SUPABASE_URL と SUPABASE_SERVICE_ROLE_KEY が必要です");
  process.exit(1);
}

function hasFfmpeg() {
  try {
    execFileSync("ffmpeg", ["-version"], { stdio: "ignore" });
    return true;
  } catch {
    return false;
  }
}

function posterPathFromVideoPath(path) {
  if (path.includes("-video.")) {
    return path.replace(/-video\.(mp4|mov)$/i, "-video-poster.jpg");
  }
  const dot = path.lastIndexOf(".");
  return dot === -1 ? `${path}-poster.jpg` : `${path.slice(0, dot)}-poster.jpg`;
}

function storagePathFromPublicUrl(publicUrl) {
  const marker = "/storage/v1/object/public/post-media/";
  const i = publicUrl.indexOf(marker);
  if (i === -1) return null;
  return decodeURIComponent(publicUrl.slice(i + marker.length));
}

const admin = createClient(url, serviceKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

if (!hasFfmpeg()) {
  console.error("ffmpeg が見つかりません。brew install ffmpeg などでインストールしてください。");
  process.exit(1);
}

const { data: posts, error } = await admin
  .from("vibe_posts")
  .select("id, video_url")
  .not("video_url", "is", null)
  .order("posted_at", { ascending: false })
  .limit(limit);

if (error) {
  console.error(error.message);
  process.exit(1);
}

let uploaded = 0;
let skipped = 0;
let failed = 0;

for (const row of posts ?? []) {
  const videoUrl = row.video_url?.trim();
  if (!videoUrl) continue;
  const videoPath = storagePathFromPublicUrl(videoUrl);
  if (!videoPath) {
    failed += 1;
    continue;
  }
  const posterPath = posterPathFromVideoPath(videoPath);

  const { data: existing } = await admin.storage.from("post-media").download(posterPath);
  if (existing && existing.size > 0) {
    skipped += 1;
    continue;
  }

  const work = mkdtempSync(join(tmpdir(), "mazare-poster-"));
  const videoFile = join(work, "video");
  const posterFile = join(work, "poster.jpg");

  try {
    const res = await fetch(videoUrl);
    if (!res.ok) {
      failed += 1;
      continue;
    }
    writeFileSync(videoFile, Buffer.from(await res.arrayBuffer()));
    execFileSync(
      "ffmpeg",
      ["-y", "-i", videoFile, "-ss", "0.08", "-frames:v", "1", "-q:v", "4", posterFile],
      { stdio: "ignore" },
    );
    const body = readFileSync(posterFile);
    const { error: upErr } = await admin.storage.from("post-media").upload(posterPath, body, {
      contentType: "image/jpeg",
      upsert: true,
    });
    if (upErr) {
      console.warn(row.id, upErr.message);
      failed += 1;
    } else {
      uploaded += 1;
      console.log("uploaded", posterPath);
    }
  } catch (e) {
    console.warn(row.id, e?.message ?? e);
    failed += 1;
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}

console.log({ uploaded, skipped, failed, scanned: posts?.length ?? 0 });