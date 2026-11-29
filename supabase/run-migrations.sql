-- 未適用のマイグレーションをまとめて実行
-- Supabase Dashboard → SQL Editor → このファイル全体を貼り付けて Run

-- ============================================================
-- 1. お気に入り店舗 (favorite_shops)
-- ============================================================

CREATE TABLE IF NOT EXISTS public.favorite_shops (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  shop_id UUID NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, shop_id)
);

ALTER TABLE public.favorite_shops ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "favorite_shops_select_own" ON public.favorite_shops;
CREATE POLICY "favorite_shops_select_own" ON public.favorite_shops
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "favorite_shops_insert_own" ON public.favorite_shops;
CREATE POLICY "favorite_shops_insert_own" ON public.favorite_shops
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "favorite_shops_delete_own" ON public.favorite_shops;
CREATE POLICY "favorite_shops_delete_own" ON public.favorite_shops
  FOR DELETE TO authenticated USING (auth.uid() = user_id);

GRANT SELECT, INSERT, DELETE ON public.favorite_shops TO authenticated;

-- ============================================================
-- 2. 投稿表示回数 (view_count) ※未適用の場合のみ
-- ============================================================

ALTER TABLE public.vibe_posts
  ADD COLUMN IF NOT EXISTS view_count INTEGER NOT NULL DEFAULT 0;

