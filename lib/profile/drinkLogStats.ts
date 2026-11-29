import { extractAreaFromAddress } from "@/lib/geo/area";
import { getJSTParts } from "@/lib/home/dates";
import type { VibePost } from "@/lib/home/types";

export type DrinkLogMonthStats = {
  postCount: number;
  uniqueShopCount: number;
  topArea: string | null;
  activeDays: number;
};

export type DrinkLogLifetimeStats = {
  totalPosts: number;
  uniqueShopCount: number;
  activeDays: number;
  topArea: string | null;
};

export type VisitedShopSummary = {
  shopId: string;
  name: string;
  visitCount: number;
  lastVisitedAt: string | null;
};

export type PostsByDayKey = string;

function monthRangeJST(now = new Date()) {
  const { year, month } = getJSTParts(now);
  const start = new Date(Date.UTC(year, month - 1, 1, -9, 0, 0));
  const end = new Date(Date.UTC(year, month, 1, -9, 0, 0));
  return { start, end, year, month };
}

function isInCurrentMonthJST(iso: string | null | undefined, now = new Date()) {
  if (!iso) return false;
  const t = new Date(iso).getTime();
  const { start, end } = monthRangeJST(now);
  return t >= start.getTime() && t < end.getTime();
}

function dayKeyJST(iso: string) {
  const { year, month, day } = getJSTParts(new Date(iso));
  return `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

function isInMonthJST(
  iso: string | null | undefined,
  year: number,
  month: number,
) {
  if (!iso) return false;
  const parts = getJSTParts(new Date(iso));
  return parts.year === year && parts.month === month;
}

function aggregatePosts(posts: VibePost[]): {
  shopIds: Set<string>;
  dayKeys: Set<string>;
  areaCounts: Map<string, number>;
} {
  const shopIds = new Set<string>();
  const dayKeys = new Set<string>();
  const areaCounts = new Map<string, number>();

  for (const post of posts) {
    if (post.shop_id) shopIds.add(post.shop_id);
    if (post.posted_at) dayKeys.add(dayKeyJST(post.posted_at));
    const area = extractAreaFromAddress(post.shops?.address ?? "");
    if (area) {
      areaCounts.set(area, (areaCounts.get(area) ?? 0) + 1);
    }
  }

  return { shopIds, dayKeys, areaCounts };
}

export function computeDrinkLogLifetimeStats(
  posts: VibePost[],
): DrinkLogLifetimeStats {
  const { shopIds, dayKeys, areaCounts } = aggregatePosts(posts);
  const topEntry = (map: Map<string, number>) => {
    let best: string | null = null;
    let max = 0;
    for (const [key, count] of map) {
      if (count > max) {
        max = count;
        best = key;
      }
    }
    return best;
  };

  return {
    totalPosts: posts.length,
    uniqueShopCount: shopIds.size,
    activeDays: dayKeys.size,
    topArea: topEntry(areaCounts),
  };
}

export function computeDrinkLogMonthStats(
  posts: VibePost[],
  now = new Date(),
): DrinkLogMonthStats {
  const { year, month } = getJSTParts(now);
  return computeDrinkLogMonthStatsForMonth(posts, year, month);
}

export function computeDrinkLogMonthStatsForMonth(
  posts: VibePost[],
  year: number,
  month: number,
): DrinkLogMonthStats {
  const monthPosts = posts.filter((p) =>
    isInMonthJST(p.posted_at, year, month),
  );

  const { shopIds, dayKeys, areaCounts } = aggregatePosts(monthPosts);

  const topEntry = (map: Map<string, number>) => {
    let best: string | null = null;
    let max = 0;
    for (const [key, count] of map) {
      if (count > max) {
        max = count;
        best = key;
      }
    }
    return best;
  };

  return {
    postCount: monthPosts.length,
    uniqueShopCount: shopIds.size,
    topArea: topEntry(areaCounts),
    activeDays: dayKeys.size,
  };
}

export function listVisitedShopsFromPosts(posts: VibePost[]): VisitedShopSummary[] {
  const map = new Map<string, VisitedShopSummary>();

  for (const post of posts) {
    if (!post.shop_id) continue;
    const existing = map.get(post.shop_id);
    const name = post.shops?.name ?? "お店";
    const postedAt = post.posted_at ?? null;
    if (!existing) {
      map.set(post.shop_id, {
        shopId: post.shop_id,
        name,
        visitCount: 1,
        lastVisitedAt: postedAt,
      });
      continue;
    }
    existing.visitCount += 1;
    if (
      postedAt &&
      (!existing.lastVisitedAt || postedAt > existing.lastVisitedAt)
    ) {
      existing.lastVisitedAt = postedAt;
    }
  }

  return [...map.values()].sort((a, b) => {
    if (b.visitCount !== a.visitCount) return b.visitCount - a.visitCount;
    const at = a.lastVisitedAt ?? "";
    const bt = b.lastVisitedAt ?? "";
    return bt.localeCompare(at);
  });
}

export function calendarMonthMetaFor(year: number, month: number) {
  const daysInMonth = new Date(year, month, 0).getDate();
  const startWeekday = weekdayJST(year, month, 1);
  return { year, month, startWeekday, daysInMonth };
}

export function groupPostsByDayJST(
  posts: VibePost[],
): Map<PostsByDayKey, VibePost[]> {
  const map = new Map<PostsByDayKey, VibePost[]>();
  for (const post of posts) {
    if (!post.posted_at) continue;
    const key = dayKeyJST(post.posted_at);
    const list = map.get(key) ?? [];
    list.push(post);
    map.set(key, list);
  }
  return map;
}

function weekdayJST(year: number, month: number, day: number) {
  const utc = new Date(`${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}T12:00:00+09:00`);
  const wd = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Tokyo",
    weekday: "short",
  }).format(utc);
  const map: Record<string, number> = {
    Sun: 0,
    Mon: 1,
    Tue: 2,
    Wed: 3,
    Thu: 4,
    Fri: 5,
    Sat: 6,
  };
  return map[wd] ?? 0;
}

export function calendarMonthMeta(now = new Date()) {
  const { year, month } = getJSTParts(now);
  const daysInMonth = new Date(year, month, 0).getDate();
  const startWeekday = weekdayJST(year, month, 1);
  return { year, month, startWeekday, daysInMonth };
}
