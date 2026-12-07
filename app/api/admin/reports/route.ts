import { getAuthenticatedUser } from "@/lib/auth/getAuthenticatedUser";
import { isPlatformAdminUser } from "@/lib/auth/platformAdmin";
import { createSupabaseAdminClient } from "@/lib/supabase/admin";

export const dynamic = "force-dynamic";

export async function GET(request: Request) {
  const { user } = await getAuthenticatedUser(request);
  if (!user || !isPlatformAdminUser(user)) {
    return Response.json({ error: "Forbidden" }, { status: 403 });
  }

  const admin = createSupabaseAdminClient();
  const { data, error } = await admin
    .from("reports")
    .select("*")
    .eq("status", "open")
    .order("created_at", { ascending: false })
    .limit(100);

  if (error) {
    const { userFacingMessage } = await import("@/lib/errors/userFacing");
    return Response.json({ error: userFacingMessage(error, "load") }, { status: 500 });
  }

  return Response.json({ reports: data ?? [] });
}

export async function PATCH(request: Request) {
  const { user } = await getAuthenticatedUser(request);
  if (!user || !isPlatformAdminUser(user)) {
    return Response.json({ error: "Forbidden" }, { status: 403 });
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return Response.json({ error: "Invalid JSON" }, { status: 400 });
  }

  const rec = body && typeof body === "object" ? (body as Record<string, unknown>) : {};
  const reportId = String(rec.reportId ?? "");
  const action = String(rec.action ?? "");

  if (!reportId) {
    return Response.json({ error: "reportId required" }, { status: 400 });
  }

  const admin = createSupabaseAdminClient();
  const { data: report } = await admin
    .from("reports")
    .select("*")
    .eq("id", reportId)
    .maybeSingle();

  if (!report) {
    return Response.json({ error: "Not found" }, { status: 404 });
  }

  const now = new Date().toISOString();

  if (action === "dismiss") {
    await admin
      .from("reports")
      .update({
        status: "dismissed",
        resolved_at: now,
        resolved_by: user.id,
      })
      .eq("id", reportId);
    return Response.json({ ok: true });
  }

  if (action === "hide_post" && report.target_type === "post") {
    await admin
      .from("vibe_posts")
      .update({ is_hidden: true })
      .eq("id", report.target_id);
    await admin
      .from("reports")
      .update({
        status: "resolved",
        resolved_at: now,
        resolved_by: user.id,
      })
      .eq("id", reportId);
    return Response.json({ ok: true });
  }

  if (action === "suspend_user" && report.target_type === "user") {
    await admin
      .from("profiles")
      .update({ suspended_at: now })
      .eq("id", report.target_id);
    await admin
      .from("reports")
      .update({
        status: "resolved",
        resolved_at: now,
        resolved_by: user.id,
      })
      .eq("id", reportId);
    return Response.json({ ok: true });
  }

  return Response.json({ error: "Invalid action" }, { status: 400 });
}