import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { pullReceiptSchema } from "../../packages/contracts/dist/index.js";
import { withGame } from "./local-game.mjs";

await withGame({ loseFirstPurchase: true }, async ({ browser, origin, registrationCode, db, banner, postCount }) => {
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
  const { single, ten } = banner.prices;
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
  assert.equal(postCount(), 1);
  await act("banner", click(518, 485));
  assert.equal(await pending(), null);
  assert.equal((await get("wallet")).balance, ten);

  const purchased = await act("pulls", click(640, 444), 201);
  const second = pullReceiptSchema.parse((await purchased.json()).data);
  assert.equal(second.count, 10);
  assert.equal(second.cost, ten);
  await act("banner", click(518, 485));
  assert.equal(await pending(), null);
  assert.equal(postCount(), 2);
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
});
