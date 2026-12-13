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
await mkdir(site, { recursive: true });
for (const name of await readdir(site)) {
  if (!allowed.includes(name)) throw new Error("Unexpected public asset: " + name);
}
let total = 0;
for (const [i, name] of files.entries()) {
  const raw = await readFile(join(dist, name));
  const data = name === "index.wasm" ? gzipSync(raw, { level: 9 }) : raw;
  if (!data.length || data.length > 25 * 1024 ** 2) throw new Error("Invalid asset size: " + name);
  await writeFile(join(site, allowed[i]), data);
  total += data.length;
  console.log(allowed[i], data.length);
}
console.log("Total bytes", total);
