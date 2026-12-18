// Load the page in headless Chrome and check that the pinned SDK still has
// what the page uses. It does not talk to a robot.
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join } from "node:path";
import { chromium } from "playwright-core";

const html = await readFile("index.html", "utf8");
const sdk = html.match(/const SDK = "([^"]+)"/)[1];
const members = [...new Set([...html.matchAll(/\breachy\.(\w+)/g)].map((m) => m[1]))];

const types = { ".html": "text/html", ".css": "text/css", ".svg": "image/svg+xml" };
const server = createServer(async (req, res) => {
  const path = new URL(req.url, "http://localhost").pathname;
  try {
    const body = await readFile(join(".", path === "/" ? "index.html" : path));
    res.writeHead(200, { "content-type": types[extname(path)] ?? "text/html" }).end(body);
  } catch {
    res.writeHead(404).end();
  }
});
await new Promise((done) => server.listen(0, "127.0.0.1", done));

const browser = await chromium.launch({ channel: "chrome" });
const failures = [];
try {
  const page = await browser.newPage();
  page.on("pageerror", (err) => failures.push(`page error: ${err.message}`));
  page.on("response", (res) => {
    if (res.url().startsWith(sdk) && !res.ok()) failures.push(`${res.status()} ${res.url()}`);
  });
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.waitForFunction(() => window.ReachyMini, null, { timeout: 30000 });
  const missing = await page.evaluate(async ({ sdk, members }) => {
    const out = members.filter((m) => !(m in window.ReachyMini.prototype)).map((m) => `ReachyMini.${m}`);
    const { mountHost } = await import(`${sdk}/host/dist/entry/auto.js`);
    const { connectToHost } = await import(`${sdk}/host/dist/entry/embed.js`);
    if (typeof mountHost !== "function") out.push("mountHost");
    if (typeof connectToHost !== "function") out.push("connectToHost");
    return out;
  }, { sdk, members });
  failures.push(...missing.map((m) => `missing from the SDK: ${m}`));
} finally {
  await browser.close();
  server.close();
}

if (failures.length) {
  console.error(failures.join("\n"));
  process.exit(1);
}
console.log(`${sdk} has ${members.join(", ")}, mountHost and connectToHost.`);
