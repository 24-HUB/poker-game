import { createRequire } from "node:module";
import { readFile } from "node:fs/promises";
import assert from "node:assert/strict";
import { fileURLToPath } from "node:url";

const { chromium, expect } = createRequire(new URL("../../apps/web/package.json", import.meta.url))("@playwright/test");
const url = new URL(process.argv[2] ?? "http://127.0.0.1:8791/");
for (const file of ["index.wasm", "index.pck"]) {
  const response = await fetch(new URL(file, url));
  assert.equal(response.status, 200);
  if (file.endsWith("wasm")) assert.match(response.headers.get("content-type"), /application\/wasm/);
  const original = await readFile(new URL("./dist/" + file, import.meta.url));
  assert.ok(original.equals(Buffer.from(await response.arrayBuffer())), file + " changed in transit");
  console.log(file, original.length, "verified bytes");
}

const browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader"] });
try {
  for (const mobile of [false, true]) {
    const viewport = mobile ? { width: 360, height: 640 } : { width: 1280, height: 720 };
    const page = await browser.newPage({ viewport, isMobile: mobile, hasTouch: mobile });
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    page.on("console", msg => {
      if (msg.type() === "error" || /SCRIPT ERROR/.test(msg.text())) {
        console.error(msg.text());
        errors.push(msg.text());
      }
    });
    const input = (x,y) => mobile ? page.touchscreen.tap(x,y) : page.mouse.click(x,y);
    const shot = async name => page.screenshot({
      path: fileURLToPath(new URL("./dist/" + viewport.width + "-" + name + ".png", import.meta.url))
    });
    // Sample the cobalt raise button from the composed image, including WebGL.
    const raiseVisible = async () => {
      const screenshot = await page.screenshot();
      return page.evaluate(async ({ data, mobile }) => {
        const image = new Image();
        image.src = "data:image/png;base64," + data;
        await image.decode();
        const ctx = document.createElement("canvas").getContext("2d");
        ctx.drawImage(image, mobile ? 255 : 820, mobile ? 590 : 655, 1, 1, 0, 0, 1, 1);
        const [r,g,b] = ctx.getImageData(0,0,1,1).data;
        return b > 145 && r < 65 && g > 48;
      }, { data: screenshot.toString("base64"), mobile });
    };
    const start = Date.now();
    await page.goto(url.href);
    await expect.poll(raiseVisible, { timeout: 20000 }).toBe(true);
    console.log(viewport.width, "first observed controls (ms)", Date.now() - start);
    await page.waitForTimeout(1550);
    await shot("turn");
    await input(...(mobile ? [323,542] : [1207,671]));
    await input(...(mobile ? [293,602] : [914,670]));
    await expect.poll(raiseVisible).toBe(false);
    await page.waitForTimeout(450);
    await shot("river");
    await input(...(mobile ? [180,605] : [640,670]));
    await expect.poll(raiseVisible).toBe(true);
    assert.deepEqual(errors, []);
    console.log("Raise and replay passed", viewport);
    await page.close();
  }
} finally {
  await browser.close();
}
