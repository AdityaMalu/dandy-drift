// Dandy Drift leaderboard: a small Cloudflare Worker backed by a D1 database.
//
//   GET    /v1/board?world=meadow&period=week|all   top 10, plus your rank and neighbours
//   POST   /v1/player  {name}                       join, or change your name
//   DELETE /v1/player                               delete your name and every score
//   POST   /v1/score   {world, meters, coins, bonus, seconds, age}
//   POST   /v1/report  {pid}                        report a player's name
//
// A player is a random secret kept on their device and sent as a Bearer token.
// Only its SHA-256 hash is stored.

import { checkName, nameKey } from "./names.js";

export const WORLDS = ["meadow", "seaside", "snowy"];
const COIN_POINTS = 5;          // must match COIN_POINTS in scripts/game.gd
const MAX_SPEED = 37.5;         // m/s: the game's 1500 px/s speed cap at 40 px per metre
const MAX_COINS_PER_M = 1.2;    // densest coin pattern the game spawns
const MAX_BONUS_PER_S = 50;     // two perfect bounces a second at the top 25 points each
const MAX_RUN_S = 6 * 3600;
const MAX_AGE_S = 14 * 86400;   // runs played offline can be sent up to two weeks later
const CLOCK_SLACK_S = 30;
const REPORTS_TO_HIDE = 3;
const KEEP_WEEKS = 8;
const TOP = 10;

class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}

const reply = (data, status = 200) => new Response(JSON.stringify(data), {
  status,
  headers: { "content-type": "application/json", "cache-control": "no-store" },
});

/** The Monday (UTC) that starts the week containing `ms`, as YYYY-MM-DD. */
export function weekOf(ms) {
  const d = new Date(ms);
  d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7));
  return d.toISOString().slice(0, 10);
}

const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");

async function playerId(request) {
  const m = /^Bearer ([0-9a-f]{64})$/.exec(request.headers.get("authorization") || "");
  if (!m) return null;
  return hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(m[1])));
}

async function body(request) {
  const text = await request.text();
  if (text.length > 1024) throw new HttpError(413, "too_big");
  let data;
  try { data = JSON.parse(text); } catch { throw new HttpError(400, "bad_json"); }
  if (data === null || typeof data !== "object" || Array.isArray(data)) throw new HttpError(400, "bad_json");
  return data;
}

const getPlayer = (db, id) => db.prepare("SELECT * FROM players WHERE id = ?").bind(id).first();

/** Runs several reads in one trip to the database, which may be far away. */
const readAll = async (db, statements) => (await db.batch(statements)).map((r) => r.results);

async function requirePlayer(db, id) {
  const player = id && await getPlayer(db, id);
  if (!player) throw new HttpError(401, "join_first");
  return player;
}

function wholeNumber(v, max) {
  if (!Number.isInteger(v) || v < 0 || v > max) throw new HttpError(400, "bad_run");
  return v;
}

// ---------------- players ----------------

async function setPlayer(db, id, data, now) {
  if (!id) throw new HttpError(401, "bad_token");
  const { name, error } = checkName(data.name);
  if (error) throw new HttpError(422, error);
  const key = nameKey(name);
  const owner = await db.prepare("SELECT id FROM players WHERE name_key = ?").bind(key).first();
  if (owner && owner.id !== id) throw new HttpError(409, "name_taken");

  const player = await getPlayer(db, id);
  try {
    if (!player) {
      const pid = hex(crypto.getRandomValues(new Uint8Array(8)));
      await db.prepare("INSERT INTO players (id, pid, name, name_key, created) VALUES (?, ?, ?, ?, ?)")
        .bind(id, pid, name, key, now).run();
    } else if (player.name_key === key) {
      // Same name with different capitals or spaces: a hidden name stays hidden.
      await db.prepare("UPDATE players SET name = ? WHERE id = ?").bind(name, id).run();
    } else {
      await db.batch([
        db.prepare("UPDATE players SET name = ?, name_key = ?, hidden = 0 WHERE id = ?").bind(name, key, id),
        db.prepare("DELETE FROM reports WHERE pid = ?").bind(player.pid),
      ]);
    }
  } catch (e) {
    // Two players grabbing the same name at the same moment.
    if (/UNIQUE/i.test(String(e))) throw new HttpError(409, "name_taken");
    throw e;
  }
  return { name };
}

