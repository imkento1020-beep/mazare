"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import type { VibePost } from "@/lib/home/types";
import { formatPostedAt } from "@/lib/home/types";
import {
  calendarMonthMetaFor,
  computeDrinkLogMonthStatsForMonth,
  groupPostsByDayJST,
} from "@/lib/profile/drinkLogStats";
import { getJSTParts } from "@/lib/home/dates";

const WEEK_LABELS = ["日", "月", "火", "水", "木", "金", "土"];

type DrinkLogCalendarProps = {
  posts: VibePost[];
};

export default function DrinkLogCalendar({ posts }: DrinkLogCalendarProps) {
  const nowParts = getJSTParts(new Date());
  const [viewYear, setViewYear] = useState(nowParts.year);
  const [viewMonth, setViewMonth] = useState(nowParts.month);

  const { startWeekday, daysInMonth } = calendarMonthMetaFor(
    viewYear,
    viewMonth,
  );
  const monthStats = useMemo(
    () => computeDrinkLogMonthStatsForMonth(posts, viewYear, viewMonth),
    [posts, viewYear, viewMonth],
  );

  const byDay = useMemo(() => {
    const monthPosts = posts.filter((post) => {
      if (!post.posted_at) return false;
      const parts = getJSTParts(new Date(post.posted_at));
      return parts.year === viewYear && parts.month === viewMonth;
    });
    return groupPostsByDayJST(monthPosts);
  }, [posts, viewYear, viewMonth]);

  const [openDay, setOpenDay] = useState<{
    key: string;
    label: string;
    posts: VibePost[];
  } | null>(null);

  const cells: (number | null)[] = [];
  for (let i = 0; i < startWeekday; i++) cells.push(null);
  for (let d = 1; d <= daysInMonth; d++) cells.push(d);

  function shiftMonth(delta: number) {
    let y = viewYear;
    let m = viewMonth + delta;
    if (m < 1) {
      m = 12;
      y -= 1;
    } else if (m > 12) {
      m = 1;
      y += 1;
    }
    setViewYear(y);
    setViewMonth(m);
  }

  const monthLabel = `${viewYear}年${viewMonth}月`;

  return (
    <section className="rounded-2xl border border-white/[0.07] bg-[#111118] p-4">
      <div className="flex items-center justify-between gap-2">
        <button
          type="button"
          onClick={() => shiftMonth(-1)}
          className="rounded-lg px-2 py-1 text-sm font-bold text-[#9994a8] hover:text-[#eeeaf4]"
          aria-label="前の月"
        >
          ‹
        </button>
        <h2 className="text-sm font-black text-[#eeeaf4]">{monthLabel}</h2>
        <button
          type="button"
          onClick={() => shiftMonth(1)}
          className="rounded-lg px-2 py-1 text-sm font-bold text-[#9994a8] hover:text-[#eeeaf4]"
          aria-label="次の月"
        >
          ›
        </button>
      </div>
      <p className="mt-2 text-center text-[11px] font-bold text-[#00e87a]">
        投稿 {monthStats.postCount}件・{monthStats.uniqueShopCount}店・
        {monthStats.activeDays}日外出
      </p>
      <div className="mt-4 grid grid-cols-7 gap-1 text-center text-[10px] font-bold text-[#5a5668]">
        {WEEK_LABELS.map((w) => (
          <span key={w}>{w}</span>
        ))}
      </div>
      <div className="mt-1 grid grid-cols-7 gap-1">
        {cells.map((day, idx) => {
          if (day == null) {
            return <div key={`e-${idx}`} className="aspect-square" />;
          }
          const key = `${viewYear}-${String(viewMonth).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
          const count = byDay.get(key)?.length ?? 0;
          const intensity =
            count === 0
              ? "bg-[#18181f]"
              : count === 1
                ? "bg-[#ff3d00]/35"
                : count === 2
                  ? "bg-[#ff3d00]/55"
                  : "bg-[#ff3d00]";

          const dayPosts = byDay.get(key) ?? [];
          const clickable = count > 0;

          return (
            <button
              key={key}
              type="button"
              disabled={!clickable}
              onClick={() => {
                if (!clickable) return;
                setOpenDay({
                  key,
                  label: `${viewMonth}月${day}日の投稿`,
                  posts: dayPosts,
                });
              }}
              className={`flex aspect-square flex-col items-center justify-center rounded-lg ${intensity} ${count > 0 ? "ring-1 ring-[#ff3d00]/40" : ""} ${clickable ? "cursor-pointer hover:brightness-110" : ""}`}
              title={count > 0 ? `${count}件の投稿` : undefined}
            >
              <span
                className={`text-[11px] font-bold ${count > 0 ? "text-white" : "text-[#5a5668]"}`}
              >
                {day}
              </span>
              {count > 0 && (
                <span className="mt-0.5 h-1 w-1 rounded-full bg-white/90" />
              )}
            </button>
          );
        })}
      </div>

      {openDay && (
        <div
          className="fixed inset-0 z-[200] flex items-end justify-center bg-black/60 p-4 sm:items-center"
          role="dialog"
          aria-modal="true"
          aria-labelledby="drink-log-day-title"
        >
          <div className="max-h-[min(70dvh,520px)] w-full max-w-md overflow-hidden rounded-2xl border border-white/10 bg-[#111118]">
            <div className="flex items-center justify-between border-b border-white/[0.06] px-4 py-3">
              <h3
                id="drink-log-day-title"
                className="text-sm font-black text-[#eeeaf4]"
              >
                {openDay.label}
              </h3>
              <button
                type="button"
                onClick={() => setOpenDay(null)}
                className="text-xs font-bold text-[#9994a8]"
              >
                閉じる
              </button>
            </div>
            <ul className="max-h-[calc(70dvh-56px)] space-y-2 overflow-y-auto p-4">
              {openDay.posts.map((post) => (
                <li key={post.id}>
                  <Link
                    href={`/post/edit/${post.id}`}
                    className="block rounded-xl border border-white/10 bg-[#0d0d12] px-3 py-2.5 transition hover:border-[#ff3d00]/30"
                    onClick={() => setOpenDay(null)}
                  >
                    <p className="text-sm font-bold text-[#eeeaf4]">
                      {post.shops?.name ?? "お店"}
                    </p>
                    <p className="mt-0.5 text-[10px] text-[#5a5668]">
                      {formatPostedAt(post.posted_at)}
                    </p>
                    {post.comment?.trim() && (
                      <p className="mt-1 line-clamp-2 text-xs text-[#9994a8]">
                        {post.comment.trim()}
                      </p>
                    )}
                  </Link>
                </li>
              ))}
            </ul>
          </div>
        </div>
      )}
    </section>
  );
}