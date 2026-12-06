// scratch (PT10-9): bake the candidate figures for the character choice sheet.
//   node autobuild/_pt10_9_bake.mjs [name ...]
import { spawnSync } from "node:child_process";
import { resolve } from "node:path";

const X = resolve("autobuild/Incoming/x");
const M = `${X}/Quaternius Ultimate Modular Men/Individual Characters/glTF/`;
const W = `${X}/Quaternius Ultimate Modular Women/Individual Characters/glTF/`;
const K = resolve("autobuild/Incoming/kenney/mini-characters/Models/GLB format") + "/";
const C = "res://art/characters/candidates/";
const JOBS = {
  a_dad: [`${M}Casual_2.gltf`, "dad", 180, "Idle_Neutral",
    "skin=bare,skin_darker=bare,eyebrows=drop,eye=drop,hair=hair,lightbrown=shirt,lightblue=trousers,red_dark=shoes,white=shoes", ["--belly=9"]],
  a_mom: [`${W}Casual.gltf`, "mom", 176, "Idle_Neutral",
    "skin=bare,white=shirt,grey=shoes,hair_brown=drop,brown=drop,hair_blond=hair,orange=trousers"],
  a_daughter: [`${W}Soldier.gltf`, "elder_girl", 160, "Idle_Neutral",
    "skin=bare,soldier_cube_057/black=shirt,soldier_cube_057/swat=shirt,soldier_cube_000/grey=shoes,soldier_cube_000/black=shoes,hair_brown=hair,brown=drop,soldier_cube_041/black=trousers,soldier_cube_041/swat=trousers,soldier_cube_041/grey=trousers"],
  a_son: [`${M}Punk.gltf`, "younger_boy", 145, "Idle_Neutral",
    "skin=bare,punk_cube_001/white=trim,punk_cube_001/black=shirt,punk_cube_208/black=shoes,eye=drop,eyebrows=drop,red_dark=hair,red=hair,earrings=drop,punk_cube_009/skin=trousers,lightblue=trousers"],
  b_dad: [`${K}character-male-e.glb`, "dad", 180, "idle", "", ["--texture", "--blank-face"]],
  b_mom: [`${K}character-female-b.glb`, "mom", 176, "idle", "", ["--texture", "--blank-face"]],
  b_daughter: [`${K}character-female-a.glb`, "elder_girl", 160, "idle", "", ["--texture", "--blank-face"]],
  b_son: [`${K}character-male-a.glb`, "younger_boy", 145, "idle", "", ["--texture", "--blank-face"]],
};
const names = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(JOBS);
for (const n of names) {
  const [src, member, height, anim, paint, extra = []] = JOBS[n];
  const a = ["autobuild/run_tool.mjs", "convert_character", "--", `--src=${src}`, `--out=${C}${n}.glb`,
    `--anim=${anim}`, `--height=${height}`, `--member=${member}`, ...extra];
  if (paint) a.push(`--paint=${paint}`);
  const r = spawnSync("node", a, { encoding: "utf8", timeout: 120000 });
  const out = `${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => /pose|used|dropped|wrote|FAIL|ERROR|SCRIPT/.test(l));
  console.log(`== ${n} (exit ${r.status})\n${out.join("\n")}`);
}
