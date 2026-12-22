// The exported game only opens this bridge after HttpOnly session restoration.
window.openClubRooms = function (accountId) {
  const socket = io({ autoConnect: false, transports: ["websocket"], withCredentials: true });
  let generation = 0, boot, room, pending, invitation, deadline;
  let update, ready = false;
  let game, expires, transitionAt, syncing = false;
  let rendered, completedSession;

  function show(status, message = "") {
    clearTimeout(deadline);
    ready = status === "ready";
    update = { status, message, room: room ?? null, invite: !!invitation,
      results: completedSession?.results ?? null, game: game ?? null };
  }

  function unavailable() {
    generation++;
    boot = null;
    room = invitation = game = rendered = completedSession = null;
    syncing = false;
    show("retry", "Connection lost. Check your room again.");
  }

  function apply(view) {
    if (!view?.members?.some(member => member.accountId === accountId)) return false;
    if (room?.roomId !== view.roomId || view.revision > room.revision) room = view;
    if (room.sessionId || room.roomId !== completedSession?.roomId) completedSession = null;
    if (game && (game.roomId !== room.roomId || game.sessionId !== room.sessionId)) {
      if (!room.sessionId && game.roomId === room.roomId) {
        completedSession = { roomId: room.roomId, sessionId: game.sessionId, revision: game.snapshotRevision };
        captureResults(game);
      }
      game = rendered = expires = null;
    }
    if (!room.control.isController || room.hostAccountId !== accountId) invitation = null;
    return true;
  }

  // The final game snapshot can arrive on either side of the waiting-room update.
  // Retain only the scoreboard, never the hand or its private cards.
  function captureResults(view) {
    const result = view?.sessionResult;
    if (!completedSession || completedSession.results || !result || view.sessionPhase !== "ended" ||
        view.authorityBootId !== boot || view.snapshotRevision < completedSession.revision ||
        view.roomId !== completedSession.roomId || view.sessionId !== completedSession.sessionId ||
        result.roomId !== view.roomId || result.sessionId !== view.sessionId ||
        !result.standings.some(row => row.accountId === accountId)) return false;
    const names = new Map(view.participants.map(p => [p.accountId, p.displayName]));
    const participants = result.standings.map(({ accountId, seat, stack }) => ({
      accountId, seat, stack, displayName: names.get(accountId) ?? "Player",
      leader: result.leaderAccountIds.includes(accountId),
    })).sort((a, b) => b.stack - a.stack || a.seat - b.seat);
    completedSession.results = { roomId: result.roomId, sessionId: result.sessionId,
      reason: result.reason, mode: result.mode ?? view.mode ?? "standard", participants };
    return true;
  }

  function applyGame(view) {
    if (!view || !room?.sessionId || view.roomId !== room.roomId || view.sessionId !== room.sessionId ||
        view.authorityBootId !== boot || (game && view.snapshotRevision <= game.snapshotRevision)) return false;
    game = view;
    // Anchor both server timestamps once, independently of the device wall clock.
    const received = performance.now();
    const localDeadline = timestamp => timestamp ? received + (Date.parse(timestamp) - Date.parse(view.serverTime)) : null;
    expires = localDeadline(view.deadline);
    transitionAt = localDeadline(view.nextTransitionAt);
    return true;
  }

  function present(message = "") {
    if (pending || syncing) return;
    if (!room?.sessionId || game) return show("ready", message);
    const current = generation;
    const { roomId, sessionId } = room;
    syncing = true;
    show("waiting", "Restoring the table…");
    socket.timeout(8000).emit("game:sync", { type: "game:sync", roomId }, (error, reply) => {
      if (current !== generation) return;
      syncing = false;
      if (sessionId !== room?.sessionId) return present();
      if (!error) applyGame(reply?.data?.game);
      if (!game) return unavailable();
      show("ready", message);
    });
  }

  function send(command, replay = false) {
    const current = generation;
    if (command.type === "room:sync") syncing = true;
    show("waiting", game ? "Confirming…" : "Waiting for the room…");
    socket.timeout(8000).emit(command.type, command, (error, reply) => {
      if (current !== generation) return;
      if (error || !reply) return unavailable();
      if (command.type === "room:sync") syncing = false;
      pending = null;
      if (!command.type.startsWith("room:")) {
        // A game acknowledgement may precede publication of the new room session.
        if (replay || (command.type === "session:start" && !reply.error) ||
            ["STALE_STATE", "SESSION_NOT_ACTIVE", "NOT_CONTROLLER"].includes(reply.error?.code)) {
          game = null;
          return send({ type: "room:sync", roomId: command.roomId });
        }
        applyGame(reply.data?.game);
        return present(reply.error?.code.replaceAll("_", " ").toLowerCase());
      }
      if (reply.error) {
        if (command.type === "room:sync" || replay || reply.error.code === "ALREADY_IN_ROOM") {
          return unavailable();
        }
        return present(reply.error.code.replaceAll("_", " ").toLowerCase());
      }
      if (command.type === "room:leave") room = invitation = game = rendered = completedSession = null;
      else {
        if (reply.data?.invitation) invitation = reply.data.invitation.token;
        if (!apply(reply.data?.room)) return unavailable();
      }
      present();
    });
  }

  async function recover({ authorityBootId }) {
    const current = ++generation;
    boot = authorityBootId;
    show("waiting", "Checking membership…");
    deadline = setTimeout(unavailable, 15000);
    try {
      const read = async path => {
        const response = await fetch(path, { cache: "no-store", signal: AbortSignal.timeout(6000) });
        const result = await response.json();
        if (!response.ok || result.error !== null) throw new Error();
        return result.data;
      };
      const identity = await read("/api/me");
      if (current !== generation) return;
      if (identity.accountId !== accountId) return unavailable();
      // Replay only the identical uncertain command against its original authority.
      if (pending && pending.authorityBootId === boot) return send(pending, true);
      pending = null;
      const membership = await read("/api/rooms/current");
      if (current !== generation) return;
      if (membership === null) return show("ready");
      if (!membership.roomId) return unavailable();
      send({ type: "room:sync", roomId: membership.roomId });
    } catch {
      if (current === generation) unavailable();
    }
  }

  function connect() {
    socket.disconnect();
    show("waiting", "Connecting…");
    deadline = setTimeout(unavailable, 12000);
    socket.connect();
  }

  socket.on("connection:ready", recover);
  socket.on("connect_error", unavailable);
  socket.on("disconnect", unavailable);
  socket.on("room:snapshot", view => {
    if (!boot || !room || view.roomId !== room.roomId || view.revision <= room.revision) return;
    if (!apply(view)) return unavailable();
    present();
  });
  socket.on("game:snapshot", view => {
    if (captureResults(view)) return present();
    if (applyGame(view)) present();
  });
  socket.on("room:closed", event => {
    if (!room || event.roomId !== room.roomId) return;
    generation++;
    room = invitation = pending = game = completedSession = null;
    syncing = false;
    show("ready", event.reason === "LEFT" ? "" : "Room closed.");
  });
  connect();

  return {
    read() {
      if (!update) return "";
      rendered = update.game;
      const now = performance.now();
      const left = at => rendered && at != null ? Math.max(0, at - now) : -1;
      const value = JSON.stringify({ ...update, turnMs: left(expires), transitionMs: left(transitionAt) });
      update = null;
      return value;
    },
    connect,
    play(type, action, amount) {
      if (!ready || !boot || !socket.connected || !room?.control.isController || pending) return;
      const command = { type, authorityBootId: boot, commandId: crypto.randomUUID(),
        issuedAt: new Date().toISOString(), roomId: room.roomId, controlEpoch: room.control.epoch };
      if (type === "session:start") {
        if (room.sessionId || room.hostAccountId !== accountId) return;
      } else {
        // Never retarget a click to a newer hand or turn queued for the next frame.
        if (!game || game !== rendered || !game.control.isController || game.control.epoch !== room.control.epoch) return;
        command.sessionId = game.sessionId;
        if (type === "game:action") {
          if (game.actorAccountId !== accountId || !game.handId || game.presencePaused) return;
          if (expires != null && performance.now() >= expires) return;
          command.handId = game.handId;
          command.expectedGameVersion = game.gameVersion;
          command.action = action === "raise" ? { type: action, raiseTo: amount } : { type: action };
        } else if (type !== "session:end" || room.hostAccountId !== accountId) return;
      }
      pending = command;
      send(command);
    },
    close() {
      socket.removeAllListeners();
      socket.disconnect();
      pending = null;
      unavailable();
    },
    async copy() {
      const token = invitation;
      if (!token) return;
      let message = "Invite copied.";
      try { await navigator.clipboard.writeText(token); }
      catch { message = "Allow clipboard access and retry."; }
      if (token === invitation && !pending) show("ready", message);
    },
    command(action, value) {
      if (!ready || !boot || pending || !socket.connected) return;
      const command = { type: "room:" + action, authorityBootId: boot,
        commandId: crypto.randomUUID(), issuedAt: new Date().toISOString() };
      if (action === "create") command.title = value;
      else if (action === "join") command.token = value;
      else {
        if (!room) return;
        command.roomId = room.roomId;
        if (action !== "claimControl") command.controlEpoch = room.control.epoch;
        if (action === "takeSeat" || action === "addBot") command.seat = Number(value);
        if (action === "removeBot") command.botId = value;
      }
      pending = command;
      send(command);
    },
  };
};
