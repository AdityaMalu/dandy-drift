-- Run once on a database that was in use before v1.5, after schema.sql:
-- fills the "all worlds" boards from the scores already there. Safe to run again.
INSERT OR IGNORE INTO scores (world, period, player_id, score, meters, coins, at)
  SELECT 'any', period, player_id, MAX(score), meters, coins, at FROM scores
  WHERE world <> 'any' GROUP BY period, player_id;
