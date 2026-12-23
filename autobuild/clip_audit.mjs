// PT18-2: the clipping audit. Runs the headless tool (godot/tools/clip_audit.gd:
// props, doors, bundles, bodies, lineup) and, for the ending, the game itself
// headless through a forced end sequence at 10 frames a second of game time with
// `--clip-audit-end` (godot/game/debug/end_clip_probe.gd). Prints every
// `CLIP ...` finding, one summary line, and exits 1 on any finding.
//   node autobuild/clip_audit.mjs [--only=props,doors,gaps,panels,bundles,bodies,lineup,ending] [--plant-panels] [--sizes=4,2] [--all]
// --all prints CLIP_INFO lines too (loose decor a body walks through, by design).
import { spawnSync } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const args = process.argv.slice(2);
const onlyArg = args.find((a) => a.startsWith("--only="));
const only = onlyArg ? onlyArg.slice(7).split(",").filter(Boolean) : [];
const sizesArg = args.find((a) => a.startsWith("--sizes="));
const sizes = sizesArg ? sizesArg.slice(8).split(",").map(Number) : [4, 2];
const showInfo = args.includes("--all");
const wants = (s) => only.length === 0 || only.includes(s);
const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit|^\s*$/;
const started = Date.now();
let total = 0;
const counts = {};
let failed = false;

function run(label, argv, seconds) {
  const t0 = Date.now();
  const r = spawnSync(GODOT, argv, { encoding: "utf8", maxBuffer: 1 << 28, timeout: seconds * 1000, killSignal: "SIGKILL" });
  const lines = `${r.stdout ?? ""}${r.stderr ?? ""}`.split("\n").filter((l) => !noise.test(l));
  const summary = lines.find((l) => l.startsWith("CLIP_SUMMARY"));
  for (const l of lines) {
    if (l.startsWith("CLIP ") || l.startsWith("GAP") || l.startsWith("gaps: ") || l.startsWith("panels: ") || l.startsWith("PANELS_PLANT") || l.startsWith("  plant ") || (args.includes("--gap-debug") && l.startsWith("  ")) || (showInfo && l.startsWith("CLIP_INFO")) || l.startsWith("CLIP_SECTION") || l.startsWith("CLIP_PROGRESS")
        || /^props: .*same-model pairs/.test(l)
        || /SCRIPT ERROR|Parse Error|ERROR:/.test(l)) console.log(l);
  }
  if (!summary) {
    failed = true;
    console.log(`${label}: no CLIP_SUMMARY (exit ${r.status}${r.error ? `, ${r.error.message}` : ""}); last lines:`);
    console.log(lines.slice(-15).join("\n"));
    return;
  }
  for (const m of summary.matchAll(/ (\w+)=(\d+)/g)) {
    if (m[1] === "total") total += Number(m[2]);
    else if (m[1] !== "seconds" && m[1] !== "samples") counts[`${m[1]}${label.startsWith("ending") ? label.slice(6) : ""}`] = Number(m[2]);
  }
  console.log(`${label}: ${summary} (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
}

const toolSections = ["props", "doors", "gaps", "panels", "bundles", "bodies", "lineup"].filter(wants);
if (toolSections.length > 0) {
  run("tool", ["--headless", "--path", "godot", "--script", "res://tools/clip_audit.gd", "--",
    `--only=${toolSections.join(",")}`, ...args.filter((a) => a.startsWith("--gap-") || a === "--plant-panels")], 900);
}
if (wants("ending")) {
  for (const size of sizes) {
    // 10 frames a second of game time: every frame is one sample of the scene.
    run(`ending${size}v${size}`, ["--headless", "--fixed-fps", "10", "--path", "godot", "--", "--solo",
      `--team-size=${size}`, "--end-after=1", "--clip-audit-end"], 1500);
  }
}
const parts = Object.entries(counts).map(([k, v]) => `${k}=${v}`).join(" ");
console.log(`CLIP_AUDIT total=${total} ${parts} seconds=${((Date.now() - started) / 1000).toFixed(0)}${failed ? " (a run did not finish)" : ""}`);
process.exit(total > 0 || failed ? 1 : 0);
