// PT21-1: draws the desktop computer's new screen (godot/tools/make_vault_screen.gd,
// windowed: headless renders nothing) into autobuild/art_src/vault_screen.png,
// which the computer's import paints into its screen (`--blit=`, see
// godot/art/props/sketchfab/desktop_computer.source.json).
//   node autobuild/make_vault_screen.mjs
//   then: node autobuild/import_asset.mjs --again=godot/art/props/sketchfab/desktop_computer.source.json
import { spawnSync } from "node:child_process";
import { existsSync, statSync } from "node:fs";
import { resolve } from "node:path";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const out = resolve(import.meta.dirname, "art_src", "vault_screen.png").replaceAll("\\", "/");
const before = existsSync(out) ? statSync(out).mtimeMs : 0;
const r = spawnSync(GODOT, ["--path", "godot", "--script", "res://tools/make_vault_screen.gd", "--", out],
  { encoding: "utf8", maxBuffer: 1 << 26, timeout: 300000 });
const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit/;
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => l.trim() && !noise.test(l)).slice(-20).join("\n"));
if (!existsSync(out) || statSync(out).mtimeMs === before) {
  console.error("MAKE_VAULT_SCREEN: failed, no new picture");
  process.exit(1);
}
console.log(`MAKE_VAULT_SCREEN: ok, ${out}`);
