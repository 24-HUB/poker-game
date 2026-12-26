import { createHash, randomUUID } from "node:crypto";
import { readFile } from "node:fs/promises";
import { createServer, request } from "node:http";
import { createRequire } from "node:module";
import { MongoClient } from "mongodb";

const server = createRequire(new URL("../../apps/server/package.json", import.meta.url));
const { chromium } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");

// Run in a dedicated Node process. The server reads its configuration at import.
export async function withGame({ rooms = false, loseFirstPurchase = false }, run) {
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
      if (!app) return res.writeHead(503).end();
      const purchase = req.url === "/api/pulls" && req.method === "POST";
      if (purchase) posts++;
      const upstream = request({
        hostname: "127.0.0.1", port: app.getHttpServer().address().port,
        method: req.method, path: req.url, headers: { ...req.headers, "x-poker-proxy-secret": secret },
      }, response => {
        // Lose only the successful reply, after Nest has committed the transaction.
        if (loseFirstPurchase && purchase && posts === 1 && response.statusCode === 201) {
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
    if (name === "index.html") body = body.toString().replace("<html", '<html data-club-auth="same-origin"' + (rooms ? ' data-club-rooms="same-origin"' : ''));
    if (wasm) res.setHeader("Content-Encoding", "gzip");
    res.setHeader("Content-Type", types[name.split(".").pop()] ?? "application/octet-stream");
    res.end(body);
  });

  if (rooms) proxy.on("upgrade", (req, socket, head) => {
    if (!req.url.startsWith("/socket.io/") || !app) return socket.destroy();
    const upstream = request({
      hostname: "127.0.0.1", port: app.getHttpServer().address().port,
      path: req.url, headers: { ...req.headers, "x-poker-proxy-secret": secret },
    });
    socket.on("error", () => socket.destroy());
    upstream.on("error", () => socket.destroy());
    upstream.on("response", response => { response.resume(); socket.destroy(); });
    upstream.on("upgrade", (response, peer, extra) => {
      peer.on("error", () => peer.destroy());
      peer.on("close", () => socket.destroy());
      socket.on("close", () => peer.destroy());
      socket.write("HTTP/1.1 101 Switching Protocols\r\n" +
        Object.entries(response.headers).map(([key, value]) => key + ": " + value).join("\r\n") + "\r\n\r\n");
      if (extra.length) socket.write(extra);
      if (head.length) peer.write(head);
      socket.pipe(peer).pipe(socket);
    });
    upstream.end();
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
    // Keep the browser origin and database stable across application boots.
    async function restart() {
      const previous = app;
      app = null;
      await previous?.close();
      const next = await server("./dist/main").createApplication();
      await next.listen(0, "127.0.0.1");
      app = next;
    }
    await restart();
    browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });
    await run({ browser, origin, registrationCode, db, banner: CELESTIAL_BANNER, postCount: () => posts, restart });
  } finally {
    await browser?.close();
    proxy.close();
    await app?.close();
    if (initialized) await db.dropDatabase();
    await client.close();
  }
}
