# DB マイグレーション（準備中）

本番 DB への変更は現状 **Supabase SQL Editor で `supabase/*.sql` を手動適用** しています。適用済みかはダッシュボードで確認してください。

## Supabase CLI で本番スキーマを取り込む（初回のみ・本番に書き込まない）

```bash
npx supabase login
npx supabase link --project-ref <project-ref>
npx supabase db pull
```

生成された `supabase/migrations/` をリポジトリにコミットし、以降のスキーマ変更は新しいタイムスタンプ付きファイルを `supabase/migrations/` に追加してから `supabase db push`（ステージングで検証後）を使います。

**注意:** `db pull` / `db push` を本番で実行する前に、必ずバックアップとステージング検証を行ってください。このドキュメントは手順のメモであり、自動実行はしません。