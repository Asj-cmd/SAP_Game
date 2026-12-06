// scratch (PT10-9): compose autobuild/slice/characters_compare.png from the group frames.
//   node autobuild/_pt10_9_sheet.mjs [out.png]
import { spawnSync } from "node:child_process";
import { resolve } from "node:path";

const F = resolve("autobuild/frames/pt10_9");
const out = resolve(process.argv[2] ?? "autobuild/slice/characters_compare.png");
// Crops (fractions of the 1600x900 frame) at about native size: the cell is 624 px wide.
const CROP = {
  front: { current: "0.3,0.28,0.4,0.4", a: "0.3,0.28,0.4,0.4", b: "0.3,0.28,0.4,0.4" },
  three_quarter: { current: "0.3,0.25,0.4,0.4", a: "0.3,0.25,0.4,0.4", b: "0.3,0.25,0.4,0.4" },
  far: { current: "0.3,0.3,0.4,0.4", a: "0.3,0.3,0.4,0.4", b: "0.3,0.3,0.4,0.4" },
};
const shots = ["front", "three_quarter", "far"];
const groups = ["current", "a", "b"];
const paths = shots.flatMap((s) => groups.map((g) => `${F}/${g}_${s}.png#${CROP[s][g]}`));
const r = spawnSync(process.env.GODOT_BIN || "godot", ["--rendering-driver", "opengl3", "--path", "godot",
  "--script", "res://tools/compose_sheet.gd", "--", out,
  "PT10-9 character sets in team_a's outfits, same light, frames cropped to their real size on a 1600x900 screen. Left to right: dad, mom, daughter, son.",
  "CURRENT (in the game)|A: Quaternius Ultimate Modular|B: Kenney Mini Characters (own colours)",
  "front|3/4 view|20 m",
  ...paths], { encoding: "utf8", timeout: 120000 });
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => /wrote|ERROR/.test(l)).join("\n"));
