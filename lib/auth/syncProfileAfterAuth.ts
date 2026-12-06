import type { User } from "@supabase/supabase-js";
import { supabase } from "@/lib/supabase";
import { normalizeDisplayName } from "@/lib/auth/displayName";

export async function syncProfileAfterAuth(user: User) {
  const displayName = normalizeDisplayName(
    String(user.user_metadata?.display_name ?? ""),
  );
  const userType =
    user.user_metadata?.user_type === "owner" ? "owner" : "guest";

  const row: {
    id: string;
    user_type: string;
    display_name?: string;
    age_confirmed_at?: string;
    terms_accepted_at?: string;
  } = {
    id: user.id,
    user_type: userType,
  };

  if (displayName) {
    row.display_name = displayName;
  }

  const meta = user.user_metadata ?? {};
  const ageConfirmedAt =
    typeof meta.age_confirmed_at === "string" ? meta.age_confirmed_at : null;
  const termsAcceptedAt =
    typeof meta.terms_accepted_at === "string" ? meta.terms_accepted_at : null;

  const rowWithCompliance = {
    ...row,
    ...(ageConfirmedAt ? { age_confirmed_at: ageConfirmedAt } : {}),
    ...(termsAcceptedAt ? { terms_accepted_at: termsAcceptedAt } : {}),
  };

  const { error } = await supabase.from("profiles").upsert(rowWithCompliance, {
    onConflict: "id",
  });

  if (error) {
    console.warn("syncProfileAfterAuth:", error.message);
  }
}
