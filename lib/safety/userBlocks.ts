import { supabase } from "@/lib/supabase";

/** 閲覧者とブロック関係にあるユーザー ID（双方向） */
export async function fetchMutualBlockUserIds(
  viewerId: string,
): Promise<Set<string>> {
  const blocked = new Set<string>();

  const [outgoing, incoming] = await Promise.all([
    supabase.from("user_blocks").select("blocked_id").eq("blocker_id", viewerId),
    supabase.from("user_blocks").select("blocker_id").eq("blocked_id", viewerId),
  ]);

  if (outgoing.error?.message.includes("does not exist")) return blocked;
  if (incoming.error?.message.includes("does not exist")) return blocked;

  for (const row of outgoing.data ?? []) {
    if (row.blocked_id) blocked.add(String(row.blocked_id));
  }
  for (const row of incoming.data ?? []) {
    if (row.blocker_id) blocked.add(String(row.blocker_id));
  }

  return blocked;
}

export async function blockUser(blockerId: string, blockedId: string) {
  return supabase.from("user_blocks").insert({
    blocker_id: blockerId,
    blocked_id: blockedId,
  });
}

export async function unblockUser(blockerId: string, blockedId: string) {
  return supabase
    .from("user_blocks")
    .delete()
    .eq("blocker_id", blockerId)
    .eq("blocked_id", blockedId);
}

export async function listBlockedUsers(blockerId: string) {
  return supabase
    .from("user_blocks")
    .select("blocked_id, created_at")
    .eq("blocker_id", blockerId)
    .order("created_at", { ascending: false });
}