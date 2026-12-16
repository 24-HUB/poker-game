import assert from "node:assert/strict";
import { createHash, randomUUID } from "node:crypto";
import { readFile } from "node:fs/promises";
import { createServer, request } from "node:http";
import { createRequire } from "node:module";
import { MongoClient } from "mongodb";
import { pullReceiptSchema } from "../../packages/contracts/dist/index.js";

const server = createRequire(new URL("../../apps/server/package.json", import.meta.url));
const { chromium } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");
const registrationCode = randomUUID();
const secret = randomUUID();
// Never consume a configured application or hosted database URI.
const uri = "mongodb://127.0.0.1:27018/?replicaSet=rs0&directConnection=true";
const client = new MongoClient(uri, { serverSelectionTimeoutMS: 5000 });
const db = client.db("poker_test_" + randomUUID().replaceAll("-", ""));
let app, browser, initialized = false;
let posts = 0;
const proxy = createServer(async (req, res) => {
  if (req.url.startsWith("/api/")) {
    const purchase = req.url === "/api/pulls" && req.method === "POST";
    if (purchase) posts++;
    const upstream = request({
      hostname: "127.0.0.1", port: app.getHttpServer().address().port,
      method: req.method, path: req.url, headers: { ...req.headers, "x-poker-proxy-secret": secret },
    }, response => {
      // Lose only the successful reply, after Nest has committed the transaction.
      if (purchase && posts === 1 && response.statusCode === 201) {
        response.resume();
        return res.writeHead(502).end();
      }
      res.writeHead(response.statusCode, response.headers);
      response.pipe(res);
    });
    upstream.on("error", () => res.writeHead(503).end());
    req.pipe(upstream);
    return;
  }
  const name = req.url === "/" ? "index.html" : req.url.slice(1);
  if (!/^index[.\w]+$|^(socket\.io\.min|rooms|pulls)\.js$/.test(name)) return res.writeHead(404).end();
  const types = { html: "text/html", js: "text/javascript", wasm: "application/wasm", png: "image/png" };
  const wasm = name === "index.wasm";
  const file = new URL("./dist/site/" + name + (wasm ? ".gz" : ""), import.meta.url);
  let body = await readFile(file);
  if (name === "index.html") body = body.toString().replace("<html", '<html data-club-auth="same-origin"');
  if (wasm) res.setHeader("Content-Encoding", "gzip");
  res.setHeader("Content-Type", types[name.split(".").pop()] ?? "application/octet-stream");
  res.end(body);
});

try {
  await client.connect();
  await new Promise(resolve => proxy.listen(0, "127.0.0.1", resolve));
  const origin = "http://127.0.0.1:" + proxy.address().port;
  Object.assign(process.env, {
    NODE_ENV: "test", MONGODB_URI: uri, MONGODB_DATABASE: db.databaseName,
    ACCOUNT_EMAIL_TRANSPORT: "memory", PROXY_SECRET: secret, PUBLIC_ORIGIN: origin,
    BETTER_AUTH_SECRET: randomUUID(),
    REGISTRATION_INVITE_CODE_SHA256: createHash("sha256").update(registrationCode).digest("hex"),
  });
  initialized = true;
  await server("./dist/database/migrate").applyMigrations(db);
  const { publishCatalogue, CELESTIAL_BANNER } = server("./dist/modules/gacha/catalogue");
  await publishCatalogue(db, CELESTIAL_BANNER);
  app = await server("./dist/main").createApplication();
  await app.listen(0, "127.0.0.1");
  browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, reducedMotion: "reduce" });
  const errors = [];
  page.on("pageerror", e => errors.push(e.name));
  page.on("console", m => { if (/SCRIPT ERROR|^ERROR:/.test(m.text())) errors.push("Godot error"); });
  const signup = await page.request.post(origin + "/api/auth/sign-up/email", {
    headers: { origin }, data: { name: "Sora", email: "sora@example.com", password: randomUUID(), registrationCode },
  });
  assert.equal(signup.status(), 200);
  const get = async path => {
    const response = await page.request.get(origin + "/api/" + path);
    assert.equal(response.status(), 200);
    return (await response.json()).data;
  };
  const { accountId } = await get("me");
  const { single, ten } = CELESTIAL_BANNER.prices;
  assert.equal((await get("wallet")).balance, 0);
  const seeded = await db.collection("ticketWallets").updateOne({ _id: accountId }, { $set: { balance: single + ten } });
  assert.equal(seeded.matchedCount, 1);

  const pending = () => page.evaluate(id => JSON.parse(sessionStorage.getItem("poker.pendingPull." + id)), accountId);
  const waitFor = (path, status = 200) => page.waitForResponse(r => r.url() === origin + "/api/" + path && r.status() === status);
  async function act(path, action, status) {
    const [response] = await Promise.all([waitFor(path, status), action()]);
    await page.waitForTimeout(900); // Allow the Godot frame loop to consume the response.
    return response;
  }
  const click = (x, y) => () => page.mouse.click(x, y);
  await act("me", () => page.goto(origin));
  await act("banner", click(105, 332));
  await act("pulls", click(390, 444), 502);
  const saved = await pending();
  assert.equal(saved.count, 1);
  await act("me", () => page.reload());
  assert.deepEqual(await pending(), saved);
  await page.mouse.click(105, 332);
  await page.waitForTimeout(700);
  const recovered = await act("pulls/" + saved.requestId, click(518, 485));
  const first = pullReceiptSchema.parse((await recovered.json()).data);
  assert.equal(first.requestId, saved.requestId);
  assert.equal(first.cost, single);
  assert.equal(posts, 1);
  await act("banner", click(518, 485));
  assert.equal(await pending(), null);
  assert.equal((await get("wallet")).balance, ten);

  const purchased = await act("pulls", click(640, 444), 201);
  const second = pullReceiptSchema.parse((await purchased.json()).data);
  assert.equal(second.count, 10);
  assert.equal(second.cost, ten);
  await act("banner", click(518, 485));
  assert.equal(await pending(), null);
  assert.equal(posts, 2);
  assert.equal((await get("wallet")).balance, 0);
  assert.equal(await db.collection("pullReceipts").countDocuments({ accountId }), 2);
  const debits = await db.collection("ticketLedger").find({ accountId, reason: "PULL" }).toArray();
  assert.equal(debits.length, 2);
  for (const receipt of [first, second]) {
    assert.equal(debits.find(row => row.sourceId === receipt.requestId)?.delta, -receipt.cost);
  }
  const owned = new Set([...first.results, ...second.results].map(draw => draw.itemId));
  const inventory = await get("collection");
  assert.deepEqual(new Set(inventory.items.map(entry => entry.item.id)), owned);
  const { id, slot } = inventory.items[0].item;
  await page.mouse.click(518, 563);
  await page.waitForTimeout(600);
  await act("collection", click(105, 259));
  await act("equipment/" + slot, click(690, 324));
  await act("me", () => page.reload());
  assert.equal((await get("collection")).equipment[slot].itemId, id);
  assert.deepEqual(errors, []);
  console.log("Godot reload recovery, single and ten pulls, wallet, ledger, ownership and equip passed");
} finally {
  await browser?.close();
  proxy.close();
  await app?.close();
  if (initialized) await db.dropDatabase();
  await client.close();
}
