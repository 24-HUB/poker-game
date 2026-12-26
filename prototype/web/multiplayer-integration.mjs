import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { setTimeout as delay } from "node:timers/promises";
import { isDeepStrictEqual } from "node:util";
import { gameViewSchema, handHistorySchema } from "../../packages/contracts/dist/index.js";
import { withGame } from "./local-game.mjs";

// Observe the real bridge only when Godot reads it. Do not consume a second
// update, log snapshots or put a disposable invitation on the OS clipboard.
function observe() {
  const open = window.openClubRooms;
  window.openClubRooms = account => {
    const bridge = open(account);
    const read = bridge.read;
    bridge.read = () => {
      const value = read();
      if (value) window.latest = JSON.parse(value);
      return value;
    };
    window.bridge = bridge;
    return bridge;
  };
  Object.defineProperty(navigator, "clipboard", {
    value: { writeText: async token => { window.invite = token; } },
  });
}

async function until(player, description, matches) {
  const limit = Date.now() + 25000;
  while (Date.now() < limit) {
    const state = await player.page.evaluate(() => window.latest);
    if (state?.status === "ready" && matches(state)) return state;
    await delay(80);
  }
  const diagnostic = await player.page.evaluate(() => {
    const s = window.latest;
    return [s?.status, !!s?.room, s?.room?.control.isController, s?.game?.handPhase, !!s?.results];
  });
  throw new Error("Timed out waiting for " + description + " (status, room, control, phase, results): " + diagnostic);
}

async function openPage(context, origin, errors, connection) {
  const page = await context.newPage();
  if (connection) await page.routeWebSocket("**/socket.io/**", socket => {
    const upstream = socket.connectToServer();
    connection.drop = async () => {
      await upstream.close();
      await socket.close();
    };
  });
  page.on("pageerror", () => errors.push("browser error"));
  page.on("console", m => { if (/SCRIPT ERROR|^ERROR:/.test(m.text())) errors.push("Godot error"); });
  await page.route("**/rooms.js", async route => {
    const response = await route.fetch();
    await route.fulfill({ response, body: await response.text() + "\n(" + observe.toString() + ")();" });
  });
  await page.goto(origin);
  await until({ page }, "authenticated lobby", () => true);
  return page;
}

async function register(env, index) {
  const { browser, origin, registrationCode, errors } = env;
  const mobile = index === 1;
  const context = await browser.newContext({
    viewport: mobile ? { width: 360, height: 640 } : { width: 1280, height: 720 },
    isMobile: mobile, hasTouch: mobile, deviceScaleFactor: mobile ? 3 : 1, reducedMotion: "reduce",
  });
  const email = "player" + index + "@example.com";
  const password = randomUUID();
  const post = async (path, data) => {
    const result = await context.request.post(origin + "/api/" + path, { headers: { origin }, data });
    assert.equal(result.status(), 200, path);
  };
  await post("auth/sign-up/email", { name: "Player " + index, email, password, registrationCode });
  const get = async path => {
    const response = await context.request.get(origin + "/api/" + path);
    assert.equal(response.status(), 200);
    return (await response.json()).data;
  };
  const { accountId } = await get("me");
  const page = await openPage(context, origin, errors, mobile ? env.connection : undefined);
  return { page, accountId, get, mobile, async signInAgain() {
    await post("auth/sign-out", {});
    await post("auth/sign-in/email", { email, password });
    await page.reload();
    await until({ page }, "new session", s => !s.room);
    assert.ok((await get("me")).accountId === accountId);
  } };
}

const command = (p, action, value) => p.page.evaluate(([type, arg]) => window.bridge.command(type, arg), [action, value]);
const play = (p, type) => p.page.evaluate(name => window.bridge.play(name), type);
const member = (p, room) => room?.members.find(m => m.accountId === p.accountId);
const all = (players, label, match) => Promise.all(players.map(p => until(p, label, s => match(s, p))));

