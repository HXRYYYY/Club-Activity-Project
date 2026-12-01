# INVESTLAB India

An India-focused investment learning simulation. The public app runs a deterministic synthetic market replay: one simulated year takes four minutes and repeats during each 45-minute competition. It is not live market data or an actual historical return series.

## What the app includes

- Simulated Indian stocks and ETFs, changing prices, range-aware portfolio charts, movers, dynamic index illustrations, order history, and educational notes.
- Shared Supabase competition rooms with a server-controlled clock and quotes, virtual trades, participant roster, host controls, and a ranked leaderboard for up to 50 players.
- Equal starting cash of ₹2,50,000 per player. Ranking is portfolio equity (cash plus holdings), then join time.
- Smooth Budget, monsoon, RBI, oil/risk-off, and festive/earnings scenarios. The repeatable path is synthetic and deterministic.

No broker, real money, authorized market feed, or live NSE prices are connected.

## Setup

1. Add the Supabase project URL and public publishable key to GitHub Actions repository variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
2. In Supabase SQL Editor, apply `supabase/schema.sql`, then `supabase/simulation_migration.sql`, then `supabase/final_rules_migration.sql`.
3. In Supabase Authentication → Sign In / Providers, enable anonymous sign-ins. The game asks for a team name and the shared team entry code `BMT`. The code is a simple classroom gate, not strong security; anyone who knows it can enter. Supabase still assigns each device a separate identity for shared rooms.
4. Run `npm install` and `npm run dev` for local development.

Never use a Supabase secret/service-role key in the browser. Only its public publishable key belongs in the site build.

## Links

- Public app: https://hxryyyy.github.io/Club-Activity-Project/
- Player entry: https://hxryyyy.github.io/Club-Activity-Project/?role=player
- Host entry: https://hxryyyy.github.io/Club-Activity-Project/?role=host

GitHub Pages deploys from the public repository when a commit lands on `main`. A player entry opens the join-room flow; a host entry opens the create-room flow. The database enforces actual host permissions.

## Run a competition

1. Each person opens their link, enters a team name and `BMT`, then signs in anonymously on that device.
2. The host creates a room and shares its invite code with players.
3. Players join while the room is waiting. The host starts the 45-minute clock after everyone is ready.
4. The host may pause, resume, or end the match. Orders are whole-unit, virtual buy/sell orders; each participant starts with ₹2,50,000.
5. The leaderboard ranks total equity and the room shows final status when the round ends.

## Limits

The synthetic price path is for education and does not represent real or licensed market data. Supabase Free projects can pause after inactivity and have quotas. GitHub Pages has free-tier limits and is not intended as free hosting for a primarily commercial SaaS product. Check provider limits before a large event or commercial use. A separate-device multi-player acceptance run is still needed before depending on it for a live event.

