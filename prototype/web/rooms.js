// The exported game only opens this bridge after HttpOnly session restoration.
window.openClubRooms = function (accountId) {
  const socket = io({ autoConnect: false, transports: ["websocket"], withCredentials: true });
  let generation = 0, boot, room, pending, invitation, deadline;
  let update = "", ready = false;

  function show(status, message = "") {
    clearTimeout(deadline);
    ready = status === "ready";
    update = JSON.stringify({ status, message, room: room ?? null, invite: !!invitation });
  }

  function unavailable() {
    generation++;
    boot = null;
    room = invitation = null;
    show("retry", "Connection lost. Check your room again.");
  }

  function apply(view) {
    if (!view?.members?.some(member => member.accountId === accountId)) return false;
    if (room?.roomId !== view.roomId || view.revision > room.revision) room = view;
    if (!room.control.isController || room.hostAccountId !== accountId) invitation = null;
    return true;
  }

  function send(command, replay = false) {
    const current = generation;
    show("waiting", "Waiting for the room…");
    socket.timeout(8000).emit(command.type, command, (error, reply) => {
      if (current !== generation) return;
      if (error || !reply) return unavailable();
      pending = null;
      if (reply.error) {
        if (command.type === "room:sync" || replay || reply.error.code === "ALREADY_IN_ROOM") {
          return unavailable();
        }
        return show("ready", reply.error.code.replaceAll("_", " ").toLowerCase());
      }
      if (command.type === "room:leave") room = invitation = null;
      else {
        if (reply.data?.invitation) invitation = reply.data.invitation.token;
        if (!apply(reply.data?.room)) return unavailable();
      }
      show("ready");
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
    if (!pending) show("ready");
  });
  socket.on("room:closed", event => {
    if (!room || event.roomId !== room.roomId) return;
    generation++;
    room = invitation = pending = null;
    show("ready", event.reason === "LEFT" ? "" : "Room closed.");
  });
  connect();

  return {
    read() {
      const value = update;
      update = "";
      return value;
    },
    connect,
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
        if (action === "takeSeat") command.seat = Number(value);
      }
      pending = command;
      send(command);
    },
  };
};
