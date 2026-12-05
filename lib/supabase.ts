import { createClient, type SupabaseClient } from "@supabase/supabase-js";

function normalizeSupabaseUrl(url: string) {
  return url.replace(/\/rest\/v1\/?$/, "").replace(/\/$/, "");
}

const supabaseUrlRaw = process.env.NEXT_PUBLIC_SUPABASE_URL?.trim() ?? "";
const supabaseAnonKeyRaw = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY?.trim() ?? "";

export const isSupabaseConfigured =
  supabaseUrlRaw.length > 0 && supabaseAnonKeyRaw.length > 0;

const supabaseUrl = isSupabaseConfigured
  ? normalizeSupabaseUrl(supabaseUrlRaw)
  : "https://127.0.0.1:54321";
const supabaseAnonKey = isSupabaseConfigured
  ? supabaseAnonKeyRaw
  : "supabase-anon-key-not-configured";

const globalForSupabase = globalThis as typeof globalThis & {
  supabase?: SupabaseClient;
};

export const supabase =
  globalForSupabase.supabase ??
  createClient(supabaseUrl, supabaseAnonKey, {
    auth: {
      flowType: "pkce",
      detectSessionInUrl: false,
      persistSession: true,
      autoRefreshToken: true,
    },
  });

if (process.env.NODE_ENV !== "production") {
  globalForSupabase.supabase = supabase;
}
