-- Dandy Drift leaderboard (Cloudflare D1 / SQLite).

CREATE TABLE IF NOT EXISTS players (
  id        TEXT PRIMARY KEY,            -- SHA-256 of the secret kept on the player's device
  pid       TEXT NOT NULL UNIQUE,        -- random public id, only used for reporting a name
  name      TEXT NOT NULL,
  name_key  TEXT NOT NULL UNIQUE,        -- lower case, no spaces: stops look-alike duplicates
  hidden    INTEGER NOT NULL DEFAULT 0,  -- 1 = name hidden after reports
  created   INTEGER NOT NULL
);

-- One row per player, world and board. period is 'all', the Monday (UTC) of a week, or
-- 'd:' and a day. World 'any' is the player's best run over all worlds.
CREATE TABLE IF NOT EXISTS scores (
  world     TEXT NOT NULL,
  period    TEXT NOT NULL,
  player_id TEXT NOT NULL,
  score     INTEGER NOT NULL,
  meters    INTEGER NOT NULL,
  coins     INTEGER NOT NULL,
  at        INTEGER NOT NULL,
  PRIMARY KEY (world, period, player_id)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS scores_rank ON scores (world, period, score DESC, at, player_id);
CREATE INDEX IF NOT EXISTS scores_player ON scores (player_id);

-- When each player last sent a run, for the "that was too fast" check.
CREATE TABLE IF NOT EXISTS last_runs (
  player_id TEXT NOT NULL,
  world     TEXT NOT NULL,
  at        INTEGER NOT NULL,
  PRIMARY KEY (player_id, world)
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS reports (
  pid       TEXT NOT NULL,
  reporter  TEXT NOT NULL,
  at        INTEGER NOT NULL,
  PRIMARY KEY (pid, reporter)
) WITHOUT ROWID;

-- The champion of each finished day and week, fixed once it is over.
CREATE TABLE IF NOT EXISTS awards (
  period    TEXT PRIMARY KEY,
  player_id TEXT NOT NULL,
  score     INTEGER NOT NULL,
  at        INTEGER NOT NULL,            -- when it was decided
  claimed   INTEGER NOT NULL DEFAULT 0   -- 1 = the player has collected the prize
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS awards_player ON awards (player_id);
