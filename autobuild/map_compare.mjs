#!/usr/bin/env node
// PT26-3: bot_match --once on both maps with the same seeds, one table row per size
// and map (wins per house, raid and rescue times, stuck bots, one guard on every way
// into the jail, and the ways used). The counters are godot/tools/match_counters.gd.
//
//   node autobuild/map_compare.mjs [--sizes=1,2,3,4] [--maps=house,suburban] [--seeds=20260802,1,2,3] [--jobs=3]
//
// A measuring tool, not a gate. Each match is up to a few minutes.
import { spawn } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const arg = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return (hit ? hit.slice(name.length + 3) : fallback).split(",");
};
const maps = arg("maps", "house,suburban");
const seeds = arg("seeds", "20260802,1,2,3");
const jobs = Number(arg("jobs", "3")[0]);
const runs = arg("sizes", "1,2,3,4").flatMap((size) => maps.flatMap((map) => seeds.map((seed) => ({ size, map, seed }))));

function play(run) {
  return new Promise((resolve) => {
    let out = "";
    const child = spawn(GODOT, ["--headless", "--path", "godot", "--script", "res://tools/bot_match.gd", "--", "--once",
      `--team-size=${run.size}`, `--seed=${run.seed}`, `--level=res://content/levels/${run.map}.tres`]);
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (out += d));
    child.on("close", () => {
      const line = out.match(/^MAP_REPORT (.*)$/m);
      const pick = (re) => (out.match(re) ?? [, "?"])[1];
      if (!line || /SCRIPT ERROR/.test(out)) console.log(`-- ${run.size}v${run.size} ${run.map} ${run.seed}: no clean result\n${out.split("\n").slice(-15).join("\n")}`);
      const r = { ...run, ...(line ? JSON.parse(line[1]) : null), ok: !!line,
        winner: pick(/^winner\s+(\S+)/m), seconds: Math.round(Number(pick(/^ticks\s+(\d+)/m)) / 30), stalls: Number(pick(/^stalls\s+(\d+)/m)) };
      if (r.ok) {
        console.log(`   ${r.size}v${r.size} ${r.map} seed ${r.seed}: ${r.winner}, ${r.seconds} s, stalls ${r.stalls}, rounds a${r.rounds.a} b${r.rounds.b} drawn ${r.rounds.draw}`);
        for (const s of r.stuck) console.log(`      stuck ${s}`);
      }
      resolve(r);
    });
  });
}

const done = [];
const queue = [...runs];
await Promise.all(Array.from({ length: jobs }, async () => {
  while (queue.length) done.push(await play(queue.shift()));
}));

const sum = (rows, f) => rows.reduce((t, r) => t + f(r), 0);
const mean = (total, n) => (n ? (total / n).toFixed(1) : "-");
console.log("\n| size | map | matches A / B / none | rounds A / B / drawn | raid s | seized | rescue s | freed / served | stuck | one guard | stall s | robbed per cash room |");
console.log("|---|---|---|---|---|---|---|---|---|---|---|---|");
const groups = [...new Set(runs.map((r) => `${r.size} ${r.map}`))];
for (const key of groups) {
  const rows = done.filter((r) => r.ok && `${r.size} ${r.map}` === key);
  const [size, map] = key.split(" ");
  const won = (w) => rows.filter((r) => (w === "none" ? !r.winner.startsWith("team_") : r.winner === w)).length;
  const raids = sum(rows, (r) => r.raids);
  const rescues = sum(rows, (r) => r.rescues);
  const samples = sum(rows, (r) => r.guard_samples);
  console.log(`| ${size}v${size} | ${map} | ${won("team_a")} / ${won("team_b")} / ${won("none")} | ${sum(rows, (r) => r.rounds.a)} / ${sum(rows, (r) => r.rounds.b)} / ${sum(rows, (r) => r.rounds.draw)}`
    + ` | ${mean(sum(rows, (r) => r.raid_total), raids)} | ${raids ? Math.round((100 * sum(rows, (r) => r.raids_seized)) / raids) : 0}%`
    + ` | ${mean(sum(rows, (r) => r.rescue_total), rescues)} | ${rescues} / ${sum(rows, (r) => r.served)}`
    + ` | ${sum(rows, (r) => r.stuck.length)} | ${samples ? Math.round((100 * sum(rows, (r) => r.guard_alone)) / samples) + "%" : "-"} | ${sum(rows, (r) => r.stalls)}`
    + ` | ${[...new Set(rows.flatMap((r) => Object.keys(r.robbed)))].sort().map((room) => `${room} ${sum(rows, (r) => r.robbed[room] ?? 0)}`).join(", ")} |`);
}
for (const map of maps) {
  const rows = done.filter((r) => r.ok && r.map === map);
  if (!rows.length) continue;
  const ways = {};
  for (const r of rows) for (const [k, n] of Object.entries(r.ways)) ways[k] = (ways[k] ?? 0) + n;
  console.log(`\nways ${map} (jail: ${rows[0].jail_ways.join(", ")}): ${Object.entries(ways).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n}`).join(", ")}`);
}
if (done.some((r) => !r.ok)) process.exitCode = 1;
