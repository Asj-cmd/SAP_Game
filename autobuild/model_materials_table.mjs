// PT24-3: prints the PROGRESS.md table of godot/art/materials/model_materials.cfg
// (the cfg is the source of truth; the style gate reads the cfg), then the
// models under godot/art/props/ that the cfg does not name (unused in a match,
// the menu and the ending).
//   node autobuild/model_materials_table.mjs
import { readFileSync, readdirSync } from "node:fs";

const text = readFileSync("godot/art/materials/model_materials.cfg", "utf8");
const sections = [];
let cur = null;
for (const raw of text.split(/\r?\n/)) {
  const line = raw.trim();
  if (!line || line.startsWith(";")) continue;
  const head = line.match(/^\[(.+)\]$/);
  if (head) { cur = { path: head[1], map: [], kept: [], hero: false }; sections.push(cur); continue; }
  const eq = line.indexOf("=");
  const key = line.slice(0, eq);
  const value = line.slice(eq + 1);
  if (key === "kept") cur.kept = JSON.parse(value);
  else if (key === "hero") cur.hero = value === "true";
  else cur.map.push(`${key} -> ${JSON.parse(value)}`);
}
console.log("| model path | surface -> material | kept textures (why) |");
console.log("|---|---|---|");
for (const s of sections) {
  const path = s.path.replace("res://art/props/", "") + (s.hero ? " (hero)" : "");
  console.log(`| ${path} | ${s.map.join("; ") || "-"} | ${s.kept.join("; ") || "-"} |`);
}
const named = new Set(sections.map((s) => s.path));
const unused = [];
for (const dir of readdirSync("godot/art/props", { withFileTypes: true })) {
  if (!dir.isDirectory()) continue;
  for (const f of readdirSync(`godot/art/props/${dir.name}`)) {
    if (!f.endsWith(".glb")) continue;
    const p = `res://art/props/${dir.name}/${f}`;
    if (!named.has(p)) unused.push(`${dir.name}/${f.replace(/\.glb$/, "")}`);
  }
}
console.log(`\nMapped: ${sections.length} models. Not named in the cfg (${unused.length}): ${unused.join(", ")}`);
