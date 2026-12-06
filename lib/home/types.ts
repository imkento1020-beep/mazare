import type {
  MazaruDetails,
  MazaruMode,
} from "@/lib/guest-post/mazaruSettings";
import { formatShopGenreDisplay } from "@/lib/home/genreDisplay";
import { isPlacesPhotoMediaUrl } from "@/lib/places/photosConfig";
import { formatOpenHoursSummary } from "@/lib/shop/openHoursDisplay";

export type Shop = {
  id: string;
  name: string;
  address: string;
  genre: string | string[] | null;
  open_hours: string | null;
  latitude?: number | null;
  longitude?: number | null;
  nearest_station?: string | null;
  cached_photo_url?: string | null;
  google_place_id?: string | null;
  cached_at?: string | null;
  cover_image?: string | null;
  cover_images?: string[] | null;
  description?: string | null;
  owner_id?: string | null;
  staff_ids?: string[] | null;
  created_at?: string | null;
};

export type VibePost = {
  id: string;
  shop_id: string;
  comment: string;
  moods: string[] | null;
  images?: string[] | null;
  video_url?: string | null;
  hashtags?: string[] | null;
  media_type?: "image" | "video" | "mixed" | null;
  is_guest_post?: boolean;
  author_id?: string | null;
  posted_at?: string | null;
  stop_number?: number | null;
  visit_order?: number | null;
  drink_name?: string | null;
  drink_cups?: number | null;
  drink_count?: number | null;
  party_size?: number | null;
  is_hidden?: boolean | null;
  audience?: "network" | "buddies" | null;
  author_display_name?: string | null;
  author_tonight_social_mood?: string | null;
  author_merge_attitude?: string | null;
  author_vibe_scale?: string | null;
  mazaru_mode?: MazaruMode | null;
  mazaru_details?: MazaruDetails | null;
  shops: Shop | null;
};

export type InterestRow = {
  id: string;
  user_id: string;
  shop_id: string;
  vibe_post_id: string;
  created_at: string;
  note?: string | null;
  vibe_posts?: {
    comment: string;
    posted_at: string;
    shops?: { name: string; address?: string; open_hours?: string | null } | null;
  } | null;
};

export type TodayInterestRow = InterestRow;

export function formatGenre(genre: string | string[] | null | undefined) {
  return formatShopGenreDisplay(genre);
}

export function formatOpenHours(hours: unknown) {
  return formatOpenHoursSummary(hours);
}

export function normalizeMoods(moods: unknown): string[] {
  if (Array.isArray(moods)) return moods.map(String);
  return [];
}

export function formatPostedAt(iso: string | null | undefined) {
  if (!iso) return "—";
  const date = new Date(iso);
  return date.toLocaleString("ja-JP", {
    month: "numeric",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function getShopCoverImages(
  shop: Pick<Shop, "cover_image" | "cover_images" | "cached_photo_url">,
): string[] {
  if (Array.isArray(shop.cover_images) && shop.cover_images.length > 0) {
    return shop.cover_images.filter(Boolean);
  }
  if (typeof shop.cover_image === "string" && shop.cover_image.startsWith("http")) {
    if (isPlacesPhotoMediaUrl(shop.cover_image)) {
      return [];
    }
    return [shop.cover_image];
  }
  return parseCoverImages(
    typeof shop.cover_image === "string" ? shop.cover_image : null,
  );
}

export function parseCoverImages(coverImage: string | null | undefined): string[] {
  if (!coverImage) return [];
  if (coverImage.startsWith("[")) {
    try {
      const parsed = JSON.parse(coverImage);
      if (Array.isArray(parsed)) return parsed.filter(Boolean);
    } catch {
      return [coverImage];
    }
  }
  return [coverImage];
}