async function copyInvite(host) {
  return host.page.evaluate(async () => {
    window.invite = null;
    await window.bridge.copy();
    return window.invite;
  });
}

async function join(p, index, token) {
  await command(p, "join", token);
  await until(p, "seat " + index, s => s.room?.control.isController && member(p, s.room)?.seat === index);
}

async function leave(p) {
  await command(p, "leave");
  await until(p, "leave", s => !s.room);
}

async function enter(env, host, guest) {
  await host.page.mouse.click(518, 350);
  await host.page.mouse.click(518, 342);
  await host.page.keyboard.type("Table");
  await host.page.mouse.click(518, 450);
  await until(host, "room creation", s => s.invite);
  const old = await copyInvite(host);
  assert.ok(old);
  await host.page.mouse.click(630, 490);
  await until(host, "invite rotation", s => s.invite && !s.message);
  const token = await copyInvite(host);
  assert.ok(token && token !== old);
  await command(guest, "join", old);
  await until(guest, "rejection of old invite", s => !s.room && s.message === "invitation invalid");
  await join(guest, 1, token);
  for (const index of [2, 1]) {
    await guest.page.touchscreen.tap(98 + (index % 2) * 164, 217 + Math.floor(index / 2) * 59);
    await until(guest, "seat change", s => member(guest, s.room)?.seat === index);
  }
  const tab = { page: await openPage(guest.page.context(), env.origin, env.errors) };
  await until(tab, "observer tab", s => s.room && !s.room.control.isController);
  await command(tab, "claimControl");
  await until(guest, "control revoked", s => !s.room.control.isController);
  await command(guest, "claimControl");
  await until(tab, "control returned", s => !s.room.control.isController);
  await tab.page.close();
  await until(guest, "active tab", s => s.room.control.isController);
  console.log("Rotated invite, seats and control takeover passed");
}

function checkDeal(states, previousStacks) {
  const cards = new Set();
  for (const { game } of states) {
    assert.ok(gameViewSchema.safeParse(game).success, "Unexpected snapshot fields");
    assert.equal(game.revealedCards.length, 0);
    assert.equal(game.holeCards?.length, 2);
    game.holeCards.forEach(card => cards.add(card));
    assert.ok(game.handId === states[0].game.handId);
    assert.equal(game.participants.length, states.length);
    for (const p of game.participants) {
      const start = previousStacks ? previousStacks.find(row => row.accountId === p.accountId).amount : 1000;
      assert.equal(p.stack + p.totalContribution, start, "Stack carried into the next deal");
    }
  }
  assert.equal(cards.size, states.length * 2, "Recipients must see disjoint hands");
}

// After the fold and showdown, alternate small-blind calls and big-blind
// folds. Seven pairs of these hands earn each player 21 tickets before
// capping. One more hand proves both players receive DAILY_CAP.
const capHands = 2 + 7 * 2 + 1;

