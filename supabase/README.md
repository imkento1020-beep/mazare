# Supabase SQL ファイル

このディレクトリの `.sql`（`migrations/` と `audit/` を除く）は、これまで **SQL Editor で手動適用** してきた変更の記録です。リポジトリだけでは本番に何が適用済みかは分かりません。適用前に必ず内容を読み、ダッシュボードのスキーマと突き合わせてください。

新規の DB 変更は、将来 `supabase/migrations/` と CLI で管理する方針です（手順は `docs/DB_MIGRATIONS.md`）。

`supabase/dev-only/` は **本番では絶対に実行しない** 開発用スクリプトです。

`supabase/audit/rls-audit.sql` は読み取り専用の RLS 監査用です。