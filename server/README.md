# Dandy Drift leaderboard server

A small [Cloudflare Worker](https://developers.cloudflare.com/workers/) with a D1 (SQLite) database.

## Try it locally (only needs Node.js 24+)
```bash
node dev/dev.mjs --seed      # http://127.0.0.1:8787 with 40 sample players
npm test                     # server tests
```
Then start the game with `godot --path .. -- --server=http://127.0.0.1:8787`.

## Deploy
You need a free Cloudflare account.
```bash
npx wrangler login
npx wrangler d1 create dandy-drift          # copy the database_id into wrangler.toml
npx wrangler d1 execute dandy-drift --remote --file schema.sql
npx wrangler deploy                          # prints the server's address
```
Updating a server from before game version 1.5: run `schema.sql` again (it only adds what is missing), then `migrations/v1.5.sql` the same way, then deploy.
Put that address in `SERVER_URL` in `scripts/online.gd` and release a new version of the game.

## Cheating and rude names
- The server works out each score itself and refuses runs that are faster, richer or sent sooner than the game allows. The game is open source, so a determined cheater can still send a believable fake.
- Names are checked against a word list (`src/names.js`). After 3 different players report a name, it is hidden until the player picks a new one.
- To remove a player by hand:
```bash
npx wrangler d1 execute dandy-drift --remote --command "DELETE FROM scores WHERE player_id = (SELECT id FROM players WHERE name = 'NAME')"
```
