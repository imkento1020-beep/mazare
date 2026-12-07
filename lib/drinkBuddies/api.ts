import { supabase } from "@/lib/supabase";
import { userFacingMessage } from "@/lib/errors/userFacing";
import type {
  DrinkBuddyLink,
  DrinkBuddyStatus,
  PostAudience,
} from "@/lib/drinkBuddies/types";

function pairIds(userId: string, otherId: string): { user_a: string; user_b: string } {
  return userId < otherId
    ? { user_a: userId, user_b: otherId }
    : { user_a: otherId, user_b: userId };
}

export async function fetchAcceptedBuddyIds(
  userId: string,
): Promise<{ ids: string[]; error: string | null }> {
  const { data, error } = await supabase
    .from("drink_buddy_links")
    .select("user_a, user_b")
    .eq("status", "accepted")
    .or(`user_a.eq.${userId},user_b.eq.${userId}`);

  if (error) return { ids: [], error: userFacingMessage(error, "load") };

  const ids = (data ?? [])
    .map((row) => (row.user_a === userId ? row.user_b : row.user_a) as string)
    .filter(Boolean);

  return { ids, error: null };
}

export async function fetchDrinkBuddies(userId: string): Promise<{
  buddies: DrinkBuddyLink[];
  incoming: DrinkBuddyLink[];
  error: string | null;
}> {
  const { data, error } = await supabase
    .from("drink_buddy_links")
    .select("user_a, user_b, requested_by, status, created_at, responded_at")
    .or(`user_a.eq.${userId},user_b.eq.${userId}`)
    .order("created_at", { ascending: false });

  if (error) return { buddies: [], incoming: [], error: userFacingMessage(error, "load") };

  const raw = data ?? [];
  const buddyIds = raw.map((row) =>
    row.user_a === userId ? row.user_b : row.user_a,
  );

  const { data: profiles } = await supabase
    .from("profiles")
    .select("id, display_name, profile_image")
    .in("id", buddyIds.length ? buddyIds : ["00000000-0000-0000-0000-000000000000"]);

  const profileMap = new Map(
    (profiles ?? []).map((p) => [String(p.id), p]),
  );

  const enriched: DrinkBuddyLink[] = raw.map((row) => {
    const buddyId = row.user_a === userId ? row.user_b : row.user_a;
    const profile = profileMap.get(String(buddyId));
    return {
      user_a: row.user_a,
      user_b: row.user_b,
      requested_by: row.requested_by,
      status: row.status as DrinkBuddyStatus,
      created_at: row.created_at,
      responded_at: row.responded_at,
      buddy_id: buddyId,
      buddy_display_name:
        typeof profile?.display_name === "string" ? profile.display_name : null,
      buddy_profile_image:
        typeof profile?.profile_image === "string"
          ? profile.profile_image
          : null,
    };
  });

  return {
    buddies: enriched.filter((l) => l.status === "accepted"),
    incoming: enriched.filter(
      (l) =>
        l.status === "pending" &&
        l.requested_by !== userId &&
        (l.user_a === userId || l.user_b === userId),
    ),
    error: null,
  };
}

export async function requestDrinkBuddy(
  fromUserId: string,
  toUserId: string,
): Promise<{ error: string | null }> {
  if (fromUserId === toUserId) {
    return { error: "自分自身には申請できません" };
  }
  const { user_a, user_b } = pairIds(fromUserId, toUserId);

  const { data: existing } = await supabase
    .from("drink_buddy_links")
    .select("status")
    .eq("user_a", user_a)
    .eq("user_b", user_b)
    .maybeSingle();

  if (existing?.status === "accepted") {
    return { error: "すでに飲み友です" };
  }
  if (existing?.status === "pending") {
    return { error: "申請済みです" };
  }

  const { error } = await supabase.from("drink_buddy_links").upsert(
    {
      user_a,
      user_b,
      requested_by: fromUserId,
      status: "pending",
      responded_at: null,
    },
    { onConflict: "user_a,user_b" },
  );

  if (!error) {
    const { notifyDrinkBuddyRequested } = await import("@/lib/notifications/api");
    await notifyDrinkBuddyRequested(user_a, user_b);
  }

  return { error: error?.message ?? null };
}

export async function respondDrinkBuddy(
  userId: string,
  otherUserId: string,
  accept: boolean,
): Promise<{ error: string | null }> {
  const { user_a, user_b } = pairIds(userId, otherUserId);
  const status = accept ? "accepted" : "declined";

  const { error } = await supabase
    .from("drink_buddy_links")
    .update({ status, responded_at: new Date().toISOString() })
    .eq("user_a", user_a)
    .eq("user_b", user_b)
    .eq("status", "pending")
    .neq("requested_by", userId);

  return { error: error?.message ?? null };
}

export async function buddyStatusWith(
  viewerId: string,
  otherId: string,
): Promise<{
  status: DrinkBuddyStatus | null;
  requestedBy: string | null;
  error: string | null;
}> {
  if (viewerId === otherId) {
    return { status: "accepted", requestedBy: viewerId, error: null };
  }
  const { user_a, user_b } = pairIds(viewerId, otherId);
  const { data, error } = await supabase
    .from("drink_buddy_links")
    .select("status, requested_by")
    .eq("user_a", user_a)
    .eq("user_b", user_b)
    .maybeSingle();

  if (error) return { status: null, requestedBy: null, error: userFacingMessage(error, "load") };
  return {
    status: (data?.status as DrinkBuddyStatus) ?? null,
    requestedBy: data?.requested_by ? String(data.requested_by) : null,
    error: null,
  };
}

export function isValidAudience(value: string): value is PostAudience {
  return value === "network" || value === "buddies";
}