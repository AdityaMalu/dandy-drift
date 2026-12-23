import test from "node:test";
import assert from "node:assert/strict";
import worker, { weekOf, cleanUp } from "../src/worker.js";
import { checkName } from "../src/names.js";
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

test("impossible runs are refused", async () => {
  const { env, join, run } = setup();
  await join(1, "Sunny");
  assert.equal((await run(1, 5000, { seconds: 10 })).error, "impossible_run");
  assert.equal((await run(1, 100, { coins: 500 })).error, "impossible_run");
  for (const bad of [-1, 1.5, "100", null, 1e12]) assert.equal((await run(1, bad)).error, "bad_run", String(bad));
  assert.equal((await run(1, 10, { world: "moon" })).error, "bad_world");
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
  for (const t of ["players", "scores", "last_runs", "reports"]) {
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
