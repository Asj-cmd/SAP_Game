#!/usr/bin/env node
// Both families side by side in their outfits (P2-1b, D3): family A's members
// on screen left, family B's on screen right, in House A's back yard (the
// turnaround spot: plain back wall behind, sun on their fronts), shot from
// 9 m, 20 m and 40 m. Each member and each team must be told apart in the frame.
//
//   node autobuild/family_teams.mjs [--out=autobuild/frames/p2_1b] [--tell=none]
//        [--members=dad,mom,elder_girl,younger_boy] [--theme=res://...] [--clip=jog@0.2]
//        [--behind]
//
// --behind (PT6-12): one shot of their BACKS instead, from 5.4 m (the house's back
// wall is 5.6 m behind them), for backpacks and the back of a hairdo.
// Writes <out>/teams_{9m,20m,40m}.png. Drawn-only figures; the sim is untouched.
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, renameSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const arg = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : fallback;
};
const OUT = resolve(ROOT, arg("out", "autobuild/frames/p2_1b"));
const THEME = arg("theme", "res://art/theme/default_theme.tres");
const TELL = arg("tell", "none");
const CLIP = arg("clip", "");
const MEMBERS = arg("members", "dad,mom,elder_girl,elder_boy,younger_girl,younger_boy").split(",");
const STEM = arg("name", "teams");

const X = 1400, Y = 300, Z = 3000, SPACING = 95, GAP = 160;
// The camera looks toward -z, so screen right is +x.
const row = [];
MEMBERS.forEach((m, i) => row.push({ who: `team_a/${m}`, x: X - GAP / 2 - (MEMBERS.length - 1 - i) * SPACING }));
MEMBERS.forEach((m, i) => row.push({ who: `team_b/${m}`, x: X + GAP / 2 + i * SPACING }));
const BEHIND = process.argv.includes("--behind");
// --far (PT6-12): the lot is only 37 m deep (P3-8), so the 40 m shot from the
// front stands behind the boundary hedge. --far stands the row along z in the
// same back yard, facing east down the lot's long axis, and shoots it from 20 m
// and 40 m inside the lot (over the boundary fence, north of house B).
const FAR = process.argv.includes("--far");
// PT8-1: far40m raised 260 -> 600 so it looks over the side fence and gate now
// between it and the row (the low shot saw the row only through the gate gap).
const SHOTS = BEHIND ? [["back5m", -540, 60]] : FAR ? [["far20m", 2000, 120], ["far40m", 4000, 600]]
  : [["9m", 900, 110], ["20m", 2000, 170], ["40m", 4000, 300]];
const DIR = FAR ? (() => { const l = Math.hypot(4000, 550); return [4000 / l, 550 / l]; })() : [0, 1];
const YAW = (Math.atan2(DIR[0], DIR[1]) * 180) / Math.PI;
// PT8-2: the --far row's middle moved z 3000 -> 3150 and packed 70/120 -> 60/100,
// so its south end (z ~2800) is clear of House A's back stair (z 2440..2720,
// x 730..1606); at 3000 the green dad and mom stood inside it.
const ZF = FAR ? 3150 : Z;
if (FAR) {
  // Packed closer so the row fits between the house's back wall and the lot edge.
  row.length = 0;
  const step = 60, gap = 100, n = MEMBERS.length;
  const at = (k) => ({ x: X - DIR[1] * k, z: ZF + DIR[0] * k });
  MEMBERS.forEach((m, i) => row.push({ who: `team_a/${m}`, ...at(-gap / 2 - (n - 1 - i) * step) }));
  MEMBERS.forEach((m, i) => row.push({ who: `team_b/${m}`, ...at(gap / 2 + i * step) }));
}

mkdirSync(OUT, { recursive: true });
const stem = join(OUT, `${STEM}.png`);
const a = ["--rendering-driver", "opengl3", "--path", join(ROOT, "godot"), "--",
  `--art-theme=${THEME}`, `--team-tell=${TELL}`, "--capture", "--capture-clean", "--capture-delay=3",
  `--capture-path=${stem}`];
for (const f of row) a.push(`--capture-figure=${f.x.toFixed(1)},${Y},${(f.z ?? Z).toFixed(1)},${YAW.toFixed(1)},${f.who}${CLIP ? `,${CLIP}` : ""}`);
for (const [, d, up] of SHOTS) a.push(`--capture-at=${(X + DIR[0] * d).toFixed(1)},${Y + up},${(ZF + DIR[1] * d).toFixed(1)}`,
  `--capture-look=${X},${Y + 90},${ZF}`);
const r = spawnSync(GODOT, a, { cwd: ROOT, encoding: "utf8", timeout: 240000, maxBuffer: 1 << 26 });
const out = `${r.stdout ?? ""}\n${r.stderr ?? ""}`;
SHOTS.forEach(([name], i) => {
  // A single shot is written without a number.
  const from = SHOTS.length === 1 ? stem : join(OUT, `${STEM}_${i + 1}.png`);
  const to = join(OUT, `${STEM}_${name}.png`);
  if (existsSync(from)) renameSync(from, to);
  console.log(`${name}: ${existsSync(to) ? to : "MISSING"}`);
});
const errors = out.split("\n").filter((l) => /ERROR|SCRIPT ERROR|figure height/.test(l));
if (errors.length) console.log(errors.slice(0, 12).join("\n"));
