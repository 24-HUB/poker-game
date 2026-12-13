import { createRequire } from "node:module";
import assert from "node:assert/strict";

const { chromium, expect } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");
const origin = "http://127.0.0.1:8791";
const browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, reducedMotion: "reduce" });
  const calls = [];
  let signedIn = false;
  const errors = [];
  page.on("pageerror", e => errors.push(e.message));
  page.on("console", message => {
    if (/SCRIPT ERROR|^ERROR:/.test(message.text())) errors.push(message.text());
  });
  await page.route(origin + "/", async route => {
    const response = await route.fetch();
    const body = (await response.text()).replace("<html", '<html data-club-auth="same-origin"');
    await route.fulfill({ response, body });
  });
  await page.route("**/api/**", async route => {
    const request = route.request();
    const url = new URL(request.url());
    assert.equal(url.origin, origin);
    calls.push(request.method() + " " + url.pathname);
    if (url.pathname === "/api/me") {
      const hasCookie = (await request.allHeaders()).cookie?.includes("demo_session=active");
      if (signedIn && hasCookie) {
        return route.fulfill({ json: { data: { accountId: "sample", displayName: "Sora" }, error: null } });
      }
      return route.fulfill({ status: 401, json: {} });
    }
    if (url.pathname === "/api/auth/sign-in/email") {
      const input = request.postDataJSON();
      if (input.email !== "demo@example.test" || input.password !== "example-only") {
        return route.fulfill({ status: 401, json: {} });
      }
      signedIn = true;
      return route.fulfill({ json: {}, headers: { "set-cookie": "demo_session=active; HttpOnly; SameSite=Strict; Path=/" } });
    }
    if (url.pathname === "/api/auth/sign-out") {
      signedIn = false;
      return route.fulfill({ json: {}, headers: { "set-cookie": "demo_session=; Max-Age=0; Path=/" } });
    }
    return route.abort();
  });
  const waitCalls = count => expect.poll(() => calls.length, { timeout: 20000 }).toBe(count);
  await page.goto(origin);
  await waitCalls(1);
  await page.waitForTimeout(700);
  await page.mouse.click(800,335);
  await page.keyboard.type("demo@example.test");
  await page.mouse.click(805,450);
  await page.keyboard.type("incorrect");
  await page.mouse.click(845,560);
  await waitCalls(2);
  await page.waitForTimeout(500);
  await page.mouse.click(805,450);
  await page.keyboard.type("example-only");
  await page.mouse.click(845,560);
  await waitCalls(4);
  await page.reload();
  await waitCalls(5);
  await page.waitForTimeout(800);
  await page.mouse.click(1180,45);
  await waitCalls(6);
  assert.equal(signedIn, false);
  assert.deepEqual(calls, ["GET /api/me", "POST /api/auth/sign-in/email", "POST /api/auth/sign-in/email",
    "GET /api/me", "GET /api/me", "POST /api/auth/sign-out"]);
  assert.deepEqual(errors, []);
  console.log("Mocked same-origin rejection, sign-in, HttpOnly session restore and sign-out passed");
} finally {
  await browser.close();
}
