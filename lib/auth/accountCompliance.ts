import { supabase } from "@/lib/supabase";
import { userFacingMessage } from "@/lib/errors/userFacing";

export type AccountComplianceRow = {
  age_confirmed_at?: string | null;
  terms_accepted_at?: string | null;
};

export function hasAccountCompliance(
  row: AccountComplianceRow | null | undefined,
): boolean {
  return Boolean(row?.age_confirmed_at && row?.terms_accepted_at);
}

export function complianceExemptPath(pathname: string): boolean {
  if (
    pathname === "/" ||
    pathname.startsWith("/login") ||
    pathname.startsWith("/signup") ||
    pathname.startsWith("/auth/") ||
    pathname.startsWith("/account/compliance") ||
    pathname.startsWith("/terms") ||
    pathname.startsWith("/privacy") ||
    pathname.startsWith("/contact") ||
    pathname.startsWith("/faq") ||
    pathname.startsWith("/about") ||
    pathname.startsWith("/install") ||
    pathname.startsWith("/native") ||
    pathname.startsWith("/~offline") ||
    pathname.startsWith("/admin")
  ) {
    return true;
  }
  return false;
}

export async function fetchAccountCompliance(userId: string): Promise<{
  compliant: boolean;
  error: string | null;
}> {
  const { data, error } = await supabase
    .from("profiles")
    .select("age_confirmed_at, terms_accepted_at")
    .eq("id", userId)
    .maybeSingle();

  if (error) {
    if (
      error.message.includes("age_confirmed_at") ||
      error.message.includes("terms_accepted_at")
    ) {
      return { compliant: false, error: null };
    }
    return { compliant: false, error: userFacingMessage(error, "load") };
  }

  return { compliant: hasAccountCompliance(data), error: null };
}

export async function recordAccountCompliance(userId: string): Promise<{
  error: string | null;
}> {
  const now = new Date().toISOString();
  const { error } = await supabase.from("profiles").upsert(
    {
      id: userId,
      age_confirmed_at: now,
      terms_accepted_at: now,
    },
    { onConflict: "id" },
  );

  if (error) {
    if (
      error.message.includes("age_confirmed_at") ||
      error.message.includes("terms_accepted_at")
    ) {
      return {
        error:
          "データベースに同意記録用の列がありません。supabase/profile-account-compliance.sql を実行してください。",
      };
    }
    return { error: userFacingMessage(error, "load") };
  }

  return { error: null };
}