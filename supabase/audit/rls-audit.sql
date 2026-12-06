-- 読み取り専用: public スキーマの RLS 状態を確認（変更しない）

WITH tables AS (
  SELECT
    c.oid,
    c.relname AS table_name,
    c.relrowsecurity AS rls_enabled,
    (SELECT count(*)::int FROM pg_policy pol WHERE pol.polrelid = c.oid) AS policy_count
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public'
    AND c.relkind = 'r'
),
anon_writes AS (
  SELECT DISTINCT
    table_name
  FROM information_schema.role_table_grants
  WHERE grantee = 'anon'
    AND table_schema = 'public'
    AND privilege_type IN ('INSERT', 'UPDATE', 'DELETE')
)
SELECT
  t.table_name,
  t.rls_enabled,
  t.policy_count,
  CASE
    WHEN NOT t.rls_enabled THEN 'RLS_OFF'
    WHEN t.policy_count = 0 THEN 'NO_POLICIES'
    ELSE 'OK'
  END AS health,
  EXISTS (SELECT 1 FROM anon_writes a WHERE a.table_name = t.table_name) AS anon_has_write_grant
FROM tables t
ORDER BY
  CASE
    WHEN NOT t.rls_enabled THEN 0
    WHEN t.policy_count = 0 THEN 1
    ELSE 2
  END,
  t.table_name;

-- ポリシー一覧
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;