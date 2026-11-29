-- マイページ「アカウント」: 飲みプロフィール
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS favorite_drink TEXT;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS drinking_strength SMALLINT;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_drinking_strength_check;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_drinking_strength_check
  CHECK (drinking_strength IS NULL OR (drinking_strength >= 1 AND drinking_strength <= 5));

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS favorite_drink_areas TEXT;

COMMENT ON COLUMN public.profiles.favorite_drink IS '好きなお酒（短文）';
COMMENT ON COLUMN public.profiles.drinking_strength IS '飲みの強さ 1〜5';
COMMENT ON COLUMN public.profiles.favorite_drink_areas IS 'よく飲みに行くエリア（自由記述）';