import {
  type GenderMix,
  type MazaruDetails,
  type MergeMeetup,
  type MergeMood,
  parseMazaruFromRow,
} from "@/lib/guest-post/mazaruSettings";
import {
  effectiveMazaruOnPost,
  resolvePostFeedSocialContext,
} from "@/lib/guest-post/postFeedMergeContext";
import type { MergeAttitude } from "@/lib/profile/tonightSocialContext";
import type { VibePost } from "@/lib/home/types";
import { isMazaruGenderPreferenceEnabled } from "@/lib/featureFlags/mazaruGenderPreference";

export type MergeMaxHeadcountFilter = "any" | "up_to_4" | "5_to_8" | "9_plus";

export const MERGE_MAX_HEADCOUNT_FILTER_OPTIONS: {
  id: MergeMaxHeadcountFilter;
  label: string;
}[] = [
  { id: "any", label: "指定なし" },
  { id: "up_to_4", label: "〜4人まで" },
  { id: "5_to_8", label: "5〜8人" },
  { id: "9_plus", label: "9人以上" },
];

export type PostMazaruDetailFilters = {
  mergeMoods: Set<MergeMood>;
  mergeMeetups: Set<MergeMeetup>;
  mergeGenderMix: Set<GenderMix>;
  mergeMaxHeadcount: MergeMaxHeadcountFilter;
};

export function defaultPostMazaruDetailFilters(): PostMazaruDetailFilters {
  return {
    mergeMoods: new Set(),
    mergeMeetups: new Set(),
    mergeGenderMix: new Set(),
    mergeMaxHeadcount: "any",
  };
}

export function hasActiveMazaruDetailFilters(
  filters: PostMazaruDetailFilters,
): boolean {
  const genderActive =
    isMazaruGenderPreferenceEnabled() && filters.mergeGenderMix.size > 0;
  return (
    filters.mergeMoods.size > 0 ||
    filters.mergeMeetups.size > 0 ||
    genderActive ||
    filters.mergeMaxHeadcount !== "any"
  );
}

export function resolvePostMergeAttitudeForSearch(
  post: VibePost,
): MergeAttitude | null {
  return resolvePostFeedSocialContext(post).mergeAttitude;
}

export function effectiveMergeGenderMix(
  details: MazaruDetails,
): GenderMix | null {
  if (details.mergeGenderMix) return details.mergeGenderMix;
  const men = details.mergeMenCount ?? 0;
  const women = details.mergeWomenCount ?? 0;
  if (men <= 0 && women <= 0) return null;
  if (men > 0 && women > 0 && Math.abs(men - women) <= 1) return "balanced";
  if (men > women) return "mostly_men";
  if (women > men) return "mostly_women";
  return "not_say";
}

export function matchesMergeMaxHeadcountFilter(
  value: number | null | undefined,
  filter: MergeMaxHeadcountFilter,
): boolean {
  if (filter === "any") return true;
  if (value == null || !Number.isFinite(value)) return false;
  const n = Math.round(value);
  if (filter === "up_to_4") return n <= 4;
  if (filter === "5_to_8") return n >= 5 && n <= 8;
  return n >= 9;
}

export function postMatchesMazaruDetailFilters(
  post: VibePost,
  filters: PostMazaruDetailFilters,
): boolean {
  if (!hasActiveMazaruDetailFilters(filters)) return true;

  const mazaru = effectiveMazaruOnPost(post);
  const details = mazaru.details ?? parseMazaruFromRow(post).details;

  if (filters.mergeMoods.size > 0) {
    if (!details.mergeMood || !filters.mergeMoods.has(details.mergeMood)) {
      return false;
    }
  }

  if (filters.mergeMeetups.size > 0) {
    if (!details.mergeMeetup || !filters.mergeMeetups.has(details.mergeMeetup)) {
      return false;
    }
  }

  if (isMazaruGenderPreferenceEnabled() && filters.mergeGenderMix.size > 0) {
    const mix = effectiveMergeGenderMix(details);
    if (!mix || !filters.mergeGenderMix.has(mix)) return false;
  }

  if (
    !matchesMergeMaxHeadcountFilter(
      details.mergeMaxHeadcount,
      filters.mergeMaxHeadcount,
    )
  ) {
    return false;
  }

  return true;
}