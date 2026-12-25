import test from "node:test";
import assert from "node:assert/strict";
import worker, { weekOf, dayOf, crown, cleanUp } from "../src/worker.js";
import { checkName } from "../src/names.js";
import { readFileSync } from "node:fs";
import { openDb } from "../dev/d1.mjs";

const T0 = Date.parse("2026-12-23T12:00:00Z"); // a Wednesday
function setup() {
  const env = { DB: openDb(), now: T0, NOW: () => env.now };
  const call = async (method, path, who, data) => {
    const headers = who === null ? {} : { authorization: `Bearer ${who.toString(16).padStart(64, "0")}` };
    const r = await worker.fetch(new Request(`http://x${path}`, { method, headers, body: data && JSON.stringify(data) }), env);
    return { status: r.status, ...(await r.json()) };
  };
  const join = (who, name) => call("POST", "/v1/player", who, { name });
  const run = (who, meters, extra = {}) => call("POST", "/v1/score", who, { world: "meadow", meters, coins: 0, seconds: 300, ...extra });
  const board = (who, period = "week", world = "meadow") => call("GET", `/v1/board?world=${world}&period=${period}`, who);
  return { env, call, join, run, board };
}

test("week starts on Monday, UTC", () => {
  assert.equal(weekOf(T0), "2026-12-21");
  assert.equal(weekOf(Date.parse("2026-12-21T00:00:00Z")), "2026-12-21");
  assert.equal(weekOf(Date.parse("2026-12-27T23:59:59Z")), "2026-12-21");
  assert.equal(weekOf(Date.parse("2027-01-01T00:00:00Z")), "2026-12-28");
});

test("names: good, badly formed and rude", () => {
  for (const n of ["Aditya", "Breezy Clover 17", "cool_cat-9", "Scunthorpe", "Classic Bass", "Dickens", "Assam Tea", "Cocktail",
    "Nigam", "Nigeria Fan", "Nazim", "Nazia", "Brandi", "Therapist", "Aaditya", "Shital", "Dikshit", "Melody", "Harshit", "Akshit 7", "Rakshit"]) {
    assert.equal(checkName(n).name, n, n);
  }
  assert.equal(checkName("  Two   Spaces ").name, "Two Spaces");
  for (const n of ["ab", "", "a".repeat(17), "a - _"]) assert.equal(checkName(n).error, "name_length", n);
  for (const n of ["12345", "me@mail.com", "<b>hi</b>", "नमस्ते", "call 9876543210", null, 7]) assert.equal(checkName(n).error, "name_invalid", String(n));
  for (const n of ["Sh1t head", "f u c k", "FUUUCK", "big a55", "Admin", "b1tch3s", "wh0re", "n1ggger", "xXPornXx", "bullsh1t", "shithead99"]) assert.equal(checkName(n).error, "name_blocked", n);
});

test("joining, renaming and taken names", async () => {
  const { join } = setup();
  assert.equal((await join(1, "Sunny")).name, "Sunny");
  assert.deepEqual(await join(2, "S u n n y"), { status: 409, error: "name_taken" });
  assert.equal((await join(1, "SUNNY")).name, "SUNNY");
  assert.equal((await join(1, "Windy")).name, "Windy");
  assert.equal((await join(2, "Sunny")).status, 200);
  assert.equal((await join(null, "Ghost")).status, 401);
});

test("score is worked out by the server and only the best is kept", async () => {
  const { env, join, run, board } = setup();
  assert.equal((await run(1, 100)).error, "join_first");
  await join(1, "Sunny");
  const r = await run(1, 200, { coins: 10, score: 999999 });
  assert.equal(r.score, 250);
  assert.equal(r.board.me.rank, 1);
  env.now += 400e3;
  await run(1, 50);
  assert.equal((await board(1)).me.score, 250);
  env.now += 400e3;
  await run(1, 900);
  assert.equal((await board(1, "all")).me.score, 900);
});

