import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";

const { chromium } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");
const origin = "http://127.0.0.1:8795";
for (const path of ["/", "/reset-password"]) {
  const response = await fetch(origin + path, { redirect: "error" });
  assert.equal(response.status, 200);
  assert.doesNotMatch(await response.text(), /data-club-auth/);
}
for (const path of ["/api/me", "/socket.io/?EIO=4&transport=websocket"]) {
  const response = await fetch(origin + path, {
    method: path.startsWith("/api") ? "POST" : "GET",
    headers: { Origin: "https://foreign.invalid" },
  });
  assert.equal(response.status, 403);
}
for (const name of ["index.wasm", "index.pck"]) {
  const response = await fetch(origin + "/club/" + name);
  assert.equal(response.status, 200);
  if (name === "index.wasm") {
    assert.equal(response.headers.get("content-type"), "application/wasm");
    assert.equal(response.headers.get("content-encoding"), "gzip");
  }
  const original = await readFile(new URL("./dist/" + name, import.meta.url));
  assert.ok(original.equals(Buffer.from(await response.arrayBuffer())), name + " differs from export");
}

const browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });
try {
  for (const viewport of [{ width: 1280, height: 720 }, { width: 360, height: 640 }]) {
    const page = await browser.newPage({ viewport });
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    await page.route("**/api/**", route => route.fulfill({ status: 401, json: {} }));
    const restore = page.waitForResponse(origin + "/api/me");
    await page.goto(origin + "/club");
    assert.equal(page.url(), origin + "/club/");
    assert.equal((await restore).status(), 401);
    assert.ok(await page.locator('html[data-club-auth="same-origin"][data-club-rooms="same-origin"]').count());
    assert.ok(await page.evaluate(() => typeof io === "function" && typeof openClubRooms === "function"));
    await page.locator("#canvas").waitFor({ state: "visible" });
    assert.deepEqual(errors, []);
    await page.close();
  }
  console.log("Account routes, origin guards, export bytes and both Godot sign-in boots passed");
} finally {
  await browser.close();
}
