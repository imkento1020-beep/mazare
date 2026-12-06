<!-- BEGIN:nextjs-agent-rules -->
# This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` before writing any code. Heed deprecation notices.
<!-- END:nextjs-agent-rules -->

## Database changes

- Add new schema as **new** files under `supabase/` or `supabase/migrations/`; do not rewrite existing `supabase/*.sql` history files.
- Enable RLS and policies on new tables. Do not drop or replace existing policies (e.g. `vibe_posts_select_all`) without explicit approval.
- SQL is applied manually in Supabase SQL Editor unless the team adopts CLI migrations (`docs/DB_MIGRATIONS.md`).
