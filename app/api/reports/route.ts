import { getAuthenticatedUser } from "@/lib/auth/getAuthenticatedUser";

export const dynamic = "force-dynamic";

const REASONS = new Set([
  "harassment",
  "sexual",
  "spam",
  "violence",
  "minor",
  "other",
]);

export async function POST(request: Request) {
  const { user, error } = await getAuthenticatedUser(request);
  if (!user) {
    return Response.json({ error: error ?? "ログインが必要です" }, { status: 401 });
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return Response.json({ error: "Invalid JSON" }, { status: 400 });
  }

  const rec = body && typeof body === "object" ? (body as Record<string, unknown>) : {};
  const targetType = String(rec.targetType ?? "");
  const targetId = String(rec.targetId ?? "").trim();
  const reason = String(rec.reason ?? "");
  const detail = typeof rec.detail === "string" ? rec.detail.slice(0, 2000) : null;

  if (!["post", "user", "comment", "message"].includes(targetType)) {
    return Response.json({ error: "Invalid target" }, { status: 400 });
  }
  if (!targetId) {
    return Response.json({ error: "targetId required" }, { status: 400 });
  }
  if (!REASONS.has(reason)) {
    return Response.json({ error: "Invalid reason" }, { status: 400 });
  }

  const authHeader = request.headers.get("Authorization");
  const token = authHeader?.replace(/^Bearer\s+/i, "").trim() ?? "";

  const { createClient } = await import("@supabase/supabase-js");
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL!.replace(/\/$/, "");
  const anon = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!;
  const userSupabase = createClient(url, anon, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { error: insertError } = await userSupabase.from("reports").insert({
    reporter_id: user.id,
    target_type: targetType,
    target_id: targetId,
    reason,
    detail,
  });

  if (insertError) {
    const { userFacingMessage } = await import("@/lib/errors/userFacing");
    return Response.json(
      { error: userFacingMessage(insertError, "send") },
      { status: 400 },
    );
  }

  try {
    const { notifyAdminNewReport } = await import("@/lib/safety/notifyAdminReport");
    await notifyAdminNewReport({ targetType, targetId, reason });
  } catch {
    /* optional */
  }

  return Response.json({ ok: true });
}