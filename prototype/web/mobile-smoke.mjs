import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const { chromium, webkit, devices, expect } = createRequire(
  new URL("../../apps/web/package.json", import.meta.url)
)("@playwright/test");

async function check(engine, profile) {
  const browser = await engine.launch(engine === chromium ? { args: ["--enable-unsafe-swiftshader"] } : {});
  try {
    const page = await browser.newPage(devices[profile]);
    const errors = new Set();
    page.on("pageerror", e => errors.add(e.message));
    page.on("console", msg => {
      if (msg.type() === "error" || /SCRIPT ERROR|glBlitFramebuffer|context lost/i.test(msg.text())) errors.add(msg.text());
    });
    const portrait = page.viewportSize();
    const landscape = { width: portrait.height, height: portrait.width };
    const shot = name => page.screenshot({ scale: "css", path: fileURLToPath(
      new URL("./dist/" + engine.name() + "-" + name + ".png", import.meta.url)
    ) });

    // Godot centers a fixed design inside the available CSS pixels.
    function point(x, y) {
      const { width, height } = page.viewportSize();
      const [w, h] = width < height ? [360, 640] : [1280, 720];
      const scale = Math.min(width / w, height / h);
      return [width / 2 + (x - w / 2) * scale, height / 2 + (y - h / 2) * scale].map(Math.round);
    }
    const tap = (x, y) => page.touchscreen.tap(...point(x, y));
    async function action(x, y, visible = true) {
      await expect.poll(async () => {
        const screenshot = await page.screenshot({ scale: "css" });
        return page.evaluate(async ({ data, coords }) => {
          const image = new Image();
          image.src = "data:image/png;base64," + data;
          await image.decode();
          const ctx = document.createElement("canvas").getContext("2d");
          ctx.drawImage(image, ...coords, 1, 1, 0, 0, 1, 1);
          const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data;
          return b > 145 && r < 65 && g > 48;
        }, { data: screenshot.toString("base64"), coords: point(x, y) });
      }, { timeout: 20000, message: "Action at " + [x, y] }).toBe(visible);
    }
    async function dimensions() {
      return page.evaluate(() => {
        const canvas = document.querySelector("#canvas");
        return [canvas.clientWidth, canvas.clientHeight, canvas.width, canvas.height, devicePixelRatio];
      });
    }
    const start = Date.now();
    await page.goto("http://127.0.0.1:8791/");
    await action(57, 490);
    const startupMs = Date.now() - start;
    const size = await dimensions();
    await tap(180, 500);
    await action(50, 290);
    await tap(180, 477);
    await action(255, 590);
    // Sample browser frame cadence without screenshot readbacks during the deal.
    const cadence = await page.evaluate(() => new Promise(resolve => {
      const gaps = [];
      let start, previous;
      function frame(now) {
        start ??= now;
        if (previous !== undefined) gaps.push(now - previous);
        previous = now;
        if (now - start < 2000) return requestAnimationFrame(frame);
        gaps.sort((a, b) => a - b);
        resolve({ frames: gaps.length, p95ms: Math.round(gaps[Math.floor(gaps.length * 0.95)]) });
      }
      requestAnimationFrame(frame);
    }));
    console.log(engine.name(), profile, { startupMs, size, cadence });
    await shot("portrait");
    await page.setViewportSize(landscape);
    await action(820, 655);
    const rotated = await dimensions();
    await shot("landscape");
    await tap(640, 670); // Call.
    await action(820, 655, false);
    await page.setViewportSize(portrait);
    await action(140, 590); // Replay.
    await tap(180, 605);
    await action(255, 590);
    await tap(50, 29);
    await action(50, 290);
    await tap(290, 35);
    await action(57, 490);
    assert.deepEqual([...errors], []);
    for (const [viewport, actual] of [[portrait, size], [landscape, rotated], [portrait, await dimensions()]]) {
      assert.deepEqual(actual.slice(0, 2), [viewport.width, viewport.height]);
      const pixels = actual[2] * actual[3];
      const area = viewport.width * viewport.height;
      assert.ok(pixels >= area && pixels <= 4 * area, "Buffer outside the mobile pixel budget");
      if (engine === webkit) assert.deepEqual(actual.slice(2), size.slice(2), "WebKit buffer resized");
    }
    console.log(engine.name(), "portrait, rotation, call, replay and sign-out passed");
  } finally {
    await browser.close();
  }
}

await check(webkit, "iPhone 13");
await check(chromium, "Pixel 5");