async function deletePlayer(db, id) {
  const player = id && await getPlayer(db, id);
  if (player) {
    await db.batch([
      db.prepare("DELETE FROM scores WHERE player_id = ?").bind(id),
      db.prepare("DELETE FROM last_runs WHERE player_id = ?").bind(id),
      db.prepare("DELETE FROM reports WHERE pid = ? OR reporter = ?").bind(player.pid, id),
      db.prepare("DELETE FROM players WHERE id = ?").bind(id),
    ]);
  }
  return { deleted: true };
}

async function report(db, id, data, now) {
  const me = await requirePlayer(db, id);
  if (typeof data.pid !== "string") throw new HttpError(400, "bad_report");
  const target = await db.prepare("SELECT pid FROM players WHERE pid = ?").bind(data.pid).first();
  if (!target || target.pid === me.pid) throw new HttpError(400, "bad_report");
  await db.prepare("INSERT OR IGNORE INTO reports (pid, reporter, at) VALUES (?, ?, ?)").bind(target.pid, id, now).run();
  const { n } = await db.prepare("SELECT COUNT(*) AS n FROM reports WHERE pid = ?").bind(target.pid).first();
  if (n >= REPORTS_TO_HIDE) {
    await db.prepare("UPDATE players SET hidden = 1 WHERE pid = ?").bind(target.pid).run();
  }
  return { reported: true };
}

// ---------------- scores ----------------

async function addScore(db, id, data, now) {
  if (!id) throw new HttpError(401, "join_first");
  if (!WORLDS.includes(data.world)) throw new HttpError(400, "bad_world");
  const seconds = wholeNumber(data.seconds, MAX_RUN_S);
  const meters = wholeNumber(data.meters, 10_000_000);
  const coins = wholeNumber(data.coins, 10_000_000);
  const bonus = wholeNumber(data.bonus ?? 0, 10_000_000);  // perfect bounces, since v1.4
  const age = wholeNumber(data.age ?? 0, MAX_AGE_S);
  if (meters > seconds * MAX_SPEED + 60 || coins > meters * MAX_COINS_PER_M + 40
      || bonus > seconds * MAX_BONUS_PER_S) {
    throw new HttpError(422, "impossible_run");
  }
  // A run can't take longer than the time since this player's previous one.
  const [[player], [last]] = await readAll(db, [
    db.prepare("SELECT id FROM players WHERE id = ?").bind(id),
    db.prepare("SELECT at FROM last_runs WHERE player_id = ? AND world = ?").bind(id, data.world),
  ]);
  if (!player) throw new HttpError(401, "join_first");
  if (last && (now - last.at) / 1000 < Math.max(seconds - CLOCK_SLACK_S, 1)) throw new HttpError(429, "too_fast");

  const score = meters + coins * COIN_POINTS + bonus;
  const at = now - age * 1000;
  const upsert = db.prepare(`
    INSERT INTO scores (world, period, player_id, score, meters, coins, at) VALUES (?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT (world, period, player_id) DO UPDATE
      SET score = excluded.score, meters = excluded.meters, coins = excluded.coins, at = excluded.at
      WHERE excluded.score > scores.score`);
  await db.batch([
    db.prepare(`INSERT INTO last_runs (player_id, world, at) VALUES (?, ?, ?)
      ON CONFLICT (player_id, world) DO UPDATE SET at = excluded.at`).bind(id, data.world, now),
    upsert.bind(data.world, "all", id, score, meters, coins, at),
    upsert.bind(data.world, weekOf(at), id, score, meters, coins, at),
  ]);
  return { score, board: await board(db, id, data.world, "week", now) };
}

const ROW = `SELECT s.score, s.meters, s.at, s.player_id, p.pid, p.name, p.hidden
  FROM scores s JOIN players p ON p.id = s.player_id WHERE s.world = ? AND s.period = ?`;

