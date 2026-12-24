// Plays one of the game's own tests in a real browser, against a local leaderboard.
//   node web/test.mjs <web build folder> <scores-test|features-test|physics-test> [port]
// Uses Chrome or Edge; set BROWSER to its path if it isn't found.
import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { existsSync, mkdtempSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";

const [folder, test, portText] = process.argv.slice(2);
const port = Number(portText || 8060);
const LIMIT_S = 420;
const browser = process.env.BROWSER || [
  "/usr/bin/google-chrome", "/usr/bin/chromium",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
].find(existsSync);
if (!folder || !test || !browser) throw new Error("Needs a build folder, a test name and Chrome or Edge.");

const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".json": "application/json" };
const args = JSON.stringify(["--", test === "physics-test" ? "--physics-test" : `--${test}=user://shots`, `--server=http://127.0.0.1:${port + 1}`]);
// Sends everything the game prints to this script.
const spy = `<script>for (const k of ["log", "warn", "error"]) { const old = console[k]; console[k] = (...a) => {
  old(...a); fetch("/log", { method: "POST", body: k + " " + a.join(" ") }); }; }
  addEventListener("error", (e) => console.error("PAGE ERROR " + e.message));</script>`;

let finish;
const done = new Promise((r) => { finish = r; });
const web = createServer(async (req, res) => {
  const path = new URL(req.url, "http://x").pathname;
  if (path === "/log") {
    let text = "";
    for await (const c of req) text += c;
    res.end();
    const line = text.replace(/^log /, "");
    console.log(line);
    if (/TEST PASSED|TEST done/.test(line)) finish(0);
    if (/TEST FAILED|SCRIPT ERROR|PAGE ERROR/.test(line)) finish(1);
    return;
  }
  try {
    let data = await readFile(join(folder, normalize(path === "/" ? "/index.html" : path)));
    if (path === "/") data = data.toString().replace('"args":[]', `"args":${args}`).replace("<head>", "<head>" + spy);
    res.writeHead(200, { "content-type": TYPES[extname(path)] || (path === "/" ? "text/html" : "application/octet-stream") }).end(data);
  } catch { res.writeHead(404).end(); }
}).listen(port, "127.0.0.1");

const here = dirname(fileURLToPath(import.meta.url));
const server = spawn(process.execPath, [join(here, "../server/dev/dev.mjs"), String(port + 1), "--seed"], { stdio: "ignore" });
await new Promise((r) => setTimeout(r, 1500));
const profile = mkdtempSync(join(tmpdir(), "dandy-web-"));
const page = spawn(browser, ["--headless=new", `--user-data-dir=${profile}`, "--no-first-run", "--window-size=1280,720",
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required",
  "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
  ...(process.env.CI ? ["--no-sandbox"] : []), `http://127.0.0.1:${port}/`], { stdio: "ignore" });
const timer = setTimeout(() => { console.log(`No result after ${LIMIT_S} s.`); finish(1); }, LIMIT_S * 1000);
const code = await done;
clearTimeout(timer);
page.kill();
server.kill();
web.close();
process.exit(code);
