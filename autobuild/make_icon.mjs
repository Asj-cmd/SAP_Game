// PT15-17: renders the app icon PNGs and the boot splash (godot/tools/make_icon.gd,
// windowed: headless renders nothing), then packs godot/art/icon/icon.ico.
// PT19-10: the splash is re-encoded smaller (lossless, png_squeeze.mjs) and must
// stay under 1 MB; `--views=<abs dir>` also writes it scaled to 1366/1920/2560.
//   node autobuild/make_icon.mjs [--views=<abs dir>]
import { spawnSync } from "node:child_process";
import { existsSync, statSync } from "node:fs";
import { makeIco } from "./make_ico.mjs";
import { squeezePng } from "./png_squeeze.mjs";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const views = process.argv.slice(2).filter((a) => a.startsWith("--views="));
const r = spawnSync(GODOT, ["--path", "godot", "--script", "res://tools/make_icon.gd", "--", "res://art/icon", ...views],
  { encoding: "utf8", maxBuffer: 1 << 26, timeout: 180000 });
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
const splash = squeezePng(`${dir}/splash.png`);
for (const v of views) {
  const full = `${v.slice(8)}/splash_full.png`;
  if (existsSync(full)) squeezePng(full);
}
const bytes = statSync(`${dir}/splash.png`).size;
const ok = bytes < 1048576;
console.log(`MAKE_ICON: splash.png ${splash.before} -> ${bytes} bytes (${ok ? "under" : "OVER"} 1 MB)`);
if (!ok) process.exit(1);