async function session(players, count, equipment) {
  const host = players[0];
  const initial = await Promise.all(players.map(p => p.get("wallet")));
  await all(players, "full room", s => s.room?.members.length === players.length);
  await host.page.mouse.click(630, 570);
  const first = await all(players, "first deal", s => s.game?.handPhase === "preflop");
  const { roomId, sessionId } = first[0].game;
  console.log(players.length, "clients at the table");
  if (equipment) for (const { game } of first) {
    const owner = game.participants.find(p => p.accountId === host.accountId);
    assert.ok(owner.equipment[equipment.slot]?.id === equipment.id);
  }
  const results = [];
  let stacks;
  for (let n = 1; n <= count; n++) {
    const deal = n === 1 ? first : await all(players, "deal " + n,
      s => s.game?.handNumber === n && s.game.handPhase === "preflop");
    checkDeal(deal, stacks);
    if (n === count) {
      await play(host, "session:end");
      await all(players, "end after hand", s => s.game?.sessionPhase === "ending");
    }
    let { game } = await until(host, "turn", s => s.game?.actorAccountId);
    let actions = 0;
    while (game.actorAccountId) {
      const actor = players.find(p => p.accountId === game.actorAccountId);
      assert.ok(actor);
      const version = game.gameVersion;
      const turn = await until(actor, "actor snapshot", s => s.game?.gameVersion === version && s.game.actorAccountId === actor.accountId);
      assert.equal(turn.game.revealedCards.length, 0);
      const legal = turn.game.legalActions;
      const fold = n === 1 || (n > 2 && actions > 0);
      assert.ok(fold ? legal.canFold : legal.canCheck || legal.callAmount > 0);
      await playAction(actor, fold);
      actions++;
      ({ game } = await until(host, "action " + actions, s => s.game?.gameVersion > version));
    }
    const settled = await all(players, "committed result", s => s.game?.handNumber === n && s.game.handPhase === "result");
    const result = settled[0].game.handResult;
    stacks = result.finalStacks;
    assert.equal(result.manualActionAccountIds.length, n === 1 ? players.length - 1 : players.length);
    assert.equal(result.finalStacks.reduce((sum, p) => sum + p.amount, 0), players.length * 1000);
    assert.equal(result.revealedCards.length, n === 2 ? players.length : 0);
    for (const [i, { game: view }] of settled.entries()) {
      assert.ok(view.handResult.handId === result.handId);
      assert.ok(gameViewSchema.safeParse(view).success);
      assert.ok(isDeepStrictEqual(view.handResult.finalStacks, result.finalStacks));
      assert.equal(view.handResult.rewardReceipts.length, 1);
      assert.ok(view.handResult.rewardReceipts[0].accountId === players[i].accountId);
      assert.equal(view.revealedCards.length, result.revealedCards.length);
      for (const reveal of view.revealedCards) {
        const index = players.findIndex(p => p.accountId === reveal.accountId);
        assert.ok(reveal.cards.every((card, j) => card === deal[index].game.holeCards[j]), "Wrong revealed pair");
      }
    }
    results.push({ id: result.handId, stacks, receipts: settled.map(s => s.game.handResult.rewardReceipts[0]) });
    console.log("Settled hand", n, "with", actions, actions === 1 ? "action" : "actions");
  }
  await verifySession(players, initial, roomId, sessionId, results);
  return first[0].game.authorityBootId;
}

async function verifySession(players, initial, roomId, sessionId, results) {
  const stacks = results.at(-1).stacks;
  const final = await all(players, "standings", s => s.results?.sessionId === sessionId);
  assert.equal(final[0].results.participants.length, players.length);
  for (const row of final[0].results.participants) {
    assert.equal(row.stack, stacks.find(p => p.accountId === row.accountId).amount);
  }
  for (const [i, p] of players.entries()) {
    assert.ok(isDeepStrictEqual(final[i].results, final[0].results), "Standings disagree");
    const history = await p.get("rooms/" + roomId + "/hands?sessionId=" + sessionId);
    assert.ok(handHistorySchema.safeParse(history).success);
    assert.equal(history.hands.length, results.length);
    for (const [j, hand] of history.hands.entries()) {
      const expected = results.at(-1 - j);
      assert.ok(hand.handId === expected.id);
      assert.ok(isDeepStrictEqual(hand.finalStacks, expected.stacks));
      assert.equal(hand.rewardReceipts.length, 1);
      assert.ok(isDeepStrictEqual(hand.rewardReceipts[0], expected.receipts[i]));
    }
    const earned = history.hands.flatMap(h => h.rewardReceipts).reduce((sum, r) => sum + r.grantedParticipation + r.grantedBonus, 0);
    const wallet = await p.get("wallet");
    assert.equal(wallet.balance, initial[i].balance + earned);
    if (results.length === capHands) {
      assert.equal(wallet.utcDate, initial[i].utcDate, "Rerun the daily cap scenario within a single UTC day");
      assert.equal(wallet.earnedToday, wallet.dailyCap);
      assert.equal(history.hands[0].rewardReceipts[0].reason, "DAILY_CAP");
      assert.equal(earned, wallet.dailyCap);
    }
  }
}

