// PT17-3: draws the dressing atlas (family portraits, certificates, clock faces,
// landscape pictures; godot/tools/make_portraits.gd, WINDOWED: headless renders
// nothing) into godot/art/props/dressing/dressing_atlas.png, and writes its
// .import (VRAM-compressed, mipmaps) the first time.
//   node autobuild/fetch_hdri.mjs alps_field autumn_meadow autumn_hill_view \
//        drakensberg_solitary_mountain fish_hoek_beach farm_field   (once)
//   node autobuild/make_portraits.mjs [--preview]
//   then: headless --import, so the game reads the new file
import { spawnSync } from "node:child_process";
import { existsSync, writeFileSync } from "node:fs";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const preview = process.argv.includes("--preview");
const dir = preview ? "autobuild/frames/pt17_3/diag" : "godot/art/props/dressing";
const out = preview ? `${process.cwd().replace(/\\/g, "/")}/${dir}` : "res://art/props/dressing";
const r = spawnSync(GODOT, ["--path", "godot", "--script", "res://tools/make_portraits.gd", "--", out, ...(preview ? ["--preview"] : [])],
  { encoding: "utf8", maxBuffer: 1 << 26, timeout: 600000 });
const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit|unsupported header information|image_loader_hdr|GDScript backtrace|\[\d\] _hdri|\[\d\] _picture|\[\d\] _initialize|\[\d\] _write_preview/;
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => l.trim() && !noise.test(l)).slice(-30).join("\n"));
const file = preview ? "preview.png" : "dressing_atlas.png";
if (!existsSync(`${dir}/${file}`)) {
  console.error(`MAKE_PORTRAITS: failed, missing ${dir}/${file}`);
  process.exit(1);
}
if (!preview) {
  const imp = `${dir}/${file}.import`;
  if (!existsSync(imp)) {
    writeFileSync(imp, `[remap]

importer="texture"
type="CompressedTexture2D"

[params]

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
`);
    console.log(`wrote ${imp}`);
  }
}
console.log(`MAKE_PORTRAITS: ok, ${dir}/${file}`);
