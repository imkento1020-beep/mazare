"use client";

import { useCallback, useEffect, useState } from "react";
import { supabase } from "@/lib/supabase";
import { fetchUnreadNotificationCount } from "@/lib/notifications/api";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import {
  NOTIFICATIONS_READ_EVENT,
  NOTIFICATIONS_UNREAD_CHANGED_EVENT,
  dispatchNotificationsUnreadChanged,
} from "@/lib/notifications/events";

export function useUnreadNotificationCount() {
  const { user } = useAnonymousAuth();
  const [unreadCount, setUnreadCount] = useState(0);

  const refresh = useCallback(async () => {
    if (!isRegisteredUser(user)) {
      setUnreadCount(0);
      return;
    }
    const { count } = await fetchUnreadNotificationCount();
    setUnreadCount(count);
  }, [user]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  useEffect(() => {
    function onRead() {
      setUnreadCount(0);
    }
    function onChanged() {
      void refresh();
    }
    window.addEventListener(NOTIFICATIONS_READ_EVENT, onRead);
    window.addEventListener(NOTIFICATIONS_UNREAD_CHANGED_EVENT, onChanged);
    return () => {
      window.removeEventListener(NOTIFICATIONS_READ_EVENT, onRead);
      window.removeEventListener(NOTIFICATIONS_UNREAD_CHANGED_EVENT, onChanged);
    };
  }, [refresh]);

  useEffect(() => {
    if (!isRegisteredUser(user)) return;

    const channel = supabase
      .channel(`notifications-unread-${user!.id}`)
      .on(
        "postgres_changes",
        {
          event: "INSERT",
          schema: "public",
          table: "notifications",
          filter: `user_id=eq.${user!.id}`,
        },
        () => {
          dispatchNotificationsUnreadChanged();
        },
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [user]);

  return { unreadCount, refresh };
}