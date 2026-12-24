// Runs the leaderboard on http://127.0.0.1:8787 for local play testing.
//   node dev/dev.mjs [port] [--seed]     --seed adds 40 sample players
// POST /dev/skip?days=1 moves its clock forward, to see a day or a week end.
import { createServer } from "node:http";
import worker, { WORLDS } from "../src/worker.js";
import { openDb } from "./d1.mjs";

const port = Number(process.argv.find((a) => /^\d+$/.test(a)) || 8787);
let skipped = 0;
const env = { DB: openDb(), NOW: () => Date.now() + skipped };

export const token = (i) => i.toString(16).padStart(64, "0");
const call = (method, path, i, data) => worker.fetch(new Request(`http://x${path}`, {
  method, headers: { authorization: `Bearer ${token(i)}` }, body: data && JSON.stringify(data),
}), env);

if (process.argv.includes("--seed")) {
  const a = ["Breezy", "Sunny", "Fluffy", "Windy"], b = ["Clover", "Poppy", "Daisy", "Fern", "Willow"];
  for (let i = 1; i <= 40; i++) {
    await call("POST", "/v1/player", i, { name: `${a[i % 4]} ${b[i % 5]} ${i}` });
    for (const world of WORLDS) {
      await call("POST", "/v1/score", i, { world, meters: 40 + i * 23, coins: i * 3, seconds: 60 + i * 5 });
    }
  }
}

createServer(async (req, res) => {
  if (req.method === "POST" && req.url.startsWith("/dev/skip")) {
    skipped += Number(new URL(req.url, "http://x").searchParams.get("days")) * 86400e3;
    return res.writeHead(200).end("{}");
  }
  const chunks = [];
  for await (const c of req) chunks.push(c);
  const r = await worker.fetch(new Request(`http://${req.headers.host}${req.url}`, {
    method: req.method,
    headers: { authorization: req.headers.authorization || "" },
    body: chunks.length ? Buffer.concat(chunks) : undefined,
  }), env);
  res.writeHead(r.status, Object.fromEntries(r.headers));
  res.end(await r.text());
  console.log(req.method, req.url, r.status);
}).listen(port, "127.0.0.1", () => console.log(`leaderboard on http://127.0.0.1:${port}`));
