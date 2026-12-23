// Checks a deployed leaderboard from the outside, then removes what it added.
//   node dev/live-check.mjs https://dandy-drift-leaderboard.NAME.workers.dev
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

const url = process.argv[2];
const people = [0, 1].map((i) => ({ token: randomBytes(32).toString("hex"), name: `Check ${i} ${randomBytes(3).toString("hex").replace(/[0-9]/g, "x")}` }));
const call = async (method, path, who, data) => {
  const r = await fetch(url + path, {
    method, signal: AbortSignal.timeout(10000),
    headers: who ? { authorization: `Bearer ${who.token}` } : {}, body: data && JSON.stringify(data),
  });
  return { status: r.status, ...(await r.json()) };
};
const [a, b] = people;
const run = (who, meters) => call("POST", "/v1/score", who, { world: "snowy", meters, coins: 2, seconds: 20 });
const board = (who, period) => call("GET", `/v1/board?world=snowy&period=${period}`, who);

const before = (await board(null, "all")).total;
try {
  assert.equal((await run(a, 100)).error, "join_first");
  assert.equal((await call("POST", "/v1/player", a, { name: "Admin" })).error, "name_blocked");
  for (const p of people) assert.equal((await call("POST", "/v1/player", p, { name: p.name })).name, p.name);
  assert.equal((await call("POST", "/v1/player", b, { name: a.name })).error, "name_taken");
  assert.equal((await run(a, 5000)).error, "impossible_run");
  assert.equal((await run(a, 100)).score, 110);
  const r = await run(b, 120);
  assert.equal(r.board.below.name, a.name);
  for (const period of ["week", "all"]) {
    const x = await board(a, period);
    assert.equal(x.above.name, b.name);
    assert.equal(x.me.rank, x.above.rank + 1);
  }
  const pid = (await board(b, "all")).below.pid;
  assert.equal((await call("POST", "/v1/report", b, { pid })).reported, true);
  const times = [];
  for (let i = 0; i < 5; i++) { const t = Date.now(); await board(a, "week"); times.push(Date.now() - t); }
  console.log("board load times (ms):", times.join(" "));
} finally {
  for (const p of people) assert.equal((await call("DELETE", "/v1/player", p)).deleted, true);
}
assert.equal((await board(null, "all")).total, before);
console.log("LIVE CHECK PASSED, test players removed");
