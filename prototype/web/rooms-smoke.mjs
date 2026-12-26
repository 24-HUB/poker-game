import assert from "node:assert/strict";
import { createServer } from "node:http";
import { createRequire } from "node:module";
import { readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import { bannerVersionSchema, pullRequestSchema, pullReceiptSchema } from "../../packages/contracts/dist/index.js";
import { handHistorySchema, collectionViewSchema, equipmentUpdateSchema, equipmentViewSchema, walletViewSchema, gameCommandSchema, gameViewSchema, roomCommandSchema } from "../../packages/contracts/dist/index.js";

const { chromium, expect } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");
const { Server } = createRequire(new URL("../../apps/server/package.json", import.meta.url))("socket.io");
const site = new URL("./dist/site/", import.meta.url);
const catalogue = JSON.parse(await readFile(new URL("../../apps/web/public/art/cosmetics/manifest.json", import.meta.url), "utf8"));
const item = id => catalogue.items.find(entry => entry.id === id);
const browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });

async function check(mobile) {
  const accountId = "sample";
  const member = { accountId, displayName: "Sora", seat: 0, connected: true };
  const room = { roomId: "test", title: "Tea", hostAccountId: mobile ? "host" : accountId, revision: 1,
    control: { epoch: 1, isController: true }, phase: "waiting", members: [member], sessionId: null };
  const botId = "bot:12345678-1234-4123-8123-123456789abc";
  let active = false, client;
  const commands = [], errors = [];
  const poker = [];
  let game;
  function start() {
    Object.assign(room, { sessionId: "session", phase: "playing", revision: 13 });
    game = gameViewSchema.parse({
      roomId: room.roomId, authorityBootId: "boot", sessionId: room.sessionId,
      handId: "first", handNumber: 1, gameVersion: 3, snapshotRevision: 8,
      sessionPhase: "playing", handPhase: "flop", smallBlind: 10, bigBlind: 20,
      smallBlindSeat: 1, bigBlindSeat: 2, buttonSeat: 1, currentBet: 20,
      participants: room.members.map(player => ({ ...player, stack: 980, streetContribution: 0,
        equipment: player.accountId === accountId
          ? { avatar: item("astral-empress-avatar"), cardBack: null }
          : { avatar: item("star-scout-avatar"), cardBack: item("comet-mage-cardBack") },
        totalContribution: 20, folded: false, allIn: false })),
      board: [0, 18, 36], pots: [{ amount: 40, eligibleAccountIds: [accountId, "other"] }],
      actorAccountId: accountId, serverTime: new Date().toISOString(),
      deadline: new Date(Date.now()+30000).toISOString(), holeCards: [51, 38], revealedCards: [],
      legalActions: { canFold: true, canCheck: false, callAmount: 20,
        raise: { minRaiseTo: 40, maxRaiseTo: 980, amountStep: 10, shortAllInOnly: false } },
      control: room.control, handResult: null, sessionResult: null,
    });
  }
  const reads = [], writes = [];
  const banner = bannerVersionSchema.parse({
    id: "stars", version: "stars-v1", name: "Celestial Companions",
    prices: { single: 5, ten: 50 }, weights: { R: 70, SR: 25, SSR: 5 },
    guarantees: { sr: 10, ssr: 90 },
    items: JSON.parse(await readFile(new URL("../../apps/web/public/art/cosmetics/manifest.json", import.meta.url), "utf8")).items,
  });
  let receipt, posts = 0, lookups = 0;
  const equipment = { avatar: { itemId: null, revision: 0 }, cardBack: { itemId: "eclipse-oracle-cardBack", revision: 1 } };
  const owned = id => ({
    item: banner.items.find(entry => entry.id === id),
    acquiredAt: "2026-01-01T00:00:00Z",
  });
  const historyReads = [];
  let completedHand;
  let thirdHand;
  const http = createServer(async (req, res) => {
    const send = data => {
      res.setHeader("Content-Type", "application/json");
      res.end(JSON.stringify({ data, error: null }));
    };
    if (req.url.startsWith("/api/rooms/test/hands?")) {
      assert.equal(req.method, "GET");
      historyReads.push(req.url);
      if ([1, 3, 5].includes(historyReads.length)) return res.writeHead(503).end();
      if (thirdHand && (!req.url.includes("beforeHandNumber") || req.url.endsWith("&beforeHandNumber=4"))) {
        return send(handHistorySchema.parse({ hands: [thirdHand], nextBeforeHandNumber: 3 }));
      }
      const earlier = req.url.endsWith("&beforeHandNumber=2");
      if (thirdHand && earlier) {
        return send(handHistorySchema.parse({ hands: [completedHand], nextBeforeHandNumber: null }));
      }
      const hand = earlier ? { ...completedHand, mode: "practice", rewardReceipts: [] }
        : { ...completedHand, handNumber: 2, handId: "second",
            rewardReceipts: completedHand.rewardReceipts.map(r => ({ ...r, handId: "second" })) };
      if (!earlier) {
        const winner = hand.winners[0];
        hand.presentation = {
          version: 1, outcomeReason: "showdown", board: [0, 18, 36, 42, 27], rankings: [], uncalledReturns: [],
          participants: game.participants.map(({ accountId, displayName, seat }) =>
            ({ accountId, displayName, seat, folded: false })),
          pots: [{ amount: 40, eligibleAccountIds: [accountId, "other"], winners: [winner],
            payouts: [{ accountId: winner, amount: 40 }] }],
        };
        const detail = hand.presentation;
        hand.revealedCards = [{ accountId, cards: [51, 38] }, { accountId: "other", cards: [10, 23] }];
        if (mobile) {
          detail.rankings = [
            { accountId, handName: "Pair of aces", rank: { category: 1, tiebreak: [14, 12, 7, 5] },
              bestFive: [51, 38, 36, 18, 42], combinationCards: [51, 38], kickers: [12, 7, 5], playsBoard: false },
            { accountId: winner, handName: "Three of a kind, queens", rank: { category: 3, tiebreak: [12, 7, 5] },
              bestFive: [10, 23, 36, 18, 42], combinationCards: [10, 23, 36], kickers: [7, 5], playsBoard: false },
          ];
          for (const seat of [1, 3, 4, 5]) {
            const id = "folded-" + seat;
            detail.participants.push({ accountId: id, displayName: "Player " + (seat + 1), seat, folded: true });
            hand.contributions = [...hand.contributions, { accountId: id, amount: 0 }];
            hand.payouts = [...hand.payouts, { accountId: id, amount: 0 }];
            hand.finalStacks = [...hand.finalStacks, { accountId: id, amount: 1000 }];
          }
        } else {
          detail.board = [8, 9, 10, 11, 12];
          hand.revealedCards[1].cards = [21, 22];
          hand.winners = [accountId, "other"];
          hand.rewardReceipts = hand.rewardReceipts.map(r => ({ ...r, requestedBonus: 0, grantedBonus: 0 }));
          hand.payouts = hand.winners.map(accountId => ({ accountId, amount: 20 }));
          hand.finalStacks = hand.winners.map(accountId => ({ accountId, amount: 1000 }));
          detail.pots[0].winners = hand.winners;
          detail.pots[0].payouts = hand.payouts;
          detail.rankings = hand.winners.map(accountId => ({
            accountId, handName: "Straight flush, ace high", rank: { category: 8, tiebreak: [14] },
            bestFive: detail.board, combinationCards: detail.board, kickers: [], playsBoard: true,
          }));
        }
      }
      return send(handHistorySchema.parse({ hands: [hand], nextBeforeHandNumber: earlier ? null : 2 }));
    }
    if (req.url === "/api/banner") return send(banner);
    if (req.url === "/api/pulls") {
      assert.equal(req.method, "POST");
      let body = "";
      for await (const chunk of req) body += chunk;
      const input = pullRequestSchema.parse(JSON.parse(body));
      assert.equal(input.count, mobile ? 10 : 1);
      assert.equal(input.bannerVersion, banner.version);
      const progress = { sinceSr: 0, sinceSsr: 0 };
      const draws = [10, 1, 2, 3, 4, 5, 6, 7, 8, 1];
      receipt = pullReceiptSchema.parse({ ...input, cost: mobile ? 50 : 5, walletRevision: 6,
        committedAt: new Date().toISOString(), progress,
        results: draws.slice(0, input.count).map((index, i) => {
          const item = banner.items[index];
          return { item, itemId: item.id, rarity: item.rarity, duplicate: i === 9, progress };
        }),
      });
      posts++;
      return res.writeHead(502).end();
    }
    if (receipt && req.url === "/api/pulls/" + receipt.requestId) {
      lookups++;
      return send(receipt);
    }
    if (req.url === "/api/wallet" || req.url.startsWith("/api/collection")) {
      reads.push(req.method + " " + req.url);
      if (reads.length === 1) return res.writeHead(503).end();
      if (req.url === "/api/wallet") return send(walletViewSchema.parse({
        balance: (mobile ? 50 : 37) - (receipt?.cost ?? 0), revision: receipt ? 6 : 5,
        utcDate: "2026-01-01", earnedToday: mobile ? 20 : 7, dailyCap: 20, remainingToday: mobile ? 0 : 13,
      }));
      if (req.url === "/api/collection") return send(collectionViewSchema.parse({
        items: [owned("comet-mage-avatar")], equipment, nextCursor: "mage",
      }));
      if (req.url === "/api/collection?after=mage") return send(collectionViewSchema.parse({
        items: [owned("eclipse-oracle-cardBack")], equipment, nextCursor: null,
      }));
    }
    if (req.url.startsWith("/api/equipment/")) {
      assert.equal(req.method, "PUT");
      const slot = req.url.split("/").pop();
      let body = "";
      for await (const chunk of req) body += chunk;
      const update = equipmentUpdateSchema.parse(JSON.parse(body));
      writes.push({ slot, ...update });
      if (writes.length === 1) {
        // Another tab updated the slot. The client must read it before retrying.
        equipment.avatar.revision = 2;
        return res.writeHead(409, { "Content-Type": "application/json" }).end(JSON.stringify({
          data: null, error: { code: "REVISION_CONFLICT", message: "Refresh equipment." },
        }));
      }
      assert.equal(update.expectedRevision, equipment[slot].revision);
      equipment[slot] = { itemId: update.itemId, revision: update.expectedRevision + 1 };
      return send(equipmentViewSchema.parse(equipment));
    }
    if (req.url === "/api/me") return send({ accountId, displayName: member.displayName });
    if (req.url === "/api/rooms/current") return send(active ? { roomId: room.roomId, title: room.title, phase: room.phase } : null);
    if (req.url === "/api/auth/sign-out") return send(null);
    const name = req.url === "/" ? "index.html" : req.url.slice(1);
    if (!/^index[.\w]+$|^(socket\.io\.min|rooms|pulls)\.js$/.test(name)) return res.writeHead(404).end();
    const type = { html: "text/html", js: "text/javascript", wasm: "application/wasm", png: "image/png" };
    res.setHeader("Content-Type", type[name.split(".").pop()] ?? "application/octet-stream");
    if (name === "index.wasm") res.setHeader("Content-Encoding", "gzip");
    let body = await readFile(new URL(name === "index.wasm" ? name + ".gz" : name, site));
    if (name === "index.html") body = body.toString().replace("<html", '<html data-club-auth="same-origin" data-club-rooms="same-origin"');
    res.end(body);
  });
  const io = new Server(http, { serveClient: false });
  io.on("connection", socket => {
    client = socket;
    socket.emit("connection:ready", { authorityBootId: "boot" });
    socket.onAny((type, command, ack) => {
      if (!type.startsWith("room:")) {
        assert.equal(gameCommandSchema.safeParse(command).success, true);
        assert.equal(type, command.type);
        poker.push(command);
        if (type === "session:start") start();
        if (type === "session:end") {
          game.sessionPhase = "ending";
          game.snapshotRevision++;
        }
        if (type === "game:action" && game.gameVersion === 3) {
          game.snapshotRevision++;
          game.gameVersion++;
          game.actorAccountId = "other";
          return socket.conn.close();
        }
        return ack({ data: { game, outcome: null }, error: null });
      }
      assert.equal(roomCommandSchema.safeParse(command).success, true);
      assert.equal(type, command.type);
      commands.push(command);
      if (type === "room:leave") {
        active = false;
        socket.emit("room:closed", { roomId: room.roomId, reason: "LEFT" });
        return ack({ data: { room: null }, error: null });
      }
      active = true;
      if (type === "room:takeSeat") {
        member.seat = command.seat;
        room.revision++;
        if (commands.length === 2) return socket.conn.close(); // Drop the first acknowledgement.
      }
      if (type === "room:claimControl") {
        room.revision = 6;
        room.control.epoch = 5;
      }
      if (type === "room:addBot") {
        room.bots = [{ botId, seat: command.seat, displayName: "Bot 1" }];
        room.revision++;
      }
      if (type === "room:removeBot") {
        assert.equal(command.botId, botId);
        room.bots = [];
        room.revision++;
      }
      const data = { room };
      if (type === "room:create" || type === "room:rotateInvite") {
        data.invitation = { token: "fixture", expiresAt: new Date(Date.now()+60000).toISOString() };
      }
      ack({ data, error: null });
    });
  });
  await new Promise(resolve => http.listen(0, "127.0.0.1", resolve));
  const viewport = mobile ? { width: 360, height: 640 } : { width: 1280, height: 720 };
  const page = await browser.newPage({ viewport, reducedMotion: mobile ? "reduce" : "no-preference", isMobile: mobile, hasTouch: mobile });
  page.on("pageerror", e => errors.push(e.message));
  page.on("console", m => {
    if (/SCRIPT ERROR|^ERROR:/.test(m.text())) errors.push(m.text());
  });
  const tap = (x,y,mx,my) => mobile ? page.touchscreen.tap(mx,my) : page.mouse.click(x,y);
  const wait = () => page.waitForTimeout(650);
  const received = async (index, type) => {
    await expect.poll(() => commands[index]?.type, { timeout: 12000 }).toBe("room:" + type);
    await wait();
  };
  try {
    await page.goto("http://127.0.0.1:" + http.address().port);
    await expect.poll(() => Boolean(client), { timeout: 20000 }).toBe(true);
    await wait();
    await tap(105,259,96,602);
    await expect.poll(() => reads.length).toBe(1);
    await wait();
    const verified = page.waitForResponse(r => new URL(r.url()).pathname === "/api/me" && r.ok());
    await tap(518,380,180,344);
    await expect.poll(() => reads.length).toBe(4);
    assert.deepEqual(reads, ["GET /api/wallet", "GET /api/wallet", "GET /api/collection", "GET /api/collection?after=mage"]);
    await verified;
    await page.waitForTimeout(1200);
    await tap(690,324,290,298);
    await expect.poll(() => reads.length, { timeout: 12000 }).toBe(7);
    await page.waitForTimeout(1200);
    assert.deepEqual(writes, [{ slot: "avatar", itemId: "comet-mage-avatar", expectedRevision: 0 }]);
    await tap(690,324,290,298);
    await expect.poll(() => writes.length).toBe(2);
    await page.waitForTimeout(1200);
    assert.deepEqual(writes[1], { slot: "avatar", itemId: "comet-mage-avatar", expectedRevision: 2 });
    await tap(690,249,290,214);
    await expect.poll(() => writes.length).toBe(3);
    await page.waitForTimeout(1200);
    assert.deepEqual(writes[2], { slot: "cardBack", itemId: null, expectedRevision: 1 });
    await page.screenshot({ path: fileURLToPath(new URL("./dist/" + viewport.width + "-collection.png", import.meta.url)) });
    await tap(518,563,180,602);
    await wait();
    await tap(105,332,264,602);
    await expect.poll(() => reads.length).toBe(8);
    await wait();
    const capture = name => page.screenshot({ path: fileURLToPath(new URL("./dist/" + viewport.width + "-" + name + ".png", import.meta.url)) });
    await capture("pulls");
    await tap(390,444,180,468);
    await expect.poll(() => posts).toBe(1);
    await wait();
    await tap(518,563,180,602);
    await wait();
    await tap(105,332,264,602);
    await wait();
    await tap(518,485,180,475);
    await expect.poll(() => lookups).toBe(1);
    await wait();
    await capture("receipt");
    if (mobile) {
      const art = () => page.screenshot({ clip: { x: 140, y: 166, width: 80, height: 80 } });
      const first = await art();
      let previous = first;
      for (let i = 1; i < 10; i++) {
        await page.touchscreen.tap(62 + (i % 5) * 59, 349 + Math.floor(i / 5) * 57);
        await expect.poll(async () => (await art()).equals(previous)).toBe(false);
        previous = await art();
      }
      await capture("duplicate");
      await page.touchscreen.tap(62, 349);
      await expect.poll(async () => (await art()).equals(first)).toBe(true);
      assert.equal(lookups, 1);
      assert.equal(posts, 1);
    }
    await tap(518,485,180,475);
    await expect.poll(() => reads.length).toBe(9);
    assert.equal(posts, 1);
    assert.equal(await page.evaluate(() => sessionStorage.getItem("poker.pendingPull.sample")), null);
    await wait();
    await tap(518,563,180,602);
    await wait();
    await tap(105,186,176,602);
    await expect.poll(() => reads.length).toBe(10);
    await wait();
    await capture("wallet");
    await tap(518,501,180,475);
    await expect.poll(() => reads.length).toBe(11);
    assert.deepEqual(reads.slice(9), ["GET /api/wallet", "GET /api/wallet"]);
    await wait();
    await tap(518,563,180,602);
    await wait();
    await tap(500,350,180,378);
    await wait();
    await tap(500,342,180,286);
    await page.keyboard.type(mobile ? "fixture" : "Tea");
    await tap(500,450,180,380);
    await received(0, mobile ? "join" : "create");
    assert.equal(commands[0].authorityBootId, "boot");
    assert.equal(mobile ? commands[0].token : commands[0].title, mobile ? "fixture" : "Tea");
    await tap(630,270,250,216);
    await received(2, "takeSeat");
    assert.deepEqual(commands[1], commands[2]);
    assert.equal(commands[1].seat, 1);
    client.conn.close();
    await received(3, "sync");
    assert.equal(commands[3].roomId, room.roomId);
    client.emit("room:snapshot", { ...room, revision: 5, control: { epoch: 4, isController: !mobile } });
    client.emit("room:snapshot", room);
    await wait();
    await tap(510,490,180,410);
    await received(4, mobile ? "claimControl" : "rotateInvite");
    if (!mobile) {
      assert.equal(commands[4].controlEpoch, 4);
      room.control.epoch = 4;
    }
    await page.screenshot({ path: fileURLToPath(new URL("./dist/" + viewport.width + "-room.png", import.meta.url)) });
    const toggleBots = () => tap(518,210,180,164);
    if (mobile) {
      // A guest cannot activate bot controls before becoming host.
      await toggleBots();
      await wait();
      await tap(630,408,250,335);
      await received(5, "takeSeat");
      assert.equal(commands[5].seat, 5);
      await tap(630,270,250,216);
      await received(6, "takeSeat");
    }
    const addIndex = commands.length;
    room.hostAccountId = accountId;
    room.revision = 9;
    client.emit("room:snapshot", room);
    await wait();
    await toggleBots();
    await wait();
    await tap(630,270,250,216); // Occupied by a human.
    await tap(630,408,250,335);
    await received(addIndex, "addBot");
    assert.equal(commands[addIndex].seat, 5);
    assert.equal(commands[addIndex].controlEpoch, room.control.epoch);
    await page.screenshot({ path: fileURLToPath(new URL("./dist/" + viewport.width + "-bots.png", import.meta.url)) });
    await tap(630,408,250,335);
    await received(addIndex + 1, "removeBot");
    assert.equal(commands[addIndex + 1].controlEpoch, room.control.epoch);
    await toggleBots();
    await wait();
    if (mobile) room.hostAccountId = "host";
    room.members.push({ accountId: "other", displayName: "Miu", seat: 2, connected: true });
    room.revision = 12;
    if (mobile) start();
    client.emit("room:snapshot", room);
    await wait();
    if (!mobile) await tap(630,570);
    const moves = () => poker.filter(c => c.type === "game:action");
    const synced = () => poker.filter(c => c.type === "game:sync").length;
    await expect.poll(synced).toBe(1);
    await wait();
    if (!mobile) assert.equal(poker[0].type, "session:start");
    await page.screenshot({ path: fileURLToPath(new URL("./dist/" + viewport.width + "-live.png", import.meta.url)) });
    // Sample only the opponent's portrait and card interiors, away from the clock and chips.
    const patch = (x, y) => page.screenshot({ clip: { x: x - 8, y: y - 8, width: 16, height: 16 } });
    const portrait = () => mobile ? patch(180, 95) : patch(432, 122);
    const backs = () => mobile ? patch(124, 86) : patch(520, 98);
    const equippedPortrait = await portrait();
    const equippedBacks = await backs();
    client.emit("game:snapshot", { ...game, gameVersion: 99, snapshotRevision: 7 });
    client.emit("game:snapshot", { ...game, gameVersion: 99, snapshotRevision: 10, sessionId: "old" });
    client.emit("game:snapshot", { ...game, gameVersion: 99, snapshotRevision: 11, authorityBootId: "old" });
    await wait();
    // The room should not grant extra time when returning after a turn expires.
    game.snapshotRevision++;
    client.emit("game:snapshot", { ...game, deadline: new Date(Date.parse(game.serverTime) + 4000).toISOString() });
    await wait();
    await tap(640,35,50,30);
    await wait();
    const returnLabel = history => page.screenshot({ clip: mobile
      ? { x: 190, y: history ? 528 : 465, width: 144, height: 28 }
      : { x: 535, y: history ? 566 : 556, width: 200, height: 30 } });
    const roomTurn = await returnLabel(false);
    await capture("room-turn");
    await expect.poll(async () => (await returnLabel(false)).equals(roomTurn)).toBe(false);
    await page.waitForTimeout(3000);
    await tap(630,570,250,480);
    await wait();
    await tap(360,670,55,600);
    await wait();
    assert.equal(moves().length, 0, "Returning after expiry must not let a fold through");
    game.snapshotRevision++;
    client.emit("game:snapshot", game);
    await wait();
    const amount = () => page.screenshot({ clip: mobile
      ? { x: 148, y: 530, width: 64, height: 34 }
      : { x: 1118, y: 655, width: 64, height: 32 } });
    const minimum = await amount();
    await tap(1215,612,330,547); // Maximum
    await wait();
    const maximum = await amount();
    assert.ok(!maximum.equals(minimum));
    await tap(1026,612,30,547); // Minimum
    await wait();
    assert.ok((await amount()).equals(minimum));
    await tap(1152,612,283,547); // Pot
    await wait();
    const pot = await amount();
    assert.ok(!pot.equals(minimum) && !pot.equals(maximum));
    await tap(1089,612,77,547); // Half pot
    await wait();
    const half = await amount();
    assert.ok(!half.equals(pot) && !half.equals(minimum));
    assert.equal(moves().length, 0, "Size selection cannot send an action");
    await capture("sizing");
    if (!mobile) await tap(1207,671);
    await tap(914,670,180,600);
    await expect.poll(synced, { timeout: 12000 }).toBe(2);
    assert.equal(moves().length, 2);
    assert.deepEqual(moves()[0], moves()[1]);
    assert.equal(moves()[0].expectedGameVersion, 3);
    assert.equal(moves()[0].handId, "first");
    assert.deepEqual(moves()[0].action, mobile ? { type: "call" } : { type: "raise", raiseTo: 60 });
    await wait();
    assert.ok((await portrait()).equals(equippedPortrait), "Reconnect must preserve the hand avatar");
    assert.ok((await backs()).equals(equippedBacks), "Reconnect must preserve the hand back");
    await tap(360,670,55,600);
    await wait();
    assert.equal(moves().length, 2);
    // A zero stack can mean either an all-in bet or elimination in a prior hand.
    const [hero, rival] = game.participants;
    const third = { ...rival, accountId: "third", displayName: "Ren", seat: 3, stack: 1980 };
    const out = player => ({ ...player, stack: 0, totalContribution: 0 });
    const observe = (participants, holeCards, smallBlindSeat) => client.emit("game:snapshot", gameViewSchema.parse({
      ...game, snapshotRevision: ++game.snapshotRevision, participants, holeCards,
      actorAccountId: "third", buttonSeat: smallBlindSeat, smallBlindSeat, bigBlindSeat: 3,
      pots: [{ amount: 40, eligibleAccountIds: participants.filter(p => p.totalContribution).map(p => p.accountId) }],
      legalActions: { canFold: false, canCheck: false, callAmount: 0, raise: null },
    }));
    observe([hero, out(rival), third], game.holeCards, hero.seat);
    await expect.poll(async () => (await backs()).equals(equippedBacks)).toBe(false);
    await capture("out-opponent");
    observe([out(hero), { ...rival, stack: 0, allIn: true }, { ...third, stack: 2960 }], null, rival.seat);
    await expect.poll(async () => (await backs()).equals(equippedBacks)).toBe(true);
    await capture("out-watching");
    const betLabel = () => page.screenshot({ clip: mobile
      ? { x: 120, y: 362, width: 120, height: 16 }
      : { x: 550, y: 446, width: 180, height: 24 } });
    const watchingBet = await betLabel();
    await tap(360,670,55,600);
    await wait();
    assert.equal(moves().length, 2, "Watching after elimination cannot send a poker action");
    game.actorAccountId = accountId;
    game.currentBet = 0;
    game.legalActions = { canFold: true, canCheck: true, callAmount: 0, raise: null };
    game.snapshotRevision++;
    client.emit("game:snapshot", game);
    await expect.poll(async () => (await betLabel()).equals(watchingBet)).toBe(false);
    const noBet = await betLabel();
    await tap(640,670,55,600);
    await expect.poll(() => moves().length).toBe(3);
    assert.equal(moves()[2].action.type, mobile ? "fold" : "check");
    const foldWinner = mobile ? "other" : accountId;
    const amounts = (mine, theirs) => [{ accountId, amount: mine }, { accountId: "other", amount: theirs }];
    game = gameViewSchema.parse({
      ...game, handPhase: "result", currentBet: 20, actorAccountId: null, deadline: null, snapshotRevision: game.snapshotRevision + 1,
      nextTransition: mobile ? "session-end" : "next-hand",
      nextTransitionAt: new Date(Date.parse(game.serverTime) + 5000).toISOString(),
      participants: game.participants.map(player => ({ ...player, folded: player.accountId !== foldWinner,
        stack: player.accountId === foldWinner ? 1020 : 980 })),
      handResult: {
        presentation: {
          version: 1, outcomeReason: "fold", board: game.board, rankings: [], uncalledReturns: [],
          participants: game.participants.map(({ accountId, displayName, seat }) =>
            ({ accountId, displayName, seat, folded: accountId !== foldWinner })),
          pots: [{ amount: 40, eligibleAccountIds: [foldWinner], winners: [foldWinner],
            payouts: [{ accountId: foldWinner, amount: 40 }] }],
        },
        handId: game.handId, sessionId: game.sessionId, handNumber: game.handNumber,
        completedAt: "2026-01-01T12:00:00Z", completedDateUtc: "2026-01-01", rulesVersion: 1,
        contributions: amounts(20, 20), payouts: mobile ? amounts(0, 40) : amounts(40, 0),
        finalStacks: mobile ? amounts(980, 1020) : amounts(1020, 980),
        manualActionAccountIds: [accountId], winners: [mobile ? "other" : accountId], revealedCards: [],
        rewardReceipts: [{ accountId, handId: game.handId, policyVersion: 1, completedDateUtc: "2026-01-01",
          qualified: true, reason: mobile ? "DAILY_CAP" : "AWARDED", requestedParticipation: 1,
          requestedBonus: mobile ? 0 : 1, grantedParticipation: mobile ? 0 : 1, grantedBonus: mobile ? 0 : 1 }],
      },
    });
    completedHand = game.handResult;
    client.emit("game:snapshot", game);
    await wait();
    await capture("reward");
    assert.ok((await betLabel()).equals(noBet), "Settlement hides even a nonzero street bet");
    const footer = () => page.screenshot({ clip: mobile
      ? { x: 12, y: 535, width: 336, height: 90 }
      : { x: 230, y: 622, width: 820, height: 80 } });
    const resultPanel = await footer();
    const countdown = () => page.screenshot({ clip: mobile
      ? { x: 102, y: 215, width: 156, height: 18 }
      : { x: 541, y: 220, width: 198, height: 24 } });
    const initialTime = await countdown();
    await expect.poll(async () => (await countdown()).equals(initialTime)).toBe(false);
    assert.ok((await footer()).equals(resultPanel), "Result stays visible during countdown");
    assert.equal(moves().length, 3, "Countdown should never act for the player");
    game = gameViewSchema.parse({ ...game, handId: "second", handNumber: 2, nextTransition: null, nextTransitionAt: null,
      snapshotRevision: game.snapshotRevision + 1, gameVersion: game.gameVersion + 1,
      participants: game.participants.map(player => ({ ...player, folded: false, equipment: { avatar: null, cardBack: null } })),
    });
    client.emit("game:snapshot", game);
    await expect.poll(async () => (await portrait()).equals(equippedPortrait)).toBe(false);
    assert.ok(!(await footer()).equals(resultPanel), "Next hand clears the previous result");
    assert.ok(!(await backs()).equals(equippedBacks), "Next hand must restore the default back");
    const historyPath = "/api/rooms/test/hands?sessionId=session";
    await tap(762,39,146,30); // History directly from the table.
    await expect.poll(() => historyReads.length).toBe(1);
    await wait();
    await tap(518,334,180,290); // Retry a failed read.
    await expect.poll(() => historyReads.length).toBe(2);
    await wait();
    const summary = () => page.screenshot({ clip: mobile
      ? { x: 22, y: 118, width: 316, height: 302 }
      : { x: 290, y: 148, width: 456, height: 311 } });
    const latest = await summary();
    await capture("history");
    await tap(690,120,301,95);
    await wait();
    assert.ok(!(await summary()).equals(latest), "Cards opens the public outcome");
    const cards = await summary();
    await capture("cards");
    await tap(690,120,301,95);
    await wait();
    const best = await summary();
    assert.ok(!best.equals(cards), "Open winning five");
    await capture("best-five");
    if (!mobile) {
      await tap(670,503,288,460);
      await wait();
      assert.ok(!(await summary()).equals(best), "View the other split winner");
      await tap(360,503,70,460);
      await wait();
      assert.ok((await summary()).equals(best), "Return to the first winner");
    }
    await tap(518,503,180,460);
    await wait();
    assert.ok((await summary()).equals(cards), "Return to showdown cards");
    await tap(518,503,180,460);
    await wait();
    assert.ok((await summary()).equals(latest), "Cards returns to the selected hand");
    await tap(460,503,140,460);
    await wait();
    const breakdown = await summary();
    assert.ok(!breakdown.equals(latest), "Pots opens the selected hand's breakdown");
    await capture("pots");
    game.snapshotRevision++;
    client.emit("game:snapshot", game);
    await wait();
    assert.ok((await summary()).equals(breakdown), "Live updates preserve the selected pot");
    await tap(518,503,180,460);
    await wait();
    assert.ok((await summary()).equals(latest), "Summary restores the selected hand");
    assert.equal(historyReads.length, 2, "Inspecting pots needs no extra request");
    await tap(672,502,285,460);
    await expect.poll(() => historyReads.length).toBe(3);
    await wait();
    assert.ok((await summary()).equals(latest), "An unavailable older page keeps the current hand");
    await capture("history-retry");
    await tap(672,502,285,460);
    await expect.poll(() => historyReads.length).toBe(4);
    await wait();
    assert.ok(!(await summary()).equals(latest), "Older hand should change the summary");
    const older = await summary();
    await capture("history-older");
    game = gameViewSchema.parse({ ...game, handId: "third", handNumber: 3, snapshotRevision: game.snapshotRevision + 1,
      gameVersion: game.gameVersion + 1, handPhase: "flop", handResult: null, actorAccountId: accountId,
      deadline: new Date(Date.parse(game.serverTime) + 30000).toISOString(),
      legalActions: { canFold: true, canCheck: true, callAmount: 0, raise: null } });
    client.emit("game:snapshot", game);
    await wait();
    const historyTurn = await returnLabel(true);
    await capture("history-turn");
    await expect.poll(async () => (await returnLabel(true)).equals(historyTurn)).toBe(false);
    assert.ok((await summary()).equals(older), "Turn updates preserve the selected hand");
    await tap(355,502,70,460);
    await wait();
    assert.ok((await summary()).equals(latest), "Newer should restore the latest hand after a live update");
    const olderPath = historyPath + "&beforeHandNumber=2";
    assert.deepEqual(historyReads, [historyPath, historyPath, olderPath, olderPath]);
    thirdHand = { ...completedHand, handNumber: 3, handId: "third",
      rewardReceipts: completedHand.rewardReceipts.map(r => ({ ...r, handId: "third" })) };
    game = gameViewSchema.parse({ ...game, handPhase: "result", handResult: thirdHand,
      actorAccountId: null, deadline: null, snapshotRevision: game.snapshotRevision + 1 });
    client.emit("game:snapshot", game);
    await wait();
    await capture("history-new");
    assert.equal(historyReads.length, 4, "A new result should not trigger a history read");
    assert.ok((await summary()).equals(latest), "A new result keeps the current selection");
    await tap(575,502,221,460);
    await expect.poll(() => historyReads.length).toBe(5);
    await wait();
    await capture("history-refresh-retry");
    assert.ok((await summary()).equals(latest), "Failed refresh keeps the loaded hand");
    await tap(575,502,221,460);
    await expect.poll(() => historyReads.length).toBe(6);
    await wait();
    assert.deepEqual(historyReads.slice(4), [historyPath, historyPath]);
    const refreshed = await summary();
    assert.ok(!refreshed.equals(latest), "Retry loads the new hand");
    await tap(630,580,260,540);
    await wait();
    assert.equal(moves().length, 3, "Reviewing a hand must not submit an action");
    await tap(640,35,50,30);
    await wait();
    await tap(518,210,180,164); // Room still offers the same history.
    await expect.poll(() => historyReads.length).toBe(7);
    await wait();
    assert.ok((await summary()).equals(refreshed), "Room and table open the same hand");
    await tap(400,580,98,540); // Return to Room.
    await wait();
    if (!mobile) {
      await tap(510,490);
      await expect.poll(() => poker.at(-1).type).toBe("session:end");
      await wait();
    }
    // Two won folds and a split on desktop, three lost hands on mobile.
    const extra = mobile ? [0, 3, 4, 5].map((seat, i) => ({
      ...game.participants[1], seat, accountId: "extra-" + seat,
      displayName: ["Long display name", "Ren", "Mei", "Kai"][i], stack: 1000,
    })) : [];
    const final = gameViewSchema.parse({ ...game, sessionPhase: "ended", snapshotRevision: game.snapshotRevision + 1,
      participants: [...game.participants, ...extra],
      sessionResult: { sessionId: room.sessionId, roomId: room.roomId, endedAt: new Date().toISOString(),
        reason: "HOST_ENDED", leaderAccountIds: [mobile ? "other" : accountId],
        standings: [{ accountId, seat: 1, stack: mobile ? 940 : 1040 },
          { accountId: "other", seat: 2, stack: mobile ? 1060 : 960 },
          ...extra.map(({ accountId, seat, stack }) => ({ accountId, seat, stack }))] } });
    if (mobile) client.emit("game:snapshot", final);
    Object.assign(room, { phase: "waiting", sessionId: null, revision: 14 });
    client.emit("room:snapshot", room);
    if (!mobile) client.emit("game:snapshot", final);
    await wait();
    await capture("standings");
    const standings = await summary();
    assert.equal(historyReads.length, 7, "Standings wait for a recap request");
    await tap(518,600,180,558);
    await expect.poll(() => historyReads.length).toBe(10);
    assert.deepEqual(historyReads.slice(7), [historyPath, historyPath + "&beforeHandNumber=3", olderPath]);
    await wait();
    await capture("recap");
    assert.ok((await summary()).equals(standings), "Recap keeps the final standings visible");
    await tap(518,647,180,596);
    await wait();
    await capture("recap-details");
    const details = await summary();
    assert.ok(!details.equals(standings), "Details opens the personal session breakdown");
    await tap(635,535,260,498);
    await wait();
    assert.ok((await summary()).equals(standings), "Details returns to the same standings");
    assert.equal(historyReads.length, 10, "Inspecting recap details needs no additional reads");
    await tap(518,647,180,596);
    await wait();
    assert.ok((await summary()).equals(details), "Reopen the same recap details");
    await tap(640,301,263,345); // Desktop gain and mobile loss both occurred on hand 3.
    await expect.poll(() => historyReads.length).toBe(11);
    assert.equal(historyReads.at(-1), historyPath + "&beforeHandNumber=4");
    await wait();
    assert.ok((await summary()).equals(refreshed), "Highlight opens hand 3 in the completed session");
    await tap(575,502,221,460);
    await expect.poll(() => historyReads.length).toBe(12);
    assert.equal(historyReads.at(-1), historyPath);
    await wait();
    await tap(630,580,260,540);
    await wait();
    assert.ok((await summary()).equals(standings), "Return to final standings");
    await tap(635,535,260,498);
    await wait();
    await tap(mobile ? 518 : 635,210,180,164);
    await wait();
    assert.ok((await summary()).equals(standings), "Reopen standings from the waiting room");
    await tap(635,535,260,498);
    await wait();
    const leave = commands.length;
    await tap(400,570,90,480);
    await received(leave, "leave");
    assert.equal(commands[leave].controlEpoch, mobile ? 5 : 4);
    await tap(1180,45,290,35);
    await expect.poll(() => client.connected).toBe(false);
    assert.equal(writes.length, 3);
    assert.deepEqual(errors, []);
    console.log(viewport.width, "room entry, bot controls, history, standings, seat and poker retries, legal actions, reconnect, leave and sign-out passed");
  } finally {
    if (errors.length) console.error(errors);
    await page.close();
    io.close();
  }
}

try {
  await check(false);
  await check(true);
} finally {
  await browser.close();
}
