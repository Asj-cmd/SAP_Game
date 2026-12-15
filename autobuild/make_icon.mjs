// PT15-17: renders the app icon PNGs and the boot splash (godot/tools/make_icon.gd,
// windowed: headless renders nothing), then packs godot/art/icon/icon.ico.
//   node autobuild/make_icon.mjs
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { makeIco } from "./make_ico.mjs";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const r = spawnSync(GODOT, ["--path", "godot", "--script", "res://tools/make_icon.gd", "--", "res://art/icon"],
  { encoding: "utf8", maxBuffer: 1 << 26, timeout: 120000 });
const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit/;
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => l.trim() && !noise.test(l)).slice(-30).join("\n"));
const dir = "godot/art/icon";
const ico = [16, 32, 48, 64, 128, 256].map((s) => `${dir}/icon_${s}.png`);
const missing = ico.filter((p) => !existsSync(p));
if (missing.length) {
  console.error(`MAKE_ICON: failed, missing ${missing.join(", ")}`);
  process.exit(1);
}
console.log(`MAKE_ICON: ok, ${dir}/icon.ico sizes ${makeIco(`${dir}/icon.ico`, ico).join(", ")}`);
