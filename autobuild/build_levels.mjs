// Rebuilds and bakes the levels headless, both at once: blockout scene, then the baked .tres.
//   node autobuild/build_levels.mjs [house] [suburban]     (default: both)
// The house's output must come back byte-identical unless its generator was changed.
import { spawn } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "godot";
const LEVELS = {
  house: [["build_house"], ["bake_blockout_headless"]],
  suburban: [["build_suburban"], ["bake_blockout_headless", "--scene=res://game/blockout/suburban.tscn",
    "--out=res://content/levels/suburban.tres", "--id=suburban"]],
};

function run([tool, ...args]) {
  return new Promise((done) => {
    const p = spawn(GODOT, ["--headless", "--path", "godot", "--script", `res://tools/${tool}.gd`, "--", ...args],
      { timeout: 240000 });
    let out = "";
    p.stdout.on("data", (d) => (out += d));
    p.stderr.on("data", (d) => (out += d));
    p.on("close", (code) => done({ out, code }));
  });
}

const picked = process.argv.slice(2);
const reports = await Promise.all((picked.length ? picked : Object.keys(LEVELS)).map(async (name) => {
  let text = `--- ${name}\n`;
  for (const step of LEVELS[name]) {
    const { out, code } = await run(step);
    text += `${out.split("\n").filter((l) => l.trim() && !/Leaked|leaked at exit|ObjectDB|still in use|Pages in use|^\s+at: |:56\)$/.test(l)).slice(-40).join("\n")}\n[${step[0]} exit ${code}]\n`;
    if (code !== 0) return { text, ok: false };
  }
  return { text, ok: true };
}));
for (const r of reports) console.log(r.text);
process.exit(reports.every((r) => r.ok) ? 0 : 1);
