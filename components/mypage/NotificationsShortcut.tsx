"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { fetchUnreadNotificationCount } from "@/lib/notifications/api";
import { NOTIFICATIONS_READ_EVENT } from "@/lib/notifications/events";
import BellIcon from "@/components/icons/BellIcon";

export default function NotificationsShortcut() {
  const [unread, setUnread] = useState(0);

  useEffect(() => {
    let cancelled = false;

    async function load() {
      const { count } = await fetchUnreadNotificationCount();
      if (!cancelled) setUnread(count);
    }

    void load();

    const onRead = () => void load();
    window.addEventListener(NOTIFICATIONS_READ_EVENT, onRead);
    return () => {
      cancelled = true;
      window.removeEventListener(NOTIFICATIONS_READ_EVENT, onRead);
    };
  }, []);

  return (
    <Link
      href="/notifications"
      className="flex items-center justify-between gap-3 rounded-2xl border border-white/[0.07] bg-[#111118] px-4 py-3.5 transition hover:border-[#ff3d00]/30"
    >
      <span className="flex items-center gap-2 text-sm font-bold text-[#eeeaf4]">
        <BellIcon size={20} color="#ff3d00" />
        通知
      </span>
      {unread > 0 ? (
        <span className="rounded-full bg-[#ff3d00] px-2 py-0.5 text-[10px] font-black text-white">
          {unread > 99 ? "99+" : unread}
        </span>
      ) : (
        <span className="text-[11px] font-bold text-[#5a5668]">一覧を見る</span>
      )}
    </Link>
  );
}