function publicRow(r, rank, me) {
  const mine = r.player_id === me;
  return {
    rank, pid: r.pid, score: r.score, meters: r.meters, me: mine,
    name: r.hidden && !mine ? `Dandy ${r.pid.slice(0, 4)}` : r.name,
  };
}

async function board(db, me, world, which, now) {
  if (!WORLDS.includes(world)) throw new HttpError(400, "bad_world");
  if (which !== "week" && which !== "all") throw new HttpError(400, "bad_period");
  const period = which === "all" ? "all" : weekOf(now);

  const [topRows, [{ total }], [mine]] = await readAll(db, [
    db.prepare(`${ROW} ORDER BY s.score DESC, s.at, s.player_id LIMIT ${TOP}`).bind(world, period),
    db.prepare("SELECT COUNT(*) AS total FROM scores WHERE world = ? AND period = ?").bind(world, period),
    db.prepare(`${ROW} AND s.player_id = ?`).bind(world, period, me || ""),
  ]);
  const top = topRows.map((r, i) => publicRow(r, i + 1, me));
  const out = { world, period: which, top, total, me: null, above: null, below: null };
  if (which === "week") out.ends_in = Math.max(0, Math.floor((Date.parse(period) + 7 * 86400e3 - now) / 1000));

  if (!mine) return out;
  const key = [mine.score, mine.at, mine.player_id];
  const better = "(s.score > ?3 OR (s.score = ?3 AND (s.at < ?4 OR (s.at = ?4 AND s.player_id < ?5))))";
  const worse = "(s.score < ?3 OR (s.score = ?3 AND (s.at > ?4 OR (s.at = ?4 AND s.player_id > ?5))))";
  const row = ROW.replace("s.world = ?", "s.world = ?1").replace("s.period = ?", "s.period = ?2");
  const [[{ n }], [above], [below]] = await readAll(db, [
    db.prepare(`SELECT COUNT(*) AS n FROM scores s WHERE s.world = ?1 AND s.period = ?2 AND ${better}`),
    db.prepare(`${row} AND ${better} ORDER BY s.score, s.at DESC, s.player_id DESC LIMIT 1`),
    db.prepare(`${row} AND ${worse} ORDER BY s.score DESC, s.at, s.player_id LIMIT 1`),
  ].map((q) => q.bind(world, period, ...key)));
  const rank = n + 1;
  out.me = { ...publicRow(mine, rank, me), hidden: !!mine.hidden };
  if (above) out.above = publicRow(above, rank - 1, me);
  if (below) out.below = publicRow(below, rank + 1, me);
  return out;
}

// ---------------- entry points ----------------

async function route(request, env, now) {
  const url = new URL(request.url);
  const db = env.DB;
  if (env.LIMITER && request.method !== "GET") {
    const ip = request.headers.get("cf-connecting-ip") || "unknown";
    const { success } = await env.LIMITER.limit({ key: ip });
    if (!success) throw new HttpError(429, "slow_down");
  }
  const id = await playerId(request);
  switch (`${request.method} ${url.pathname}`) {
    case "GET /v1/board":
      return board(db, id, url.searchParams.get("world"), url.searchParams.get("period") || "week", now);
    case "POST /v1/player": return setPlayer(db, id, await body(request), now);
    case "DELETE /v1/player": return deletePlayer(db, id);
    case "POST /v1/score": return addScore(db, id, await body(request), now);
    case "POST /v1/report": return report(db, id, await body(request), now);
    default: throw new HttpError(404, "not_found");
  }
}

/** Removes weekly boards nobody can open any more. */
export async function cleanUp(db, now) {
  await db.prepare("DELETE FROM scores WHERE period <> 'all' AND period < ?")
    .bind(weekOf(now - KEEP_WEEKS * 7 * 86400e3)).run();
}

export default {
  async fetch(request, env) {
    try {
      return reply(await route(request, env, env.NOW ? env.NOW() : Date.now()));
    } catch (e) {
      if (e instanceof HttpError) return reply({ error: e.code }, e.status);
      console.error(e);
      return reply({ error: "server_error" }, 500);
    }
  },
  async scheduled(_event, env) { await cleanUp(env.DB, Date.now()); },
};
