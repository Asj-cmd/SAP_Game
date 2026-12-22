// PT13-6: the on-screen text layout at the window sizes players use, numbers only.
// Runs the game headless with `--layout-report` (godot/game/debug/layout_report.gd)
// for each size and screen and prints its summary and any flagged line.
//   node autobuild/layout_check.mjs [--sizes=1366x768,...] [--screens=hud,title,settings,setup,results]
//     [--capture-raids=4] [--capture-family-name=<typed>] [--capture-served-by=<name>] [--colour-patterns=on]
// A size "WxH@2" is a Retina stand-in: that many pixels at a screen scale of 2.
import { spawnSync } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const opt = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return (hit ? hit.slice(name.length + 3) : fallback).split(",");
};
const sizes = opt("sizes", "1366x768,1600x900,1920x1080,2560x1440,2880x1800@2,3024x1964@2");
const screens = opt("screens", "hud,title,settings,setup");

let problems = 0;
for (const size of sizes) {
  const [pixels, scale] = size.split("@");
  for (const screen of screens) {
    // PT15-4: `results` is the finished bill over a 3v3 solo match (its sample counts).
    const game = screen === "hud"
      ? ["--solo", "--team-size=3", "--layout-report=14"]
      : screen === "results"
        ? ["--solo", "--team-size=3", "--layout-screen=results", "--layout-report=14"]
        : ["--menu", "--layout-report=4", ...(screen === "title" ? [] : [`--layout-screen=${screen}`])];
    if (scale) game.push(`--ui-scale=${scale}`);
    // PT16-6: the Mac-only Settings rows, on any machine.
    if (process.argv.includes("--show-mac-settings")) game.push("--show-mac-settings");
    // PT20-3: the receipt's worst case (`--capture-raids=4`, `--capture-family-name=...`,
    // `--colour-patterns=on`) passes through to the game.
    for (const a of process.argv) {
      if (/^--(capture-raids|capture-family-name|capture-served-by|colour-patterns)=/.test(a)) game.push(a);
    }
    game.push(`--layout-size=${pixels}`);
    const r = spawnSync(GODOT, ["--headless", "--path", "godot", "--", ...game],
      { encoding: "utf8", timeout: 120000, killSignal: "SIGKILL", maxBuffer: 1 << 26 });
    const lines = `${r.stdout ?? ""}`.split("\n");
    const summary = lines.find((l) => l.startsWith("LAYOUT texts=")) ?? "LAYOUT (no report)";
    const head = (lines.find((l) => l.startsWith("LAYOUT window=")) ?? "")
      + (lines.find((l) => l.startsWith("LAYOUT receipt_scale=")) ?? "").replace("LAYOUT", "");
    const flagged = lines.filter((l) => /OFF-SCREEN|OVERLAP/.test(l));
    const n = Number((summary.match(/problems=(\d+)/) ?? [0, 0])[1]);
    const small = lines.filter((l) => /SMALL/.test(l)).length;
    problems += n - small;
    console.log(`${size.padEnd(12)} ${screen.padEnd(9)} ${head.replace("LAYOUT ", "")}  ${summary.replace("LAYOUT ", "")}`);
    for (const l of flagged) console.log(`    ${l.trim()}`);
  }
}
console.log(`layout_check: ${problems} off-screen / overlap problems (SMALL lines are counted in the rows only)`);
process.exit(problems > 0 ? 1 : 0);