test("perfect bounce bonus counts, within reason", async () => {
  const { env, join, run } = setup();
  await join(1, "Sunny");
  assert.equal((await run(1, 200, { coins: 10, bonus: 75 })).score, 325);
  env.now += 400e3;
  assert.equal((await run(1, 200, { bonus: 60000 })).error, "impossible_run");
  assert.equal((await run(1, 200, { bonus: -5 })).error, "bad_run");
});

test("difficulty changes what a run is worth", async () => {
  const { env, join, run, board } = setup();
  for (let i = 1; i <= 4; i++) await join(i, `Player ${i}`);
  assert.equal((await run(1, 201, { coins: 10, level: "easy" })).score, 125); // 251 points at half, rounded down
  assert.equal((await run(2, 201, { coins: 10, level: "medium" })).score, 251);
  assert.equal((await run(3, 201, { coins: 10, level: "hard" })).score, 502);
  assert.equal((await run(4, 201, { coins: 10 })).score, 251); // games from before v1.7
  assert.equal((await board(1)).top[0].name, "Player 3");
  env.now += 400e3;
  for (const level of ["insane", "", 3, "toString", {}]) assert.equal((await run(1, 10, { level })).error, "bad_run", String(level));
  // Hard runs move faster, so they may cover more ground in the same time.
  assert.equal((await run(1, 4000, { seconds: 100 })).error, "impossible_run");
  assert.equal((await run(1, 4000, { seconds: 100, level: "hard" })).score, 8000);
});

test("impossible runs are refused", async () => {
  const { env, join, run } = setup();
  await join(1, "Sunny");
  assert.equal((await run(1, 5000, { seconds: 10 })).error, "impossible_run");
  assert.equal((await run(1, 100, { coins: 500 })).error, "impossible_run");
  for (const bad of [-1, 1.5, "100", null, 1e12]) assert.equal((await run(1, bad)).error, "bad_run", String(bad));
  assert.equal((await run(1, 10, { world: "mars" })).error, "bad_world");
  assert.equal((await run(1, 100)).status, 200);
  env.now += 60e3; // one minute later, claiming a five minute run
  assert.equal((await run(1, 100)).error, "too_fast");
  assert.equal((await run(1, 100, { world: "snowy" })).status, 200);
});

test("top 10, rank and neighbours", async () => {
  const { join, run, board } = setup();
  for (let i = 1; i <= 25; i++) { await join(i, `Player ${i}`); await run(i, i * 100); }
  const b = await board(5);
  assert.equal(b.total, 25);
  assert.deepEqual(b.top.map((r) => r.score), [2500, 2400, 2300, 2200, 2100, 2000, 1900, 1800, 1700, 1600]);
  assert.deepEqual([b.me.rank, b.above.rank, b.above.name, b.below.rank, b.below.name], [21, 20, "Player 6", 22, "Player 4"]);
  assert.equal(b.top.some((r) => r.me), false);
  assert.equal((await board(25)).top[0].me, true);
  assert.equal((await board(25)).above, null);
  assert.equal((await board(1)).below, null);
  const guest = await board(null);
  assert.equal(guest.me, null);
  assert.equal(guest.top.length, 10);
  assert.equal((await board(5, "week", "snowy")).total, 0);
  assert.equal(JSON.stringify(b).includes("player_id"), false);
});

test("ties: whoever got there first ranks higher", async () => {
  const { env, join, run, board } = setup();
  for (const i of [3, 1, 2]) { await join(i, `Player ${i}`); await run(i, 500); env.now += 1000; }
  assert.deepEqual((await board(null)).top.map((r) => r.name), ["Player 3", "Player 1", "Player 2"]);
  assert.equal((await board(1)).me.rank, 2);
  assert.equal((await board(1)).above.name, "Player 3");
  assert.equal((await board(1)).below.name, "Player 2");
});

