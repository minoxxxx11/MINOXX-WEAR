# MINOX.WEAR — Phase 1
1. Create a free project at supabase.com.
2. SQL Editor → paste and run `supabase/schema.sql`.
3. Copy `.env.example` to `.env.local` and fill in the keys (Project Settings → API).
4. Register an account on the site, then in SQL run:
   `update profiles set role='admin' where id = '<your user id>';`
   (No admin password is ever stored in code.)
5. `npm install && npm run dev`
