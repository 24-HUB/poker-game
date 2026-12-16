// One bridge per visit. Share the Next.js client's per-tab pending request format.
window.openClubPulls = function (owner) {
  const key = "poker.pendingPull." + owner;
  const positive = n => Number.isSafeInteger(n) && n > 0;
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  const version = /^[a-zA-Z0-9_-]{1,128}$/;
  const rejected = new Map([
    ["INVALID_REQUEST", "Invalid request. Refresh to try again."],
    ["STALE_BANNER", "Banner changed. Review the new prices."],
    ["INSUFFICIENT_TICKETS", "Insufficient tickets. Refresh your balance."],
    ["COMMAND_CONFLICT", "Request conflict. Check Collection."],
  ]);
  let closed = false, state, update = "", pending, banner, balance;

  function show(status, details = {}) {
    state = status;
    update = JSON.stringify({ status, ...details });
  }

  function stored() {
    const raw = sessionStorage.getItem(key);
    if (raw === null) return null;
    const input = JSON.parse(raw);
    if (!input || Object.keys(input).length !== 3 || typeof input.requestId !== "string" || !uuid.test(input.requestId) ||
        typeof input.bannerVersion !== "string" || !version.test(input.bannerVersion) ||
        ![1, 10].includes(input.count)) throw Error();
    return input;
  }

  function matches() {
    return JSON.stringify(stored()) === JSON.stringify(pending);
  }

  function clear() {
    if (!matches()) throw Error();
    sessionStorage.removeItem(key);
    if (stored()) throw Error();
    pending = null;
  }

  async function request(path, input) {
    if (closed) throw Error();
    const response = await fetch("/api/" + path, {
      cache: "no-store", redirect: "error", signal: AbortSignal.timeout(20000),
      ...(input && { method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify(input) }),
    });
    const { data, error } = await response.json();
    if (response.ok && error === null && data) return { data };
    if (!response.ok && data === null && error?.code) return { code: error.code, status: response.status };
    throw Error();
  }

  async function verify() {
    if (!owner || (await request("me")).data?.accountId !== owner || closed) throw Error();
  }

  async function load() {
    show("loading");
    try {
      pending = stored();
    } catch { return show("storage"); }
    if (pending) return show("pending", { count: pending.count });
    try {
      const [catalogue, wallet] = await Promise.all([request("banner"), request("wallet")]);
      banner = catalogue.data;
      balance = wallet.data.balance;
      const { name, prices, weights, guarantees } = banner;
      if (typeof name !== "string" || !name.trim() || typeof banner.version !== "string" ||
          !version.test(banner.version) || !Number.isSafeInteger(balance) || balance < 0 ||
          ![prices.single, prices.ten, weights.R, weights.SR, weights.SSR, guarantees.sr, guarantees.ssr].every(positive) ||
          weights.R + weights.SR + weights.SSR !== 100 || guarantees.sr >= guarantees.ssr) throw Error();
      await verify();
      show("ready", { name, prices, weights, guarantees, balance });
    } catch { show("failed"); }
  }

  async function submit(recover) {
    show("loading");
    try {
      await verify();
      let result;
      if (recover) result = await request("pulls/" + pending.requestId);
      const posting = !recover || (result.status === 404 && result.code === "NOT_FOUND");
      if (posting) {
        if (recover) await verify();
        if (!matches()) return show("storage");
        result = await request("pulls", pending);
      }
      await verify();
      if (!matches()) return show("storage");
      if (posting && rejected.has(result.code) && [400, 409].includes(result.status)) {
        clear();
        return show("failed", { message: rejected.get(result.code) });
      }
      const receipt = result.data;
      if (receipt.requestId !== pending.requestId || receipt.bannerVersion !== pending.bannerVersion ||
          receipt.count !== pending.count || !positive(receipt.cost) || !Array.isArray(receipt.results) ||
          receipt.results.length !== pending.count || !receipt.results.every(draw =>
            typeof draw.duplicate === "boolean" && ["R", "SR", "SSR"].includes(draw.rarity) &&
            draw.item.rarity === draw.rarity && draw.itemId === draw.item.id &&
            typeof draw.item.name === "string" && draw.item.name.trim())) throw Error();
      show("receipt", { cost: receipt.cost, results: receipt.results });
    } catch { show("pending", { count: pending.count }); }
  }

  load();
  return {
    read() { const value = update; update = ""; return value; },
    close() { closed = true; },
    act(action) {
      if (closed) return;
      try {
        if (state === "receipt" && action === "finish") { clear(); return load(); }
        if (state === "pending" && action === "recover") return submit(true);
        if (state === "failed" && action === "retry") return load();
        if (state !== "ready" || ![1, 10].includes(action) ||
            balance < (action === 1 ? banner.prices.single : banner.prices.ten)) return;
        if (stored()) return show("storage");
        pending = { requestId: crypto.randomUUID(), bannerVersion: banner.version, count: action };
        sessionStorage.setItem(key, JSON.stringify(pending));
        if (!matches()) throw Error();
        return submit(false);
      } catch { show("storage"); }
    },
  };
};
