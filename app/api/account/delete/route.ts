import { getAuthenticatedUser } from "@/lib/auth/getAuthenticatedUser";
import { createSupabaseAdminClient } from "@/lib/supabase/admin";

export const dynamic = "force-dynamic";

export async function POST(request: Request) {
  const { user, error: authError } = await getAuthenticatedUser(request);
  if (!user) {
    return Response.json({ error: authError ?? "ログインが必要です" }, { status: 401 });
  }

  let body: { confirm?: boolean };
  try {
    body = await request.json();
  } catch {
    return Response.json({ error: "リクエストが不正です" }, { status: 400 });
  }

  if (body.confirm !== true) {
    return Response.json(
      { error: "アカウント削除の確認が必要です" },
      { status: 400 },
    );
  }

  try {
    const admin = createSupabaseAdminClient();
    const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);

    if (deleteError) {
      const { userFacingMessage } = await import("@/lib/errors/userFacing");
      return Response.json(
        { error: userFacingMessage(deleteError, "delete") },
        { status: 400 },
      );
    }

    return Response.json({ ok: true });
  } catch (error) {
    const message =
      error instanceof Error ? error.message : "アカウントの削除に失敗しました";
    if (message.includes("Supabase admin")) {
      return Response.json(
        {
          error:
            "サーバー設定が不完全です。管理者に SUPABASE_SERVICE_ROLE_KEY を確認してください。",
        },
        { status: 500 },
      );
    }
    return Response.json({ error: message }, { status: 500 });
  }
}