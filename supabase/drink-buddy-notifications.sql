-- 飲み友申請の通知
-- 前提: notifications.sql / drink-buddies.sql 済み

CREATE OR REPLACE FUNCTION public.notify_drink_buddy_requested(
  p_user_a UUID,
  p_user_b UUID
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.drink_buddy_links%ROWTYPE;
  v_to UUID;
  v_from_name TEXT;
BEGIN
  SELECT * INTO v_row
  FROM public.drink_buddy_links
  WHERE user_a = p_user_a AND user_b = p_user_b;

  IF NOT FOUND OR v_row.status IS DISTINCT FROM 'pending' THEN
    RETURN;
  END IF;

  IF v_row.requested_by = v_row.user_a THEN
    v_to := v_row.user_b;
  ELSE
    v_to := v_row.user_a;
  END IF;

  IF v_row.requested_by IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  SELECT COALESCE(NULLIF(trim(p.display_name), ''), 'ゲスト')
  INTO v_from_name
  FROM public.profiles p
  WHERE p.id = v_row.requested_by;

  INSERT INTO public.notifications (user_id, type, title, body, href, metadata)
  VALUES (
    v_to,
    'drink_buddy_request',
    '飲み友申請が届きました',
    v_from_name || 'さんから飲み友申請',
    '/mypage',
    jsonb_build_object(
      'user_a', v_row.user_a,
      'user_b', v_row.user_b,
      'from_user_id', v_row.requested_by
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.notify_drink_buddy_requested(UUID, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.notify_drink_buddy_requested(UUID, UUID) TO authenticated;