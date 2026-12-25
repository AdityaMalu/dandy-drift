// Dandy Drift leaderboard: a small Cloudflare Worker backed by a D1 database.
//
//   GET    /v1/board?world=meadow|any&period=day|week|all   top 10, plus your rank and neighbours
//   POST   /v1/player  {name}                       join, or change your name
//   DELETE /v1/player                               delete your name and every score
//   POST   /v1/score   {world, level, meters, coins, bonus, seconds, age}
//   POST   /v1/report  {pid}                        report a player's name
//   GET    /v1/rewards                              champion prizes you haven't collected
//   POST   /v1/rewards {ids}                        marks prizes as collected
//
// World "any" holds each player's best run over all worlds. Whoever leads it when a
// day or a week ends is that day's or week's champion.
//
// A player is a random secret kept on their device and sent as a Bearer token.
// Only its SHA-256 hash is stored.

import { checkName, nameKey } from "./names.js";

export const WORLDS = ["meadow", "seaside", "snowy", "desert", "candy", "moon"];
const ANY = "any";
const COIN_POINTS = 5;          // must match COIN_POINTS in scripts/game.gd
// Difficulty, as in LEVELS in scripts/catalog.gd: the percentage of the points a run is
// worth, and how much faster than usual it can go.
const LEVELS = {
  easy: { points: 50, pace: 1 },
  medium: { points: 100, pace: 1 },
  hard: { points: 200, pace: 1.2 },
};
const MAX_SPEED = 37.5;         // m/s: the game's 1500 px/s speed cap at 40 px per metre
const MAX_COINS_PER_M = 1.2;    // densest coin pattern the game spawns
const MAX_BONUS_PER_S = 50;     // two perfect bounces a second at the top 25 points each
const MAX_RUN_S = 6 * 3600;
const MAX_AGE_S = 14 * 86400;   // runs played offline can be sent up to two weeks later
const CLOCK_SLACK_S = 30;
const REPORTS_TO_HIDE = 3;
const KEEP_WEEKS = 8;
const DAY = 86400e3;
const SETTLE_MS = 5 * 60e3;     // runs that finish right at midnight get this long to arrive
const TOP = 10;

class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}

const reply = (data, status = 200) => new Response(JSON.stringify(data), {
  status,
  headers: { "content-type": "application/json", "cache-control": "no-store", "access-control-allow-origin": "*" },
});

/** The Monday (UTC) that starts the week containing `ms`, as YYYY-MM-DD. */
export function weekOf(ms) {
  const d = new Date(ms);
  d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7));
  return d.toISOString().slice(0, 10);
}

/** The board key of a UTC day. The prefix keeps it apart from a week's Monday. */
export const dayOf = (ms) => `d:${new Date(ms).toISOString().slice(0, 10)}`;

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
      db.prepare("DELETE FROM awards WHERE player_id = ?").bind(id),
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
  const name = data.level ?? "medium";                      // sent since v1.7
  if (!Object.hasOwn(LEVELS, name)) throw new HttpError(400, "bad_run");
  const level = LEVELS[name];
  if (meters > seconds * MAX_SPEED * level.pace + 60 || coins > meters * MAX_COINS_PER_M + 40
      || bonus > seconds * MAX_BONUS_PER_S * level.pace) {
    throw new HttpError(422, "impossible_run");
  }
  // A run can't take longer than the time since this player's previous one.
  const [[player], [last]] = await readAll(db, [
    db.prepare("SELECT id FROM players WHERE id = ?").bind(id),
    db.prepare("SELECT at FROM last_runs WHERE player_id = ? AND world = ?").bind(id, data.world),
  ]);
  if (!player) throw new HttpError(401, "join_first");
  if (last && (now - last.at) / 1000 < Math.max(seconds - CLOCK_SLACK_S, 1)) throw new HttpError(429, "too_fast");

  const score = Math.floor((meters + coins * COIN_POINTS + bonus) * level.points / 100);
  const at = now - age * 1000;
  const upsert = db.prepare(`
    INSERT INTO scores (world, period, player_id, score, meters, coins, at) VALUES (?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT (world, period, player_id) DO UPDATE
      SET score = excluded.score, meters = excluded.meters, coins = excluded.coins, at = excluded.at
      WHERE excluded.score > scores.score`);
  await db.batch([
    db.prepare(`INSERT INTO last_runs (player_id, world, at) VALUES (?, ?, ?)
      ON CONFLICT (player_id, world) DO UPDATE SET at = excluded.at`).bind(id, data.world, now),
    ...[data.world, ANY].flatMap((world) => ["all", weekOf(at), dayOf(at)].map((period) =>
      upsert.bind(world, period, id, score, meters, coins, at))),
  ]);
  const [week, today] = await Promise.all([
    board(db, id, data.world, "week", now), board(db, id, ANY, "day", now)]);
  return { score, board: week, today: today.me && today.me.rank };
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
  if (!WORLDS.includes(world) && world !== ANY) throw new HttpError(400, "bad_world");
  if (!["day", "week", "all"].includes(which)) throw new HttpError(400, "bad_period");
  const period = which === "all" ? "all" : which === "day" ? dayOf(now) : weekOf(now);

  const [topRows, [{ total }], [mine]] = await readAll(db, [
    db.prepare(`${ROW} ORDER BY s.score DESC, s.at, s.player_id LIMIT ${TOP}`).bind(world, period),
    db.prepare("SELECT COUNT(*) AS total FROM scores WHERE world = ? AND period = ?").bind(world, period),
    db.prepare(`${ROW} AND s.player_id = ?`).bind(world, period, me || ""),
  ]);
  const top = topRows.map((r, i) => publicRow(r, i + 1, me));
  const out = { world, period: which, top, total, me: null, above: null, below: null };
  if (which !== "all") {
    const ends = which === "day" ? Date.parse(period.slice(2)) + DAY : Date.parse(period) + 7 * DAY;
    out.ends_in = Math.max(0, Math.floor((ends - now) / 1000));
  }
  if (which !== "all" && world === ANY) out.champion = await lastChampion(db, me, which, now);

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