async function purchase(host, price) {
  const { page } = host;
  const before = await host.get("wallet");
  assert.ok(before.balance >= price);
  async function click(x, y, path) {
    const response = page.waitForResponse(r => r.url().endsWith("/api/" + path));
    await page.mouse.click(x, y);
    const result = await response;
    assert.ok(result.ok());
    await page.waitForTimeout(800); // Let Godot consume the HTTP reply before the next click.
    return (await result.json()).data;
  }
  await click(105, 332, "banner");
  const receipt = await click(390, 444, "pulls");
  assert.equal(receipt.cost, price);
  await click(518, 485, "banner");
  await page.mouse.click(518, 563);
  const inventory = await click(105, 259, "collection");
  assert.equal(inventory.items.length, 1);
  const item = inventory.items[0].item;
  assert.equal(item.id, receipt.results[0].itemId);
  await click(690, 324, "equipment/" + item.slot);
  await host.signInAgain();
  assert.equal((await host.get("collection")).equipment[item.slot].itemId, item.id);
  assert.equal((await host.get("wallet")).balance, before.balance - price);
  console.log("Earned tickets, purchase, equip and new sign-in passed");
  return item;
}

async function practice(host) {
  const before = await host.get("wallet");
  await command(host, "addBot", 1);
  await until(host, "practice bot", s => s.room?.bots?.length === 1);
  await play(host, "session:start");
  await until(host, "practice deal", s => s.game?.mode === "practice");
  await play(host, "session:end");
  const state = await until(host, "practice turn", s => s.game?.actorAccountId === host.accountId || s.results);
  if (!state.results) await host.page.mouse.click(360, 670);
  const { results } = await until(host, "practice results", s => s.results?.mode === "practice");
  const history = await host.get("rooms/" + results.roomId + "/hands?sessionId=" + results.sessionId);
  assert.equal(history.hands.length, 1);
  assert.equal(history.hands[0].rewardReceipts?.length ?? 0, 0);
  assert.equal((await host.get("wallet")).balance, before.balance);
  await command(host, "removeBot", state.room.bots[0].botId);
  await until(host, "remove bot", s => !s.room.bots?.length);
  console.log("Practice balance unchanged");
}

