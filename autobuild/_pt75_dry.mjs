// PT7-5 scratch (not committed): imports the Kenney Furniture Kit pieces for the end sets.
import { spawnSync } from "node:child_process";
const D = "autobuild/Incoming/kenney/furniture-kit/Models/GLTF format";
const jobs = [
  ["cardboardBoxClosed", "cardboard_box", "--material=wood:cardboard,woodDark:cardboard_dark"],
  ["cardboardBoxOpen", "cardboard_box_open", "--material=wood:cardboard,woodDark:cardboard_dark"],
  ["loungeChair", "lounge_chair", "--material=carpet:fabric,wood:wood"],
  ["bathtub", "bathtub", "--material=carpetWhite:enamel,metalDark:steel,metalLight:steel"],
];
for (const [src, out, mat] of jobs) {
  const r = spawnSync("node", ["autobuild/import_asset.mjs", `${D}/${src}.glb`, `--out=res://art/props/kenney/${out}.glb`,
    "--units=m", mat, "--url=https://kenney.nl/assets/furniture-kit", "--licence=CC0"], { encoding: "utf8" });
  console.log(`=== ${src} -> ${out} (exit ${r.status})`);
  console.log((r.stdout + r.stderr).split("\n").filter((l) => l.trim()).slice(-14).join("\n"));
}
