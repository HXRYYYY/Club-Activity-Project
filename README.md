# INVESTLAB India

An India-focused investment learning simulation. The public app runs a deterministic, synthetic market replay: one simulated year takes four minutes, replayed smoothly and repeatedly through each 45-minute competition. It is not live market data and does not reproduce or claim to reproduce actual historical returns.

## Included

- React/Vite app with overview, simulated Indian instruments, portfolio, competition rooms, and lessons.
- Supabase email/password authentication, row-level security, and server-side functions for room joins, host controls, simulated quotes, orders, portfolio valuation, and leaderboard.
- Competition rooms support up to 50 players. The market replay is anchored to the server clock for shared rooms, and trades use the same server-calculated quote shown to players.
- Scenarios include Budget/infrastructure, monsoon/rural demand, RBI policy, a global risk-off/oil event, and festive demand/earnings. Their effects are smooth and moderate, not random microsecond jumps.
- No broker connection, real money, authorized data feed, or live NSE quotes.

## Local setup

1. Install Node.js 20 or newer.
2. Copy `.env.example` to `.env` and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
3. Run `npm install` then `npm run dev`.
4. In a fresh Supabase project, apply `supabase/schema.sql`, then `supabase/simulation_migration.sql` in the SQL editor.

Never put a Supabase service-role key in browser configuration. Only the public anon/publishable key belongs in `VITE_` variables.

## Public deployment

Live site: https://hxryyyy.github.io/Club-Activity-Project/

GitHub Pages builds from the public repository via `.github/workflows/pages.yml`. Pushes to `main` trigger a build and deployment. GitHub Actions repository variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` are used during the build.

## Start a match

1. Each player creates a Supabase account and signs in.
2. A host creates a competition and shares the invite code.
3. Players join before the host starts the match.
4. The host starts the 45-minute match. It can be paused and resumed; elapsed time is retained.
5. The market follows the same one-year replay every four minutes. Prices and market events are synthetic, deterministic, and identical across players in a room. Orders execute at the server-calculated price.

The separate-account room, trade, and leaderboard flow still needs a live multi-account acceptance run before relying on it for an event.

## Limits and disclaimers

The market path is original simulated data for learning; it is not an authorized market data source and should not be presented as real historical data. No investment advice is provided.

GitHub Pages is available for public repositories on GitHub Free. GitHub documents a recommended 1 GB source repository, a 1 GB published-site maximum, and a soft 100 GB/month bandwidth limit. Its terms do not allow Pages as free hosting for a primarily commercial SaaS business. Supabase Free projects may pause after seven days of low activity and have plan quotas. Check current provider limits before an event or commercial launch.

