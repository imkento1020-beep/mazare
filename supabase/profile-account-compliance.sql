-- 年齢確認（20歳以上）と利用規約同意の記録
-- Supabase SQL Editor で手動実行

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS age_confirmed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS terms_accepted_at TIMESTAMPTZ;

COMMENT ON COLUMN public.profiles.age_confirmed_at IS '20歳以上であることの自己申告日時';
COMMENT ON COLUMN public.profiles.terms_accepted_at IS '利用規約・プライバシーポリシー同意日時';