// Builds the Windows release: build/CashGrab.exe, then smoke-runs it; then the
// macOS zip build/CashGrab-mac.zip, checked by autobuild/mac_zip_check.mjs.
//   node autobuild/build.mjs
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, statSync, existsSync, mkdirSync, copyFileSync, unlinkSync } from "node:fs";
import { checkMacZip } from "./mac_zip_check.mjs";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const proj = readFileSync("godot/project.godot", "utf8");
if (/^MCP\w*=.*addons\/godot_mcp/m.test(proj)) {
  console.error("BUILD: refused. project.godot has godot_mcp autoloads (the editor plugin re-adds them). Remove them from [autoload].");
  process.exit(1);
}
// PT13-6: the editor-only MCP plugin registers its three autoloads while the
// headless editor imports and exports, so they ended up in the exported
// project.binary and every exe / Mac app printed "Failed to instantiate an
// autoload" at start (the add-on itself is excluded). Build with the plugin off;
// project.godot is put back exactly as it was when this script exits.
const pluginLine = /^enabled=PackedStringArray\("res:\/\/addons\/godot_mcp\/plugin\.cfg"\)\r?\n/m;
if (pluginLine.test(proj)) {
  writeFileSync("godot/project.godot", proj.replace(pluginLine, ""));
  process.on("exit", () => writeFileSync("godot/project.godot", proj));
}
// PA-6: on a CI machine (GitHub sets CI) a missing Mac template is a broken
// setup, not a skip: fail before spending minutes on the Windows export.
const macTemplate = `${process.env.APPDATA ?? ""}/Godot/export_templates/4.7.1.stable/macos.zip`;
if (process.env.CI && !existsSync(macTemplate)) {
  console.error(`BUILD: failed, CI is set and there is no macOS export template at ${macTemplate}`);
  process.exit(1);
}
const run = (args, timeout) =>
  spawnSync(GODOT, ["--headless", "--path", "godot", ...args], { encoding: "utf8", maxBuffer: 1 << 28, timeout });
mkdirSync("build", { recursive: true });
copyFileSync("CREDITS.md", "godot/content/credits.md"); // the in-game credits screen reads this copy
run(["--import"], 600000);
const r = run(["--export-release", "Windows Desktop", "../build/CashGrab.exe"], 600000);
console.log(`${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").slice(-15).join("\n"));
if (!existsSync("build/CashGrab.exe")) { console.error("BUILD: failed, no exe"); process.exit(1); }
const mb = (statSync("build/CashGrab.exe").size / 1048576).toFixed(1);
const s = spawnSync("build/CashGrab.exe", ["--headless", "--quit-after", "900", "--", "--solo"],
  { encoding: "utf8", maxBuffer: 1 << 28, timeout: 120000 });
const out = `${s.stdout ?? ""}${s.stderr ?? ""}`;
const bad = out.split("\n").filter((l) => /SCRIPT ERROR|Parse Error|Failed to load|Failed loading|instantiate an autoload/.test(l));
if (bad.length) { console.error("BUILD: smoke run errors:\n" + bad.slice(0, 10).join("\n")); process.exit(1); }
console.log(`BUILD: ok ${mb} MB`);

// PT12-0: the macOS zip (universal, ad-hoc signed), checked by reading the zip
// (no Mac here to run it). No template: skipped, not a failure (except on CI, above).
if (!existsSync(macTemplate)) {
  console.log("BUILD: Mac skipped (no macOS export template). To add it: download Godot_v4.7.1-stable_export_templates.tpz " +
    "from https://godotengine.org/download/archive/4.7.1-stable/, then in the Godot editor Editor > Manage Export Templates > " +
    `Install from File (or unzip its templates/ folder into ${macTemplate.replace(/macos\.zip$/, "")}).`);
  process.exit(0);
}
if (existsSync("build/CashGrab-mac.zip")) unlinkSync("build/CashGrab-mac.zip");
const m = run(["--export-release", "macOS", "../build/CashGrab-mac.zip"], 900000);
const macOut = `${m.stdout ?? ""}${m.stderr ?? ""}`.split("\n").filter((l) => /ERROR/.test(l));
if (macOut.length) console.log(macOut.slice(0, 10).join("\n"));
const mac = checkMacZip("build/CashGrab-mac.zip", macTemplate);
console.log(mac.lines.join("\n"));
if (!mac.ok) { console.error("BUILD: Mac zip check failed"); process.exit(1); }
console.log(`BUILD: Mac ok ${mac.mb} MB build/CashGrab-mac.zip`);
