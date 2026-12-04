// Temporary (PT6-13): imports the two plant pieces. Deleted after use.
import { spawnSync } from "node:child_process";
const K = "autobuild/Incoming/kenney/furniture-kit/Models/GLTF format/";
const jobs = [
  [`${K}pottedPlant.glb`, "--out=res://art/props/kenney/potted_plant.glb", "--units=260", "--material=plant:plant,woodDark:plant,wood:painted"],
  [`${K}plantSmall2.glb`, "--out=res://art/props/kenney/plant_small_2.glb", "--units=260", "--material=plant:plant,wood:painted"],
];
for (const job of jobs) {
  const r = spawnSync("node", ["autobuild/import_asset.mjs", ...job, "--url=https://kenney.nl/assets/furniture-kit", "--licence=CC0"], { encoding: "utf8" });
  console.log(job[1], r.status, (r.stdout + r.stderr).split("\n").filter((l) => /size|result|budget|FAIL|imported|ERROR/.test(l)).join(" | "));
}
