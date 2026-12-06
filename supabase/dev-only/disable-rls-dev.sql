-- ⚠️ 本番では絶対に実行しないこと ⚠️
-- shops / vibe_posts / interests の RLS を無効化し、anon に広い権限を付与します。
-- ローカル Supabase のデバッグ専用。

ALTER TABLE public.shops DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.vibe_posts DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.interests DISABLE ROW LEVEL SECURITY;

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.shops TO anon, authenticated;
GRANT INSERT, UPDATE ON public.shops TO authenticated;
GRANT SELECT ON public.vibe_posts TO anon, authenticated;
GRANT INSERT ON public.vibe_posts TO authenticated;
GRANT SELECT, INSERT, DELETE ON public.interests TO anon, authenticated;

SELECT 'shops' AS table_name, COUNT(*) AS count FROM public.shops
UNION ALL
SELECT 'vibe_posts', COUNT(*) FROM public.vibe_posts;