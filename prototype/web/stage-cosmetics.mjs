// Godot imports resources inside res:// only. Keep the web catalogue as the
// single source and generate a closed list of local textures before import.
import { copyFile, mkdir, readFile, writeFile } from "node:fs/promises";

const source = new URL("../../apps/web/public/art/cosmetics/", import.meta.url);
const target = new URL("../godot/cosmetics/", import.meta.url);
const { items } = JSON.parse(await readFile(new URL("manifest.json", source), "utf8"));
await mkdir(target, { recursive: true });
const entries = [];
for (const { id, slot, assetUrl } of items) {
  const match = /^([a-z-]+)-(avatar|cardBack)$/.exec(id);
  if (!match || match[2] !== slot) throw Error("Invalid catalogue ID or slot");
  const file = match[1] + (slot === "avatar" ? "-avatar.svg" : "-back.svg");
  if (assetUrl !== "/art/cosmetics/" + file) throw Error("Unexpected catalogue path");
  await copyFile(new URL(file, source), new URL(file, target));
  entries.push(`\t"${id}": preload("res://cosmetics/${file}"),`);
}
await writeFile(new URL("catalogue.gd", target),
  "extends RefCounted\n\nconst TEXTURES := {\n" + entries.join("\n") + "\n}\n");