async function recovery(env, host, guest, item) {
  const players = [host, guest];
  await join(guest, 1, await copyInvite(host));
  await all(players, "both seats", s => s.room?.members.length === 2);
  await play(host, "session:start");
  const deals = await all(players, "live deal", s => s.game?.handPhase === "preflop");
  checkDeal(deals);
  const before = deals[1].game;
  await env.connection.drop();
  await until(host, "guest disconnected", s => member(guest, s.room)?.connected === false);
  const restored = await until(guest, "reconnected hand", s =>
    s.game?.handId === before.handId && s.game.snapshotRevision > before.snapshotRevision);
  const after = restored.game;
  assert.ok(after.authorityBootId === before.authorityBootId && after.sessionId === before.sessionId);
  assert.ok(isDeepStrictEqual(after.holeCards, before.holeCards), "Private cards changed");
  assert.ok(isDeepStrictEqual(after.participants, before.participants), "Seats or stacks changed");
  assert.equal(after.deadline, before.deadline);
  assert.equal(after.gameVersion, before.gameVersion);
  assert.ok(restored.turnMs > 0 && restored.turnMs < deals[1].turnMs);
  await command(guest, "claimControl");
  await until(guest, "control after reconnect", s => s.game?.control.isController);
  console.log("Live reconnect preserved seat, stack, cards and deadline");

  const actor = players.find(p => p.accountId === after.actorAccountId);
  await playAction(actor, true);
  const next = await all(players, "second hand", s => s.game?.handNumber === 2 && s.game.handPhase === "preflop");
  const interrupted = next[0].game;
  assert.ok(interrupted.handResult.handId === before.handId);
  const wallets = await Promise.all(players.map(p => p.get("wallet")));
  const { db } = env;
  assert.equal(await db.collection("hands").countDocuments({ _id: interrupted.handId, status: "PENDING" }), 1);
  await env.restart();
  await all(players, "clean lobby after restart", s => !s.room && !s.game && !s.results && !s.invite);
  assert.equal(await db.collection("rooms").countDocuments({ _id: before.roomId, status: "CLOSED" }), 1);
  assert.equal(await db.collection("gameSessions").countDocuments({
    _id: before.sessionId, status: "ABORTED", abortReason: "RESTARTED",
  }), 1);
  assert.equal(await db.collection("activeParticipants").countDocuments({ sessionId: before.sessionId }), 0);
  assert.equal(await db.collection("hands").countDocuments({ _id: interrupted.handId, status: "ABORTED" }), 1);
  assert.equal(await db.collection("rewardReceipts").countDocuments({ handId: interrupted.handId }), 0);
  assert.equal(await db.collection("ticketLedger").countDocuments({ sourceId: interrupted.handId }), 0);
  assert.equal(await db.collection("hands").countDocuments({ _id: before.handId, status: "COMPLETED" }), 1);
  assert.equal(await db.collection("rewardReceipts").countDocuments({ handId: before.handId }), 2);
  for (const [i, player] of players.entries()) {
    assert.equal(await player.get("rooms/current"), null);
    assert.ok(isDeepStrictEqual(await player.get("wallet"), wallets[i]), "Wallet changed during restart");
  }
  assert.equal((await host.get("collection")).equipment[item.slot].itemId, item.id);
  console.log("Restart aborted only the interrupted hand and preserved receipts, wallets and equipment");
  await command(host, "create", "Fresh");
  const fresh = await until(host, "fresh room", s => s.invite);
  assert.ok(fresh.room.roomId !== before.roomId);
  await join(guest, 1, await copyInvite(host));
  const boot = await session(players, 2, item);
  assert.ok(boot && boot !== before.authorityBootId, "Expected a new authority after restart");
  await leave(guest);
  await leave(host);
}

async function playAction(actor, fold) {
  if (actor.mobile) await actor.page.touchscreen.tap(fold ? 64 : 180, 604);
  else await actor.page.mouse.click(fold ? 360 : 640, 670);
}

await withGame({ rooms: true }, async env => {
  env.errors = [];
  const drill = process.argv.includes("--recovery");
  if (drill) env.connection = {};
  const host = await register(env, 0);
  const guest = await register(env, 1);
  await enter(env, host, guest);
  // Five hands fund a purchase while leaving room for more rewards.
  await session([host, guest], drill ? 5 : capHands);
  if (!drill) console.log("Both accounts reached the daily cap through play");
  await leave(guest);
  await leave(host);
  const item = await purchase(host, env.banner.prices.single);
  await command(host, "create", "Six");
  await until(host, "second room", s => s.invite);
  if (drill) {
    await recovery(env, host, guest, item);
    assert.deepEqual(env.errors, []);
    console.log("Fresh session after restart passed");
    return;
  }
  await practice(host);
  // Reload to leave the practice scoreboard and exercise room restoration.
  await host.page.reload();
  const restored = await until(host, "restore room", s => s.room);
  if (!restored.room.control.isController) {
    await host.page.mouse.click(518, 490);
    await until(host, "restore control", s => s.room?.control.isController);
  }
  await command(host, "rotateInvite");
  await until(host, "new room invite", s => s.invite);
  const token = await copyInvite(host);
  const players = [host, guest];
  for (let i = 2; i < 6; i++) players.push(await register(env, i));
  for (let i = 1; i < players.length; i++) await join(players[i], i, token);
  await session(players, 2, item);
  for (const p of players.reverse()) await leave(p);
  assert.deepEqual(env.errors, []);
  console.log("Six-player standings, history, wallets and equipment passed");
});
