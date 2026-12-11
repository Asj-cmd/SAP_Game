#!/usr/bin/env node
// P2-1b: re-runs `tools/rerig_character.gd` for the two picked low-poly bodies
// (Quaternius "Animated low poly men/women", extracted under
// autobuild/Incoming/x/ by unzip_pack.mjs) onto the figure skeletons.
//
//   node autobuild/rerig_family.mjs [--only=male,dress,...]
import { spawnSync } from "node:child_process";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const X = join(ROOT, "autobuild", "Incoming", "x");
const MEN = join(X, "Animated low poly men", "FBX");
const WOMEN = join(X, "Animated low poly women", "FBX");
// One body per family member (D3, 2026-11-14), each a different outfit from the
// two packs. "male" is dad's; "female" is the first woman picked, kept as a spare.
// P2-6: each family body also gets its hair (and dad his belly) through `args`:
// dad (shirt) a comb-over, mom (dress) a tall stiff hairdo, the boys (male,
// casual) a mohawk, the girls (alt, tank) two pigtails. PT2-8: bigger mohawks
// (16 / 13 cm), a 34 cm beehive, uneven pigtails. PT6-12: mom's beehive becomes a
// "speak to the manager" bob, and each member gets one accessory: dad glasses
// and a mustache, mom an apron, the boys a sweatband (a backwards cap fights the
// mohawk), the girls a backpack.
const BODIES = {
  male: { src: join(MEN, "Male_LongSleeve.fbx"), rig: "figure_male", out: "figure_lp_male",
    // PT9-4: a short chunky strip, not a blade (5 cm at the front, lower at the
    // nape, wider base). Lower than the brief's 8 cm (see DECISIONS PT9-4).
    // PT14-4: the neckline's refinement stops at 1.6 cm triangles (not 1.2) to
    // stay inside 5,000 triangles with the sweatband and tufts.
    // PT14-4 REDO: --ring-grow=2 paints the skin flecks left under the collar's
    // sides on the three shirts (not the girls: the tank top's shoulders are bare).
    args: ["--hair=mohawk", "--hair-height=5", "--hair-width=0.42", "--accessory=headband", "--ring-edge=1.6", "--ring-grow=2"] },
  female: { src: join(WOMEN, "Female_Casual.fbx"), rig: "figure_female", out: "figure_lp_female" },
  dress: { src: join(WOMEN, "Female_Dress.fbx"), rig: "figure_female", out: "figure_lp_dress",
    // Her bun makes the head box 1.77 deep for 1 wide; the other women are 1.27.
    // PT10-10: --skirt eases the dress's weights across the legs (it tore in a stride).
    // PT13-4: the apron is dropped (its probe still found dress corners in front of it
    // in jog, carry_jog and crouch_walk); the dress is one clean paint.
    args: ["--egg-depth-max=1.27", "--hair=bob", "--skirt=1"] },
  alt: { src: join(WOMEN, "Female_Alternative.fbx"), rig: "figure_female", out: "figure_lp_alt",
    args: ["--hair=pigtails_long", "--accessory=backpack"] },
  tank: { src: join(WOMEN, "Female_TankTop.fbx"), rig: "figure_female", out: "figure_lp_tank",
    args: ["--hair=pigtails_short", "--accessory=backpack"] },
  shirt: { src: join(MEN, "Male_Shirt.fbx"), rig: "figure_male", out: "figure_lp_shirt",
    args: ["--hair=combover", "--belly=13", "--accessory=glasses_mustache", "--ring-grow=2"] },
  casual: { src: join(MEN, "Male_Casual.fbx"), rig: "figure_male", out: "figure_lp_casual",
    // PT4-8 REDO: a narrow ridge (half the elder boy's base width); 0.32 read as a dome.
    // PT9-4: 4 cm, half-width 0.30.
    args: ["--hair=mohawk", "--hair-height=4", "--hair-width=0.30", "--accessory=headband", "--ring-grow=2"] },
};
// PT13-4: every body gets the rounded neckline (the tool default) and the mitten
// tapered to a rounded tip (--hands=round, REVIEW). --hands=fingers builds the
// grouped-finger boxes it was compared with (cruder; not used), --hands=mitten the old one.
const HANDS = process.argv.find((a) => a.startsWith("--hands="))?.slice(8) ?? "round";
const only = process.argv.find((a) => a.startsWith("--only="))?.slice(7);
let failed = 0;
for (const [name, b] of Object.entries(BODIES)) {
  if (only && !only.split(",").includes(name)) continue;
  const r = spawnSync(process.execPath, [join(ROOT, "autobuild", "run_tool.mjs"), "rerig_character", "--",
    `--src=${b.src.replace(/\\/g, "/")}`, `--rig=res://art/characters/${b.rig}.gltf`,
    `--out=res://art/characters/${b.out}.gltf`, ...(b.kinds ? [`--kinds=${b.kinds}`] : []), ...(b.args ?? []), `--hands=${HANDS}`], { cwd: ROOT, encoding: "utf8", timeout: 300000, maxBuffer: 1 << 26 });
  const lines = `${r.stdout ?? ""}\n${r.stderr ?? ""}`.split("\n").filter((l) => /wrote|egg:|hair:|mohawk:|pigtail|belly:|skirt:|accessory:|backpack:|apron:|strap|facing:|dropped|hands:|neckline:|ERROR|error/i.test(l));
  console.log(`== ${name} (exit ${r.status})\n${lines.join("\n")}`);
  if (r.status !== 0) failed++;
}
process.exit(failed ? 1 : 0);
