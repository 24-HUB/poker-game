import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { runInNewContext } from "node:vm";

const source = await readFile(new URL("./rooms.js", import.meta.url), "utf8");

async function setup() {
  let now = 0;
  const window = {}, events = {};
  const room = { roomId: "r", sessionId: "s", revision: 1, members: [{ accountId: "me" }],
    control: { isController: true } };
  const game = { authorityBootId: "boot", roomId: "r", sessionId: "s", snapshotRevision: 5,
    participants: [{ accountId: "me", displayName: "Alice" }, { accountId: "bot", displayName: "Bot 1" }] };
  const final = { ...game, sessionPhase: "ended", snapshotRevision: 6, holeCards: [1, 2],
    sessionResult: { roomId: "r", sessionId: "s", leaderAccountIds: ["bot"], mode: "practice",
      reason: "HOST_ENDED", standings: [{ accountId: "me", seat: 0, stack: 950 }, { accountId: "bot", seat: 2, stack: 1050 }] } };
  const socket = {
    connected: true, connect() {}, disconnect() {}, on(event, callback) { events[event] = callback; },
    timeout() { return this; },
    emit(type, command, ack) {
      const data = type === "room:sync" ? { room } : { game: { ...game, sessionId: command.sessionId ?? game.sessionId } };
      ack(null, { data, error: null });
    },
  };
  runInNewContext(source, { window, performance: { now: () => now }, crypto, io: () => socket, setTimeout: () => 0, clearTimeout() {}, AbortSignal,
    fetch: async path => Response.json({ data: path === "/api/me" ? { accountId: "me" } : room, error: null }) });
  const client = window.openClubRooms("me");
  await events["connection:ready"]({ authorityBootId: "boot" });
  const read = () => JSON.parse(client.read() || "null");
  assert.equal(read().game.sessionId, "s");
  return { read, final, client, advance(ms) { now += ms; }, emit: events["game:snapshot"], wait: () => events["room:snapshot"]({ ...room, sessionId: null, revision: 2 }),
    next() {
      game.sessionId = "next";
      events["room:snapshot"]({ ...room, sessionId: "next", revision: 3 });
    }, events };
}

for (const first of ["game", "room"]) {
  test(first + " first retains only the final standings until the next session", async () => {
    const { read, emit, final, wait, next } = await setup();
    if (first === "room") wait();
    emit(final);
    if (first === "game") wait();
    const state = read();
    assert.equal(state.game, null);
    assert.deepEqual(state.results.participants.map(p => [p.displayName, p.stack, p.leader]),
      [["Bot 1", 1050, true], ["Alice", 950, false]]);
    assert.ok(!JSON.stringify(state).includes("holeCards"));
    emit(final);
    assert.equal(read(), null);
    next();
    assert.equal(read().results, null);
    emit(final);
    assert.equal(read(), null);
  });
}

test("stale, unrelated and nonparticipant results cannot replace the expected session", async () => {
  const { read, emit, final, wait, events } = await setup();
  wait();
  assert.equal(read().results, null);
  for (const patch of [{ snapshotRevision: 2 }, { authorityBootId: "old" }, { roomId: "other" },
    { sessionId: "other" }, { sessionResult: { ...final.sessionResult, sessionId: "other" } },
    { sessionResult: { ...final.sessionResult, standings: [] } }]) {
    emit({ ...final, ...patch });
    assert.equal(read(), null);
  }
  emit(final);
  assert.equal(read().results.sessionId, "s");
  events.disconnect();
  assert.equal(read().results, null);
});

test("polling and control updates consume time without resetting the turn", async () => {
  const { read, emit, final, advance, events, client } = await setup();
  const view = { ...final, sessionResult: null, sessionPhase: "playing", actorAccountId: "me",
    handId: "hand", control: { isController: true }, serverTime: "2030-01-01T00:00:00Z",
    deadline: "2030-01-01T00:00:03Z" };
  emit(view);
  advance(850);
  assert.equal(read().turnMs, 2150);
  events["room:snapshot"]({ roomId: "r", sessionId: "s", revision: 2,
    members: [{ accountId: "me" }], control: { isController: true } });
  advance(2150);
  assert.equal(read().turnMs, 0);
  client.play("game:action", "fold", 0);
  assert.equal(read(), null, "Expired input must not enqueue an action");
  emit({ ...view, snapshotRevision: 7, deadline: null, actorAccountId: null,
    nextTransition: "next-hand", nextTransitionAt: "2030-01-01T00:00:05Z" });
  advance(1100);
  const state = read();
  assert.equal(state.turnMs, -1);
  assert.equal(state.transitionMs, 3900);
  advance(4000);
  assert.equal(read(), null, "Only server updates advance the hand");
  emit({ ...view, snapshotRevision: 8 });
  assert.equal(read().transitionMs, -1);
});
