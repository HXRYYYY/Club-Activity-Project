# INVESTLAB India

An India-focused virtual investing game. Players explore an illustrative NSE-style market, manage virtual portfolios, and learn investing through practice. The live site is [INVESTLAB](https://hxryyyy.github.io/Club-Activity-Project/).

## Included

- React/Vite app with overview, markets, portfolio, competition rooms, and starter lessons.
- Supabase email/password authentication and a database schema with row-level security.
- Database RPCs for secure room joins (up to 50 players), atomic practice orders, and shared leaderboards.
- No broker connection, real money, or live market data. Instrument and index values are illustrative.

## Local setup

1. Install Node.js 20 or newer.
2. Copy `.env.example` to `.env` and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
3. Run `npm install` then `npm run dev`.
4. For a new Supabase project, apply `supabase/schema.sql` in the SQL editor and add the site URL to Auth's allowed redirect URLs.

Never put a Supabase service-role key in the browser. Only the project's public anon/publishable key belongs in `VITE_` variables.

## Hosting and configuration

The public site is deployed with GitHub Pages from this public repository via `.github/workflows/pages.yml`. Pushes to `main` trigger a build and deployment. The workflow uses repository Actions variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. For another Supabase project, update those variables and apply the schema there.

GitHub Pages hosting is available for public repositories on GitHub Free; usage limits and terms still apply. GitHub's guidance includes a recommended 1 GB published site, a soft 100 GB/month bandwidth limit, and 10 builds/hour for GitHub Actions deployments. Check current Pages documentation before sustained or commercial use.

Supabase Free imposes limits on database size, monthly active users, Realtime connections, and message volume. Free projects may pause after inactivity and do not include automatic backups. Verify current limits in Supabase's pricing and platform documentation. The app refreshes shared room state by polling, so actual usage depends on player activity.

## Playing

1. Open the live site and create an account with email and password.
2. Confirm the email if Supabase requests it, then sign in.
3. One player creates a competition room and shares its code.
4. Other signed-in players join with that code; the host can start or pause the room.
5. Place virtual orders and review the shared standings.

A separate-account room, order, and leaderboard session has not yet been run, so verify those flows before relying on them for a live event.

Prices and returns are educational simulation only. They are not investment advice or live quotes.
