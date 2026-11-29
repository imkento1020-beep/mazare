-- 飲み友（相互承認のつながり）+ 投稿の公開範囲
-- Supabase Dashboard → SQL Editor で実行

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

-- 飲み友リンク: 当事者のみ閲覧
DROP POLICY IF EXISTS "drink_buddies_select_own" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_select_own" ON public.drink_buddy_links
  FOR SELECT TO authenticated
  USING (auth.uid() = user_a OR auth.uid() = user_b);

-- 申請作成（自分が requester）
DROP POLICY IF EXISTS "drink_buddies_insert_request" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_insert_request" ON public.drink_buddy_links
  FOR INSERT TO authenticated
  WITH CHECK (
    requested_by = auth.uid()
    AND auth.uid() IN (user_a, user_b)
    AND user_a <> user_b
  );

-- 受け手のみ承諾・辞退
DROP POLICY IF EXISTS "drink_buddies_respond" ON public.drink_buddy_links;
CREATE POLICY "drink_buddies_respond" ON public.drink_buddy_links
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_a OR auth.uid() = user_b)
  WITH CHECK (auth.uid() = user_a OR auth.uid() = user_b);

-- vibe_posts: 公開範囲に応じた閲覧（既存の全公開ポリシーを置き換え）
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