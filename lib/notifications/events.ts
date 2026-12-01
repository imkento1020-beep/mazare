export const NOTIFICATIONS_READ_EVENT = "mazare:notifications-read";
export const NOTIFICATIONS_UNREAD_CHANGED_EVENT =
  "mazare:notifications-unread-changed";

export function dispatchNotificationsRead() {
  if (typeof window === "undefined") return;
  window.dispatchEvent(new Event(NOTIFICATIONS_READ_EVENT));
}

export function dispatchNotificationsUnreadChanged() {
  if (typeof window === "undefined") return;
  window.dispatchEvent(new Event(NOTIFICATIONS_UNREAD_CHANGED_EVENT));
}
