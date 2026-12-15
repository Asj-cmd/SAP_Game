// PT17-2: draws the banknote textures (godot/tools/make_cash_textures.gd, windowed:
// headless renders nothing) into godot/art/textures/cash/, and writes each PNG's
// .import (VRAM-compressed, mipmaps) the first time so the theme can use them.
//   node autobuild/make_cash_textures.mjs
//   then: headless --import, so the game reads the new files
import { spawnSync } from "node:child_process";
import { existsSync, writeFileSync } from "node:fs";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const dir = "godot/art/textures/cash";
const r = spawnSync(GODOT, ["--path", "godot", "--script", "res://tools/make_cash_textures.gd", "--", "res://art/textures/cash"],
  { encoding: "utf8", maxBuffer: 1 << 26, timeout: 300000 });
const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit/;
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => l.trim() && !noise.test(l)).slice(-30).join("\n"));
const files = ["note.png", "band.png"];
const missing = files.filter((f) => !existsSync(`${dir}/${f}`));
if (missing.length) {
  console.error(`MAKE_CASH_TEXTURES: failed, missing ${missing.join(", ")}`);
  process.exit(1);
}
// Same settings as the other generated textures (art/textures/generated): Godot
// fills in the uid and paths on the next --import.
const params = `[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
`;
for (const f of files) {
  const imp = `${dir}/${f}.import`;
  if (!existsSync(imp)) {
    writeFileSync(imp, `[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n${params}`);
    console.log(`wrote ${imp}`);
  }
}
console.log(`MAKE_CASH_TEXTURES: ok, ${files.map((f) => `${dir}/${f}`).join(", ")}`);
