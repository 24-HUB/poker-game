import { readFile, writeFile, mkdir, readdir } from "node:fs/promises";
import { gzipSync } from "node:zlib";
import { fileURLToPath } from "node:url";
import { join } from "node:path";

const dist = fileURLToPath(new URL("./dist/", import.meta.url));
const site = join(dist, "site");
const files = [
  "index.html", "index.js", "index.pck", "index.wasm", "index.png",
  "index.audio.worklet.js", "index.audio.position.worklet.js",
  "index.apple-touch-icon.png", "index.icon.png",
];
const allowed = files.map(name => name === "index.wasm" ? name + ".gz" : name);
const scripts = {
  "socket.io.min.js": "../../apps/web/node_modules/socket.io-client/dist/socket.io.min.js",
  "rooms.js": "./rooms.js",
  "pulls.js": "./pulls.js",
};
allowed.push(...Object.keys(scripts));
await mkdir(site, { recursive: true });
for (const name of await readdir(site)) {
  if (!allowed.includes(name)) throw new Error("Unexpected public asset: " + name);
}
let total = 0;
for (const [i, name] of [...files, ...Object.keys(scripts)].entries()) {
  let raw = await readFile(scripts[name] ? new URL(scripts[name], import.meta.url) : join(dist, name));
  if (name === "index.html") {
    const html = raw.toString();
    const engine = "const engine = new Engine(GODOT_CONFIG);";
    if (!html.includes("</head>") || !html.includes(engine)) throw new Error("Unexpected Godot export shell");
    const mobile = await readFile(new URL("./mobile-canvas.js", import.meta.url), "utf8");
    const tags = Object.keys(scripts).map(src => `<script src="${src}"></script>`).join("");
    raw = Buffer.from(html.replace("</head>", tags + "</head>").replace(engine, mobile + "\n" + engine));
  }
  const data = name === "index.wasm" ? gzipSync(raw, { level: 9 }) : raw;
  if (!data.length || data.length > 25 * 1024 ** 2) throw new Error("Invalid asset size: " + name);
  await writeFile(join(site, allowed[i]), data);
  total += data.length;
  console.log(allowed[i], data.length);
}
console.log("Total bytes", total);