// ---------------- champions ----------------

const lastPeriod = (which, now) => which === "day" ? dayOf(now - SETTLE_MS - DAY) : weekOf(now - SETTLE_MS - 7 * DAY);

/** Fixes the champions of the days and weeks that are over. A result never changes
 *  afterwards, even if an older offline run arrives later. */
export async function crown(db, now, days = 1, weeks = 1) {
  const periods = [];
  for (let i = 0; i < days; i++) periods.push(lastPeriod("day", now - i * DAY));
  for (let i = 0; i < weeks; i++) periods.push(lastPeriod("week", now - i * 7 * DAY));
  await db.batch(periods.map((p) => db.prepare(`
    INSERT OR IGNORE INTO awards (period, player_id, score, at)
      SELECT period, player_id, score, ?1 FROM scores WHERE world = '${ANY}' AND period = ?2
      ORDER BY score DESC, at, player_id LIMIT 1`).bind(now, p)));
}

async function lastChampion(db, me, which, now) {
  await crown(db, now);
  const r = await db.prepare(`SELECT a.score, a.at, a.player_id, p.pid, p.name, p.hidden
    FROM awards a JOIN players p ON p.id = a.player_id WHERE a.period = ?`).bind(lastPeriod(which, now)).first();
  if (!r) return null;
  const { name, score, me: mine } = publicRow(r, 1, me);
  return { name, score, me: mine };
}

async function rewards(db, id, now) {
  await requirePlayer(db, id);
  await crown(db, now);
  const { results } = await db.prepare("SELECT period, score FROM awards WHERE player_id = ? AND claimed = 0 ORDER BY at, period")
    .bind(id).all();
  return { rewards: results.map((r) => ({
    id: r.period, kind: r.period.startsWith("d:") ? "day" : "week", date: r.period.replace("d:", ""), score: r.score })) };
}

async function claimRewards(db, id, data) {
  await requirePlayer(db, id);
  if (!Array.isArray(data.ids) || !data.ids.length || data.ids.length > 20 || data.ids.some((x) => typeof x !== "string")) {
    throw new HttpError(400, "bad_claim");
  }
  await db.batch(data.ids.map((p) =>
    db.prepare("UPDATE awards SET claimed = 1 WHERE period = ? AND player_id = ?").bind(p, id)));
  return { claimed: true };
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
    case "GET /v1/rewards": return rewards(db, id, now);
    case "POST /v1/rewards": return claimRewards(db, id, await body(request));
    default: throw new HttpError(404, "not_found");
  }
}

/** Removes daily and weekly boards nobody can open any more, and very old prizes. */
export async function cleanUp(db, now) {
  const old = now - KEEP_WEEKS * 7 * DAY;
  await db.batch([
    db.prepare("DELETE FROM scores WHERE period GLOB '[0-9]*' AND period < ?").bind(weekOf(old)),
    db.prepare("DELETE FROM scores WHERE period GLOB 'd:*' AND period < ?").bind(dayOf(old)),
    db.prepare("DELETE FROM awards WHERE at < ?").bind(old),
  ]);
}

// Browsers ask first whether another site (the web version of the game) may call this
// server. Any site may: players prove who they are with their secret, never with cookies.
const PREFLIGHT = {
  "access-control-allow-origin": "*",
  "access-control-allow-methods": "GET, POST, DELETE",
  "access-control-allow-headers": "authorization, content-type",
  "access-control-max-age": "86400",
};

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: PREFLIGHT });
    try {
      return reply(await route(request, env, env.NOW ? env.NOW() : Date.now()));
    } catch (e) {
      if (e instanceof HttpError) return reply({ error: e.code }, e.status);
      console.error(e);
      return reply({ error: "server_error" }, 500);
    }
  },
  async scheduled(_event, env) {
    await crown(env.DB, Date.now(), 3, 2);  // a few extra, in case an earlier night was missed
    await cleanUp(env.DB, Date.now());
  },
};
