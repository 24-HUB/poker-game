import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { runInNewContext } from "node:vm";
import { setImmediate } from "node:timers/promises";

const source = await readFile(new URL("./pulls.js", import.meta.url), "utf8");
const key = "poker.pendingPull.alice";
const banner = { name: "Stars", version: "stars-v1", prices: { single: 5, ten: 50 },
  weights: { R: 70, SR: 25, SSR: 5 }, guarantees: { sr: 10, ssr: 90 } };
const failure = (status, code) => Response.json({ data: null, error: { code } }, { status });

function setup() {
  const window = {};
  const storage = new Map();
  const env = {
    account: "alice", storage, posts: [],
    lookup: () => failure(404, "NOT_FOUND"),
    submit: () => { throw Error("connection lost"); },
    async open() {
      const client = window.openClubPulls("alice");
      await setImmediate();
      return client;
    },
  };
  const sessionStorage = {
    getItem: k => storage.get(k) ?? null,
    setItem: (k, v) => { if (!env.blocked) storage.set(k, v); },
    removeItem: k => storage.delete(k),
  };
  async function fetch(path, options) {
    if (path === "/api/pulls") {
      assert.equal(options.body, storage.get(key));
      env.posts.push(options.body);
      return env.submit();
    }
    if (path.startsWith("/api/pulls/")) return env.lookup();
    const data = { "/api/wallet": { balance: 5 }, "/api/banner": banner, "/api/me": { accountId: env.account } };
    return Response.json({ data: data[path], error: null });
  }
  runInNewContext(source, { window, crypto, AbortSignal, sessionStorage, fetch });
  return env;
}

const status = client => JSON.parse(client.read()).status;

test("block unaffordable pulls, failed storage writes and malformed existing data", async () => {
  const env = setup();
  const client = await env.open();
  assert.equal(status(client), "ready");
  await client.act(10);
  assert.equal(env.storage.size, 0);
  env.blocked = true;
  await client.act(1);
  assert.equal(status(client), "storage");
  env.storage.set(key, "{}");
  assert.equal(status(await env.open()), "storage");
  assert.equal(env.storage.get(key), "{}");
  assert.equal(env.posts.length, 0);
});

test("double click, reload, failed lookup and confirmed absence reuse a single request", async () => {
  const env = setup();
  const client = await env.open();
  await Promise.all([client.act(1), client.act(1)]);
  assert.equal(status(client), "pending");
  const original = env.storage.get(key);
  assert.deepEqual(env.posts, [original]);
  client.close();
  const reopened = await env.open();
  assert.equal(status(reopened), "pending");
  env.lookup = () => failure(503, "SERVICE_UNAVAILABLE");
  await reopened.act("recover");
  assert.equal(status(reopened), "pending");
  assert.deepEqual(env.posts, [original]);
  env.lookup = () => failure(404, "NOT_FOUND");
  env.submit = () => failure(409, "STALE_BANNER");
  await reopened.act("recover");
  assert.deepEqual(env.posts, [original, original]);
  assert.equal(status(reopened), "failed");
  assert.equal(env.storage.size, 0);
  await reopened.act("retry");
  assert.equal(status(reopened), "ready");
});

test("account switch or leaving during verification prevents submission", async () => {
  for (const leave of [false, true]) {
    const env = setup();
    const client = await env.open();
    if (!leave) env.account = "bob";
    const sent = client.act(1);
    if (leave) client.close();
    await sent;
    assert.equal(env.posts.length, 0);
    assert.equal(env.storage.has("poker.pendingPull.bob"), false);
  }
});

test("mismatched receipts cannot release a pending request", async () => {
  const env = setup();
  const client = await env.open();
  env.submit = () => Response.json({ data: { ...JSON.parse(env.storage.get(key)), requestId: crypto.randomUUID() }, error: null });
  await client.act(1);
  assert.equal(status(client), "pending");
  await client.act("finish");
  assert.ok(env.storage.has(key));
});
