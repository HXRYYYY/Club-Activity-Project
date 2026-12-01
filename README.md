# INVESTLAB India

An India-focused virtual investing game. Players explore a simulated NSE-style watchlist, manage virtual portfolios, and learn the basics of markets. The project is being prepared for a shared Supabase backend; until that backend is connected and validated, rooms and trades remain browser-local demos and are not multiplayer.

## What is included

- React/Vite application with overview, simulated market list, portfolio, room screens, and starter lessons.
- Supabase email/password authentication wiring and database schema with row-level security.
- Database RPCs for room-code join (capacity is capped at 50) and atomic practice orders.
- No broker connection, real money, or real market data. Instrument prices are illustrative seeded values.

## Local setup

1. Install Node.js 20 or newer.
2. Run `npm install` and `npm run dev`.
3. Create `.env` from `.env.example` when a Supabase project is connected.
4. Apply `supabase/schema.sql` in the Supabase SQL editor.

Never put a Supabase service-role key in the browser. Only the project's public anon/publishable key belongs in the `VITE_` environment variables.

## Deployment

Cloudflare Pages supports Git deployments on the Free plan. Set the build command to `npm run build`, the output directory to `dist`, and add `VITE_SUPABASE_URL` plus `VITE_SUPABASE_ANON_KEY` as build environment variables after Supabase is configured. Static asset requests are free and unlimited; free Pages limits currently include 500 builds per month, one concurrent build, 20,000 files per site, and a 25 MiB per-file cap. Function traffic has separate Workers quotas. Review current provider documentation before launch.

Vercel Hobby is free for personal, non-commercial use only. Because this app is intended to be shared with players, do not deploy it there unless its use qualifies or you move to a paid plan.

Supabase Free currently includes 500 MB database, 50,000 monthly active users, 200 concurrent Realtime connections, and 2 million Realtime messages per month. Free projects can pause after a week of low activity and do not include automatic backups. This is suitable for trying the game with up to 50 participants, not a reliability guarantee.

## Production work still required

- Connect and configure the Supabase project, run the schema, configure Auth redirect URLs, and test signup, invite codes, secure joins, trades, and realtime leaderboard updates from separate accounts.
- Connect the chosen host to GitHub and publish a deployment; add the public Supabase project URL/key in the host's build environment.
- Replace seeded prices with a suitable data feed and verify its redistribution/display rights, or keep labeling them as simulated.
- Set privacy/terms and competition rules before inviting the public.