test("weekly board resets, all-time stays, offline runs count for their own week", async () => {
  const { env, join, run, board } = setup();
  await join(1, "Sunny"); await join(2, "Windy");
  await run(1, 800);
  assert.equal((await board(1)).ends_in, 4.5 * 86400);
  env.now += 7 * 86400e3;
  assert.equal((await board(1)).me, null);
  assert.equal((await board(1, "all")).me.score, 800);
  await run(2, 600, { age: 7 * 86400 });
  assert.equal((await board(2)).me, null);
  assert.equal((await board(2, "all")).me.rank, 2);
  env.now += 70 * 86400e3;
  await cleanUp(env.DB, env.now);
  const left = await env.DB.prepare("SELECT DISTINCT period FROM scores").all();
  assert.deepEqual(left.results.map((r) => r.period), ["all"]);
});

test("today's board and the all-worlds boards", async () => {
  const { env, join, run, board } = setup();
  await join(1, "Sunny"); await join(2, "Windy");
  assert.equal((await run(1, 500)).today, 1);
  assert.equal((await run(2, 700, { world: "moon" })).today, 1);
  env.now += 400e3;
  assert.equal((await run(1, 600, { world: "candy" })).today, 2);
  const today = await board(1, "day", "any");
  assert.deepEqual(today.top.map((r) => [r.name, r.score]), [["Windy", 700], ["Sunny", 600]]);
  assert.equal(today.ends_in, 12 * 3600 - 400);
  assert.equal(today.champion, null);
  assert.equal((await board(1, "day", "meadow")).total, 1);
  assert.equal((await board(1, "all", "any")).me.score, 600);
  assert.equal((await run(1, 5, { world: "any" })).error, "bad_world");
  env.now += 86400e3;
  assert.equal((await board(1, "day", "any")).total, 0);
  assert.equal((await board(1, "week", "any")).total, 2);
});

test("champions of the day and week win one prize each", async () => {
  const { env, call, join, run, board } = setup();
  await join(1, "Sunny"); await join(2, "Windy");
  await run(1, 500); await run(2, 700);
  assert.deepEqual((await call("GET", "/v1/rewards", 2)).rewards, []);
  env.now = Date.parse("2026-12-24T00:03:00Z"); // midnight has passed, but late runs may still arrive
  assert.deepEqual((await call("GET", "/v1/rewards", 2)).rewards, []);
  await run(1, 800, { age: 300 });
  env.now = Date.parse("2026-12-24T08:00:00Z");
  assert.deepEqual((await call("GET", "/v1/rewards", 2)).rewards, []);
  const won = (await call("GET", "/v1/rewards", 1)).rewards;
  assert.deepEqual(won, [{ id: "d:2026-12-23", kind: "day", date: "2026-12-23", score: 800 }]);
  assert.deepEqual((await board(2, "day", "any")).champion, { name: "Sunny", score: 800, me: false });
  // An old offline run can't take the prize away.
  await run(2, 5000, { age: 86400 });
  assert.deepEqual((await call("GET", "/v1/rewards", 2)).rewards, []);
  // Only the winner can collect it, and only once.
  await call("POST", "/v1/rewards", 2, { ids: [won[0].id] });
  assert.equal((await call("GET", "/v1/rewards", 1)).rewards.length, 1);
  assert.equal((await call("POST", "/v1/rewards", 1, { ids: [won[0].id] })).claimed, true);
  assert.deepEqual((await call("GET", "/v1/rewards", 1)).rewards, []);
  // The week ends on Monday.
  env.now = Date.parse("2026-12-28T01:00:00Z");
  assert.deepEqual((await call("GET", "/v1/rewards", 2)).rewards, [{ id: "2026-12-21", kind: "week", date: "2026-12-21", score: 5000 }]);
  assert.equal((await board(1, "week", "any")).champion.name, "Windy");
  assert.equal((await call("GET", "/v1/rewards", 9)).error, "join_first");
  for (const ids of [[], "x", [1], undefined]) assert.equal((await call("POST", "/v1/rewards", 1, { ids })).error, "bad_claim");
});