CREATE OR REPLACE FUNCTION public.increment_vibe_post_view(post_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.vibe_posts
  SET view_count = view_count + 1
  WHERE id = post_id;
END;
$$;

REVOKE ALL ON FUNCTION public.increment_vibe_post_view(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.increment_vibe_post_view(UUID) TO anon, authenticated;

-- ============================================================
-- 3. 投稿の編集・削除（オーナーのみ）
-- ============================================================

DROP POLICY IF EXISTS "vibe_posts_update_owner" ON public.vibe_posts;
CREATE POLICY "vibe_posts_update_owner" ON public.vibe_posts
  FOR UPDATE TO authenticated USING (
    EXISTS (
      SELECT 1 FROM public.shops
      WHERE shops.id = vibe_posts.shop_id
      AND shops.owner_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "vibe_posts_delete_owner" ON public.vibe_posts;
CREATE POLICY "vibe_posts_delete_owner" ON public.vibe_posts
  FOR DELETE TO authenticated USING (
    EXISTS (
      SELECT 1 FROM public.shops
      WHERE shops.id = vibe_posts.shop_id
      AND shops.owner_id = auth.uid()
    )
  );

GRANT UPDATE, DELETE ON public.vibe_posts TO authenticated;

-- ============================================================
-- 4. 通知 (notifications) → supabase/notifications.sql を別途実行
-- 5. 投稿ブースト（将来）→ supabase/promotions-future.sql を別途実行
-- 6. チェックイン & スタッフ招待 → supabase/checkins-staff.sql を別途実行
-- 6b. スタッフ招待のサイト内通知 → supabase/staff-invite-notifications.sql を別途実行
-- 7. チェックイン (checkins) → supabase/checkins.sql を別途実行
-- 8. 店舗座標 → supabase/shops-coordinates.sql を別途実行
-- 9. 最寄り駅キャッシュ → supabase/shops-nearest-station.sql
-- ============================================================

ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS nearest_station TEXT;

ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS cached_photo_url TEXT;

-- ============================================================
-- 6. interests: authenticated の INSERT/DELETE（行くかも）
-- ============================================================

GRANT SELECT ON public.interests TO anon;
GRANT SELECT, INSERT, DELETE, UPDATE ON public.interests TO authenticated;

-- ============================================================
-- 7. Storage: アップロード MIME / サイズ上限
-- ============================================================

UPDATE storage.buckets
SET
  file_size_limit = 83886080,
  allowed_mime_types = ARRAY[
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'video/quicktime'
  ]::text[]
WHERE id = 'post-media';

UPDATE storage.buckets
SET
  file_size_limit = 10485760,
  allowed_mime_types = ARRAY[
    'image/jpeg',
    'image/png',
    'image/webp'
  ]::text[]
WHERE id = 'shop-images';

-- ============================================================
-- 8. 飲み友（つながり）+ 投稿の公開範囲
-- ============================================================

ALTER TABLE public.vibe_posts
  ADD COLUMN IF NOT EXISTS audience TEXT NOT NULL DEFAULT 'network';

ALTER TABLE public.vibe_posts
  DROP CONSTRAINT IF EXISTS vibe_posts_audience_check;

ALTER TABLE public.vibe_posts
  ADD CONSTRAINT vibe_posts_audience_check
  CHECK (audience IN ('network', 'buddies'));

CREATE TABLE IF NOT EXISTS public.drink_buddy_links (
  user_a UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  user_b UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  requested_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  responded_at TIMESTAMPTZ,
  PRIMARY KEY (user_a, user_b),
  CHECK (user_a < user_b),
  CHECK (user_a <> user_b)
);

CREATE INDEX IF NOT EXISTS drink_buddy_links_status_idx
  ON public.drink_buddy_links (status);

ALTER TABLE public.drink_buddy_links ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.are_drink_buddies(a UUID, b UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    a IS NOT NULL
    AND b IS NOT NULL
    AND (
      a = b
      OR EXISTS (
        SELECT 1
        FROM public.drink_buddy_links d
        WHERE d.status = 'accepted'
          AND d.user_a = LEAST(a, b)
          AND d.user_b = GREATEST(a, b)
      )
    );
$$;

GRANT EXECUTE ON FUNCTION public.are_drink_buddies(UUID, UUID) TO anon, authenticated;

DROP POLICY IF EXISTS "drink_buddies_select_own" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_select_own" ON public.drink_buddy_links
  FOR SELECT TO authenticated
  USING (auth.uid() = user_a OR auth.uid() = user_b);

DROP POLICY IF EXISTS "drink_buddies_insert_request" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_insert_request" ON public.drink_buddy_links
  FOR INSERT TO authenticated
  WITH CHECK (
    requested_by = auth.uid()
    AND auth.uid() IN (user_a, user_b)
    AND user_a <> user_b
  );

DROP POLICY IF EXISTS "drink_buddies_respond" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_respond" ON public.drink_buddy_links
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_a OR auth.uid() = user_b)
  WITH CHECK (auth.uid() = user_a OR auth.uid() = user_b);

DROP POLICY IF EXISTS "vibe_posts_select_all" ON public.vibe_posts;

DROP POLICY IF EXISTS "vibe_posts_select_anon_network" ON public.vibe_posts;
CREATE POLICY "vibe_posts_select_anon_network" ON public.vibe_posts
  FOR SELECT TO anon
  USING (
    is_guest_post = TRUE
    AND COALESCE(audience, 'network') = 'network'
    AND posted_at <= NOW()
  );

DROP POLICY IF EXISTS "vibe_posts_select_auth_audience" ON public.vibe_posts;
CREATE POLICY "vibe_posts_select_auth_audience" ON public.vibe_posts
  FOR SELECT TO authenticated
  USING (
    is_guest_post = TRUE
    AND posted_at <= NOW()
    AND (
      COALESCE(audience, 'network') = 'network'
      OR author_id = auth.uid()
      OR (
        audience = 'buddies'
        AND author_id IS NOT NULL
        AND public.are_drink_buddies(author_id, auth.uid())
      )
    )
  );

GRANT SELECT ON public.drink_buddy_links TO authenticated;
GRANT INSERT, UPDATE ON public.drink_buddy_links TO authenticated;

-- ============================================================
-- 9. 飲みプロフィール（好きなお酒・強さ・エリア）
-- ============================================================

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

-- ============================================================
-- 9b. 飲み友申請通知 → supabase/drink-buddy-notifications.sql を別途実行
-- ============================================================

-- ============================================================
-- 10. 確認
-- ============================================================

SELECT
  EXISTS (
    SELECT 1
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_name = 'favorite_shops'
  ) AS favorite_shops_ready;
