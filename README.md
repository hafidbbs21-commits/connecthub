# ConnectHub
Next.js 14 (App Router) + TypeScript + Tailwind + Supabase (Postgres, Auth, Realtime, Storage).

## Setup
1. Create a project at supabase.com. Copy `.env.example` to `.env.local` and fill in the URL and anon key (Project Settings → API).
   `SUPABASE_SERVICE_ROLE_KEY` is server-only; never expose it to the browser.
2. SQL editor → run `supabase/migrations/0001_schema.sql`.
3. Auth → Providers → Email: enable "Confirm email". Auth → URL Configuration: add `http://localhost:3000/auth/callback`.
4. `npm install && npm run dev`, then open http://localhost:3000.
5. To make yourself admin: `update profiles set role='admin' where username='your_username';`

## Architecture
- Browser talks to Supabase with the anon key; every table is protected by RLS (see schema), so authorization lives in the database.
- Server Actions validate input with zod, then rely on RLS as the second check.
- Realtime: subscribe to `posts`, `messages`, `notifications`. Presence/typing use a Realtime channel per conversation.
- Files: `media` (public) and `chat-files` (private) buckets; uploads only into `<user-id>/...` folders.

## Status
Done: schema + RLS, auth (register, login, verify, reset), route protection, publish + read feed.
Next: images/likes/comments/replies, profiles + friends, groups, messaging, notifications, search, admin, dark-mode toggle.

## Deploy to Cloudflare Workers (OpenNext)
Uses `@opennextjs/cloudflare@1.15.1`, the last release that supports Next.js 14. Newer releases need Next 15.5+.
- Local preview: `npm run preview`. Manual deploy: `npm run deploy` (after `npx wrangler login`).
- Cloudflare Workers Builds (Git integration): Build command `npx opennextjs-cloudflare build`, Deploy command `npx wrangler deploy`.
- Add `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` as **build variables** and as runtime variables. Add `SUPABASE_SERVICE_ROLE_KEY` as a runtime **secret** only.
- Add your deployed URL + `/auth/callback` to Supabase Auth → URL Configuration.
