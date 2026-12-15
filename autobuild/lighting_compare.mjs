// PT15-14: the same views in Standard and Rich lighting, then one side-by-side sheet.
//   node autobuild/lighting_compare.mjs [--views=room_a_gf_kitchen,...] [--out=autobuild/frames/pt15_14]
// Frames: <out>/standard/<view>.png and <out>/rich/<view>.png (views from views.json);
// sheet: autobuild/slice/lighting_compare.png (Standard left, Rich right, a row per view).
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, "..");
const GODOT = process.env.GODOT_BIN || "C:\\Godot\\Godot_v4.7-stable_win64_console.exe";
const arg = (name, fallback) => (process.argv.find((a) => a.startsWith(`--${name}=`)) ?? `--${name}=${fallback}`).slice(name.length + 3);
const names = arg("views", "room_a_gf_kitchen,room_a_gf_fronthall,room_a_up_bedroom,room_a_up_study").split(",");
const out = resolve(ROOT, arg("out", "autobuild/frames/pt15_14"));
const sheet = join(ROOT, "autobuild", "slice", "lighting_compare.png");
const all = JSON.parse(readFileSync(join(HERE, "views.json"), "utf8")).views;
const modes = ["standard", "rich"];
// --modes=rich reshoots only that half; the sheet still takes both from <out>.
const shoot = arg("modes", "standard,rich").split(",");
const frames = [];
for (const name of names) {
  const v = all.find((x) => x.name === name);
  if (!v) { console.log(`  FAIL ${name}: not in views.json`); continue; }
  for (const mode of modes) {
    mkdirSync(join(out, mode), { recursive: true });
    const path = join(out, mode, `${name}.png`);
    frames.push(path);
    if (!shoot.includes(mode)) continue;
    const a = ["--rendering-driver", "opengl3", "--path", join(ROOT, "godot"), "--", "--capture", "--capture-clean",
      `--capture-delay=${v.delay ?? 3}`, `--capture-path=${path}`, `--lighting=${mode}`];
    if (v.chase) {
      a.push(`--capture-chase=${v.chase.join(",")}`);
      if (v.facing) a.push(`--capture-facing=${v.facing.join(",")}`);
      if (v.pitch != null) a.push(`--capture-pitch=${v.pitch}`);
    } else {
      a.push(`--capture-at=${v.at.join(",")}`);
      if (v.look) a.push(`--capture-look=${v.look.join(",")}`);
    }
    if (v.args) a.push(...v.args);
    spawnSync(GODOT, a, { encoding: "utf8", timeout: 120000 });
    console.log(existsSync(path) ? `  shot ${path}` : `  FAIL ${name} ${mode}: no frame`);
  }
}
const r = spawnSync(GODOT, ["--rendering-driver", "opengl3", "--path", join(ROOT, "godot"), "--script", "res://tools/compose_sheet.gd", "--",
  sheet, "PT15-14 lighting: Standard (left) vs Rich (right)", "Standard|Rich", names.map((n) => n.split("_").slice(3).join(" ") || n).join("|"), ...frames],
  { encoding: "utf8", timeout: 120000, env: { ...process.env, SHEET_CELL: "425x239" } });
console.log(existsSync(sheet) ? `  sheet ${sheet}` : `  FAIL sheet\n${(r.stdout || "") + (r.stderr || "")}`);