test("the nightly job crowns champions nobody asked about, and tidies up", async () => {
  const { env, call, join, run } = setup();
  await join(1, "Sunny"); await run(1, 500);
  env.now += 2 * 86400e3;
  await crown(env.DB, env.now, 3, 2);
  assert.deepEqual((await call("GET", "/v1/rewards", 1)).rewards.map((r) => r.id), [dayOf(T0)]);
  env.now += 70 * 86400e3;
  await cleanUp(env.DB, env.now);
  assert.equal((await env.DB.prepare("SELECT COUNT(*) AS n FROM awards").first()).n, 0);
  assert.equal((await env.DB.prepare("SELECT COUNT(*) AS n FROM scores WHERE period <> 'all'").first()).n, 0);
});

test("upgrading an older database fills the all-worlds boards", async () => {
  const { env, join, run, board } = setup();
  await join(1, "Sunny"); await run(1, 500); await run(1, 900, { world: "snowy", coins: 4 });
  await env.DB.prepare("DELETE FROM scores WHERE world = 'any'").run();
  const sql = readFileSync(new URL("../migrations/v1.5.sql", import.meta.url), "utf8");
  for (let i = 0; i < 2; i++) await env.DB.prepare(sql).run();
  const all = await board(1, "all", "any");
  assert.deepEqual([all.total, all.me.score, all.me.meters], [1, 920, 900]);
});

test("three reports hide a name until it is changed", async () => {
  const { join, run, board, call } = setup();
  for (let i = 1; i <= 5; i++) await join(i, `Player ${i}`);
  await run(1, 500);
  const pid = (await board(2)).top[0].pid;
  assert.equal((await call("POST", "/v1/report", 1, { pid })).error, "bad_report");
  for (const i of [2, 2, 2, 3]) await call("POST", "/v1/report", i, { pid });
  assert.equal((await board(2)).top[0].name, "Player 1");
  await call("POST", "/v1/report", 4, { pid });
  assert.match((await board(2)).top[0].name, /^Dandy [0-9a-f]{4}$/);
  assert.equal((await board(1)).me.hidden, true);
  await join(1, "PLAYER 1");
  assert.equal((await board(1)).me.hidden, true);
  await join(1, "Nicer Name");
  assert.equal((await board(2)).top[0].name, "Nicer Name");
});

test("deleting a player removes everything", async () => {
  const { env, join, run, board, call } = setup();
  await join(1, "Sunny"); await run(1, 500);
  assert.equal((await call("DELETE", "/v1/player", 1)).deleted, true);
  assert.equal((await board(null, "all")).total, 0);
  for (const t of ["players", "scores", "last_runs", "reports", "awards"]) {
    assert.equal((await env.DB.prepare(`SELECT COUNT(*) AS n FROM ${t}`).first()).n, 0, t);
  }
  assert.equal((await join(2, "Sunny")).status, 200);
});

test("bad requests and the rate limit", async () => {
  const { env, call } = setup();
  assert.equal((await call("GET", "/nope", 1)).status, 404);
  assert.equal((await call("GET", "/v1/board?world=meadow&period=year", 1)).status, 400);
  const raw = (text) => worker.fetch(new Request("http://x/v1/player", { method: "POST", body: text, headers: { authorization: `Bearer ${"a".repeat(64)}` } }), env);
  assert.equal((await raw("{nope")).status, 400);
  assert.equal((await raw("null")).status, 400);
  assert.equal((await raw("x".repeat(2000))).status, 413);
  env.LIMITER = { limit: async () => ({ success: false }) };
  assert.equal((await call("POST", "/v1/player", 1, { name: "Sunny" })).error, "slow_down");
  assert.equal((await call("GET", "/v1/board?world=meadow", 1)).status, 200);
});

test("the web version of the game may call the server from its own site", async () => {
  const ask = await worker.fetch(new Request("http://x/v1/score", { method: "OPTIONS", headers: {
    origin: "https://example.com", "access-control-request-method": "POST", "access-control-request-headers": "authorization,content-type" } }), {});
  assert.equal(ask.status, 204);
  assert.match(ask.headers.get("access-control-allow-headers"), /authorization/);
  assert.match(ask.headers.get("access-control-allow-methods"), /DELETE/);
  const lost = await worker.fetch(new Request("http://x/nothing"), {});
  assert.equal(lost.status, 404);
  assert.equal(lost.headers.get("access-control-allow-origin"), "*");
});
