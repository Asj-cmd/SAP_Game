#!/usr/bin/env node
// One command that answers "is the project still healthy?" for the autonomous loop.
//
//   node autobuild/verify.mjs              tests + bot match + tick budget + network + render
//                                          counters for a few views (the default gate; windowed)
//   node autobuild/verify.mjs --frames     also capture the views in views.json
//   node autobuild/verify.mjs --quick      tests only
//   node autobuild/verify.mjs --frames-only [--views=cam_]   only the frames (optionally the
//                                          views whose name starts with the prefix, or any of
//                                          several comma-separated prefixes); not a gate
//   node autobuild/verify.mjs --map=suburban   only the steps that depend on the map, on that
//                                          map: symmetry, bot match, tick budget, network. Its
//                                          budgets are metrics_budget.json `maps.<id>` (PT26-4)
//   node autobuild/verify.mjs --only=suites,symmetry,bots,style   only these steps (also: ticks,
//                                          network, render). `suites`, `symmetry`, `bots` and
//                                          `style` do not measure time, so runs of them can go
//                                          side by side; ticks and network must run alone
//   node autobuild/verify.mjs --no-import      skip the import (for runs side by side)
//   node autobuild/verify.mjs --update-baseline   raise the pinned test counts / metrics budget
//
// Needs the Godot 4.7 binary: set GODOT_BIN (e.g. C:\Godot\Godot_v4.7-stable_win64_console.exe).
// Exit code 0 = healthy, 1 = something regressed. Output is written for a model to read.
//
// Pinned counts exist because a smaller green number is not a passing one: a suite that
// silently stops running half its cases still reports "0 failed".

import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, "..");
const GODOT_PROJECT = join(ROOT, "godot");
const GODOT = process.env.GODOT_BIN || "godot";
const BASELINE_PATH = join(HERE, "test_baseline.json");
const BUDGET_PATH = join(HERE, "metrics_budget.json");
const VIEWS_PATH = join(HERE, "views.json");
const FRAMES_DIR = join(HERE, "frames");
const ANSI = /\x1b\[[0-9;]*m/g;

const args = new Set(process.argv.slice(2));
const framesOnly = args.has("--frames-only");
const viewPrefix = (process.argv.find((a) => a.startsWith("--views=")) ?? "--views=").slice("--views=".length);
// PT26-4: another map than the house (an id of MatchLevel.MAPS, = its level file's name).
const map = (process.argv.find((a) => a.startsWith("--map=")) ?? "--map=house").slice("--map=".length);
const otherMap = map !== "house";
const levelFile = `res://content/levels/${map}.tres`;
if (otherMap && !existsSync(join(GODOT_PROJECT, "content", "levels", `${map}.tres`))) {
  console.log(`NO SUCH MAP: ${levelFile}`);
  process.exit(2);
}
if (otherMap && args.has("--update-baseline")) {
  console.log("--update-baseline is for the house only: a map's budgets are set by hand.");
  process.exit(2);
}
const STEPS = ["suites", "symmetry", "bots", "ticks", "network", "render", "style"];
const only = (process.argv.find((a) => a.startsWith("--only=")) ?? "").slice("--only=".length).split(",").filter(Boolean);
if (only.some((s) => !STEPS.includes(s))) {
  console.log(`--only takes ${STEPS.join(", ")}`);
  process.exit(2);
}
if (only.length && args.has("--update-baseline")) {
  console.log("--update-baseline needs a full run");
  process.exit(2);
}
const wants = (step) => !only.length || only.includes(step);
// Extra arguments for the tools that take a level; none for the house, so its runs are as ever.
const levelArgs = otherMap ? [`--level=${levelFile}`] : [];
const failures = [];

function godot(godotArgs, { timeoutSec = 300, wrap = false } = {}) {
  let cmd = GODOT;
  let argv = godotArgs;
  // Frame capture needs a display. On a headless Linux box, borrow a virtual one.
  if (wrap && process.platform === "linux" && !process.env.DISPLAY) {
    argv = ["-a", "-s", "-screen 0 1600x900x24", GODOT, ...godotArgs];
    cmd = "xvfb-run";
  }
  const r = spawnSync(cmd, argv, {
    cwd: ROOT,
    encoding: "utf8",
    timeout: timeoutSec * 1000,
    maxBuffer: 64 * 1024 * 1024,
    env: { ...process.env, LIBGL_ALWAYS_SOFTWARE: process.env.LIBGL_ALWAYS_SOFTWARE ?? "" },
  });
  const out = `${r.stdout ?? ""}\n${r.stderr ?? ""}`.replace(ANSI, "");
  return { out, status: r.status, timedOut: r.error?.code === "ETIMEDOUT", spawnError: r.error };
}

function readJson(path, fallback) {
  return existsSync(path) ? JSON.parse(readFileSync(path, "utf8")) : fallback;
}

// The house's budgets are the file's top level; another map has its own block under `maps`.
function readBudget() {
  const whole = readJson(BUDGET_PATH, {});
  if (!otherMap) return whole;
  if (!whole.maps?.[map]) { console.log(`no budget for map ${map} in metrics_budget.json`); process.exit(2); }
  return whole.maps[map];
}

function fail(msg) {
  failures.push(msg);
  console.log(`  FAIL  ${msg}`);
}

// ---- 0. Godot reachable -------------------------------------------------
const ver = godot(["--version"], { timeoutSec: 30 });
if (ver.spawnError || ver.status !== 0) {
  console.log(`CANNOT RUN GODOT: set GODOT_BIN to the Godot 4.7 executable. (${GODOT})`);
  process.exit(2);
}
console.log(`Godot ${ver.out.trim().split("\n")[0]}`);

// Import once so a fresh clone has its .godot cache; cheap when already done.
if (!args.has("--no-import")) godot(["--headless", "--path", GODOT_PROJECT, "--import"], { timeoutSec: 600 });

// ---- 1. Test suites -----------------------------------------------------
// The suites test the code and both maps already, so a --map run skips them.
console.log(otherMap ? `\n== Map ${map}: suites, render counters and style gate skipped ==` : "\n== Test suites ==");
const baseline = readJson(BASELINE_PATH, {});
const suites = framesOnly || otherMap || !wants("suites") ? [] : readdirSync(join(GODOT_PROJECT, "tests")).filter((f) => f.endsWith("_test.gd")).sort();
const counts = {};
for (const file of suites) {
  let r = godot(["--headless", "--path", GODOT_PROJECT, "--script", `res://tests/${file}`], { timeoutSec: 180 });
  let m = [...r.out.matchAll(/(\d+) passed, (\d+) failed/g)].pop();
  // Every check passed but the engine crashed on the way out (PT21-4: carry_pose, 0xC0000005,
  // about one run in five): run it once more and judge that run.
  if (!r.timedOut && m && Number(m[2]) === 0 && r.status !== 0) {
    console.log(`  note  ${file.replace(/\.gd$/, "")}: all passed but exit ${r.status}; running it once more`);
    r = godot(["--headless", "--path", GODOT_PROJECT, "--script", `res://tests/${file}`], { timeoutSec: 180 });
    m = [...r.out.matchAll(/(\d+) passed, (\d+) failed/g)].pop();
  }
  const name = file.replace(/\.gd$/, "");
  if (r.timedOut) { fail(`${name}: timed out`); continue; }
  if (!m) { fail(`${name}: no result line (script error?)\n${tail(r.out, 12)}`); continue; }
  const passed = Number(m[1]);
  const failed = Number(m[2]);
  counts[name] = passed;
  if (failed > 0 || r.status !== 0) fail(`${name}: ${failed} failed\n${tail(r.out, 15)}`);
  else if (/SCRIPT ERROR|Parse Error/.test(r.out)) fail(`${name}: script errors in output\n${tail(r.out, 12)}`);
  else if (baseline[name] !== undefined && passed < baseline[name]) fail(`${name}: ${passed} checks, baseline pins ${baseline[name]} (suite shrank)`);
  else console.log(`  ok    ${name}  ${passed}`);
}
for (const name of framesOnly || otherMap || !wants("suites") ? [] : Object.keys(baseline)) {
  if (!(name in counts) && !failures.some((f) => f.startsWith(name))) fail(`${name}: suite in baseline but not found`);
}

// ---- 1b. Level symmetry -------------------------------------------------
// House B is House A turned half a circle. If the content or the router stops
// treating the two alike, one side wins the bot matches by default (P0-5b: house
// A won 15 of 16 at 2v2 from a route tie-break alone). A few seconds; runs in --quick.
if (!framesOnly && wants("symmetry")) {
  console.log("\n== Level symmetry ==");
  const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", "res://tools/symmetry_probe.gd", "--", ...levelArgs], { timeoutSec: 180 });
  const routes = (r.out.match(/routes\s+(\d+ of \d+) trips/) ?? [, "?"])[1];
  if (r.timedOut) fail("symmetry_probe: timed out");
  else if (!/SYMMETRY: exact/.test(r.out) || r.status !== 0) fail(`symmetry_probe: the houses differ\n${tail(r.out, 14)}`);
  else console.log(`  ok    exact (routes ${routes} match their turned twin)`);
}

// ---- 2. Bot match (the cheapest gameplay signal) ------------------------
// 3v3 is the main gate: the game ships 2v2 to 4v4 (D8) and each size plays with
// its own mode file (P0-2c). 1v1 stays as a second check because its numbers
// have been pinned since before the autobuild. Each size has its own stall
// budget in metrics_budget.json: stalls add up over every body, so a 3v3 total
// cannot be held to a 1v1 number.
const metrics = {};
if (!args.has("--quick") && !framesOnly && wants("bots")) {
  console.log("\n== Bot match ==");
  const budget = readBudget();
  for (const [size, sizeBudget] of Object.entries(budget.bot_match ?? {}).sort(([a], [b]) => Number(b) - Number(a))) {
    const label = `bot_match ${size}v${size}`;
    // An optional per-size `seed` in metrics_budget.json; bot_match's own default otherwise.
    const seedArgs = sizeBudget.seed != null ? [`--seed=${sizeBudget.seed}`] : [];
    const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", "res://tools/bot_match.gd", "--", `--team-size=${size}`, ...seedArgs, ...levelArgs], { timeoutSec: 900 });
    if (r.timedOut) { fail(`${label}: timed out`); continue; }
    const num = (re) => { const x = r.out.match(re); return x ? Number(x[1]) : null; };
    const m = {
      stall_seconds: num(/stalls\s+(\d+) seconds/),
      idle_seconds: num(/idle\s+(\d+) seconds/),
      deterministic: /DETERMINISTIC/.test(r.out) && !/DIVERGED/.test(r.out),
      winner: (r.out.match(/winner\s+(.+)/) ?? [, "unknown"])[1].trim(),
      match_seconds: Math.round((num(/ticks\s+(\d+)/) ?? 0) / 30),
      rounds: [...r.out.matchAll(/round \d+\s+\d+ s\s+\S+/g)].length,
      captures: num(/captures\s+(\d+) seizures/),
      encounters_legal: num(/(\d+) of them where a seizure was legal/),
    };
    metrics[size] = m;
    console.log(`  ${size}v${size}  ${JSON.stringify(m)}`);
    if (!m.deterministic) fail(`${label}: DIVERGED (two runs of the same seed differ)`);
    if (sizeBudget.max_stall_seconds != null && m.stall_seconds != null && m.stall_seconds > sizeBudget.max_stall_seconds)
      fail(`${label}: ${m.stall_seconds}s of stalls exceeds budget ${sizeBudget.max_stall_seconds}s`);
    // A size may set its own `require_winner` (PT21-4: 1v1 is a dev setup only, D8, and its
    // 120 s rounds draw often enough that any collision change can re-roll it into "no winner").
    const needWinner = sizeBudget.require_winner ?? budget.require_winner;
    if (!/^team_/.test(m.winner)) {
      if (needWinner) fail(`${label}: no winner (${m.winner})`);
      else console.log(`  note  ${label}: no winner (${m.winner}), not gated at this size`);
    }
  }
}

// ---- 2b. Tick budget (hitching) -----------------------------------------
// Wall-clock, so machine-dependent: gated only on the over-budget tick count, with
// the PLAN.md P0-2 target as the limit, and p99 printed for the record.
// 1v1 is the development setup; 3v3 and 4v4 are sizes the game ships (D8, P0-2b).
// 4v4 is printed, not gated: its worst ticks sit at 31-34 ms on the dev laptop and
// it measured 0-5 over across ten runs, so gating it would fail on noise.
if (!args.has("--quick") && !framesOnly && wants("ticks")) {
  console.log("\n== Tick budget ==");
  const budget = readBudget();
  for (const [size, gated] of [[1, true], [3, true], [4, false]]) {
    const label = `perf_probe ${size}v${size}`;
    const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", "res://tools/perf_probe.gd", "--", `--team-size=${size}`, ...levelArgs], { timeoutSec: 300 });
    const m = r.out.match(/p99 ([\d.]+)\s+worst ([\d.]+) ms\s+(\d+) of (\d+) ticks over budget/);
    if (r.timedOut) { fail(`${label}: timed out`); continue; }
    if (!m) { fail(`${label}: no spread line\n${tail(r.out, 8)}`); continue; }
    const tick = { p99_ms: Number(m[1]), worst_ms: Number(m[2]), over_budget: Number(m[3]), of: Number(m[4]) };
    console.log(`  ${size}v${size}  ${JSON.stringify(tick)}${gated ? "" : "  (not gated)"}`);
    if (gated && budget.max_over_budget_ticks != null && tick.over_budget > budget.max_over_budget_ticks)
      fail(`${label}: ${tick.over_budget} of ${tick.of} ticks over the 33 ms budget, limit ${budget.max_over_budget_ticks}`);
  }
}

// ---- 2c. Network --------------------------------------------------------
// net_loopback and net_lobby run host and guest in ONE process (lockstep scores;
// a dropped guest's seat kept by a bot and reclaimed). net_smoke runs the real game
// scene TWICE, as a headless host and a headless guest over ENet on localhost, and
// checks every tick both hashed agrees (P0-9: 5 of 5 runs clean, ~70 s). Not in
// --quick because of that minute.
if (!args.has("--quick") && !framesOnly && wants("network")) {
  console.log("\n== Network ==");
  for (const [tool, verdict] of [["net_loopback", "IN LOCKSTEP"], ["net_lobby", "SEAT KEPT"]]) {
    const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", `res://tools/${tool}.gd`, "--", ...levelArgs], { timeoutSec: 300 });
    if (r.timedOut) fail(`${tool}: timed out`);
    else if (r.status !== 0 || !r.out.includes(`--- ${verdict}`)) fail(`${tool}: no "${verdict}"\n${tail(r.out, 12)}`);
    else console.log(`  ok    ${tool}  ${verdict}`);
  }
  // P6-1: the same lockstep with 100 ms one way and 5% loss (reliable loss = a
  // round trip later, in order). 300 ticks: each tick waits on the wall clock.
  {
    const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", "res://tools/net_loopback.gd", "--", "--latency-ms=100", "--loss=0.05", "--ticks=300", ...levelArgs], { timeoutSec: 300 });
    if (r.timedOut) fail("net_loopback (100 ms, 5% loss): timed out");
    else if (r.status !== 0 || !r.out.includes("--- IN LOCKSTEP")) fail(`net_loopback (100 ms, 5% loss): no "IN LOCKSTEP"\n${tail(r.out, 12)}`);
    else console.log("  ok    net_loopback  IN LOCKSTEP at 100 ms + 5% loss");
  }
  // PT14-2: the tick stream and guest input go unreliable with repeats; the second
  // run drops 3% of them at both ends and must agree on every tick all the same.
  for (const extra of [[], ["--loss=0.03"]]) {
    const label = extra.length ? "net_smoke (3% loss)" : "net_smoke";
    const s = spawnSync(process.execPath, [join(HERE, "net_smoke.mjs"), "--json", `--map=${map}`, ...extra], { cwd: ROOT, encoding: "utf8", timeout: 600000 });
    const line = (s.stdout ?? "").trim().split("\n").filter((l) => l.startsWith("{")).pop();
    const report = line ? JSON.parse(line) : null;
    if (!report) fail(`${label}: no report\n${tail(`${s.stdout ?? ""}\n${s.stderr ?? ""}`, 12)}`);
    else if (!report.ok) fail(`${label}: ${report.failures.join("; ")}`);
    else console.log(`  ok    ${label}  two processes, ${report.compared} ticks agree on ${report.map} / ${report.guest_map}, guest seated in ${report.guest_seated_ms} ms, moved ${report.guest_moved}`);
  }
}

// ---- 2d. Render counters ------------------------------------------------
// Draw calls and triangles for a few fixed views (render_budget.json `gate`), each
// held to its own limit (the measured value plus ~10 %, P3-6) and to the per-view
// budget. Windowed, so not in --quick. Frame and GPU time are NOT gated: they are
// wall-clock on a laptop (same reasoning as the tick budget); render_stats.mjs
// prints them.
if (!args.has("--quick") && !framesOnly && !otherMap && wants("render")) {
  console.log("\n== Render counters ==");
  const rb = readJson(join(HERE, "render_budget.json"), {});
  const all = readJson(VIEWS_PATH, { views: [] }).views;
  for (const [name, limit] of Object.entries(rb.gate ?? {})) {
    const v = all.find((x) => x.name === name);
    if (!v) { fail(`render ${name}: not in views.json`); continue; }
    const path = join(FRAMES_DIR, "stats", `${name}.png`);
    mkdirSync(dirname(path), { recursive: true });
    const a = ["--rendering-driver", "opengl3", "--path", GODOT_PROJECT, "--", "--capture", "--capture-clean", "--capture-stats",
      `--capture-delay=${v.delay ?? 3}`, `--capture-path=${path}`];
    if (v.chase) {
      a.push(`--capture-chase=${v.chase.join(",")}`);
      if (v.facing) a.push(`--capture-facing=${v.facing.join(",")}`);
      if (v.pitch != null) a.push(`--capture-pitch=${v.pitch}`);
    } else {
      a.push(`--capture-at=${v.at.join(",")}`);
      if (v.look) a.push(`--capture-look=${v.look.join(",")}`);
    }
    if (v.args) a.push(...v.args);
    const r = godot(a, { timeoutSec: 120, wrap: true });
    const rs = r.out.match(/^RENDER_STATS \S+ (\{.*\})\s*$/m);
    if (!rs) { fail(`render ${name}: no RENDER_STATS line\n${tail(r.out, 6)}`); continue; }
    const s = JSON.parse(rs[1]);
    const over = ["draw_calls", "triangles"].filter((k) => {
      const max = Math.min(limit[k] ?? Infinity, rb.per_view?.[k] ?? Infinity);
      return s[k] > max;
    });
    const text = `${name}  draws ${s.draw_calls} (limit ${limit.draw_calls}), triangles ${s.triangles} (limit ${limit.triangles})`;
    if (over.length) fail(`render ${text}: over on ${over.join(", ")}`);
    else console.log(`  ok    ${text}`);
  }
}

// ---- 2e. Style gate -----------------------------------------------------
// PT24-4: every drawn piece of the 3v3 match world and the menu backdrop held to
// LOOK.md (L3 soft edges, L4 palette, L5 texture density, L7 budgets and library
// materials, L8 not floating). Any problem line fails; waivers live only in
// godot/art/materials/model_materials.cfg (`exempt`, `kept`). Headless, ~15 s.
if (!args.has("--quick") && !framesOnly && !otherMap && wants("style")) {
  console.log("\n== Style gate ==");
  const r = godot(["--headless", "--path", GODOT_PROJECT, "--script", "res://tools/style_gate.gd"], { timeoutSec: 180 });
  const problems = r.out.split(/\r?\n/).filter((l) => /^STYLE: L\d/.test(l));
  const summary = (r.out.match(/^STYLE_SUMMARY (.*)$/m) ?? [, ""])[1].trim();
  if (r.timedOut) fail("style_gate: timed out");
  else if (problems.length > 0 || !/^STYLE: 0 problems/m.test(r.out) || r.status !== 0)
    fail(`style_gate: ${problems.length} problems\n${problems.slice(0, 12).join("\n") || tail(r.out, 12)}`);
  else console.log(`  ok    0 problems (${summary})`);
}

// ---- 3. Frames ----------------------------------------------------------
if (args.has("--frames") || framesOnly) {
  console.log("\n== Frames ==");
  const prefixes = viewPrefix.split(",");
  const views = readJson(VIEWS_PATH, { views: [] }).views.filter((v) => prefixes.some((p) => v.name.startsWith(p)));
  mkdirSync(FRAMES_DIR, { recursive: true });
  for (const v of views) {
    const path = join(FRAMES_DIR, `${v.name}.png`);
    const a = ["--rendering-driver", "opengl3", "--path", GODOT_PROJECT, "--", "--capture", "--capture-clean", "--capture-stats",
      `--capture-delay=${v.delay ?? 3}`, `--capture-path=${path}`];
    // A free camera ("at"/"look"), or a body at "chase" (feet) seen through the
    // real chase rig, facing "facing", pitched "pitch" degrees.
    if (v.chase) {
      a.push(`--capture-chase=${v.chase.join(",")}`);
      if (v.facing) a.push(`--capture-facing=${v.facing.join(",")}`);
      if (v.pitch != null) a.push(`--capture-pitch=${v.pitch}`);
    } else {
      a.push(`--capture-at=${v.at.join(",")}`);
      if (v.look) a.push(`--capture-look=${v.look.join(",")}`);
    }
    // Extra capture flags for this view (e.g. a --capture-prop cash bundle).
    if (v.args) a.push(...v.args);
    const r = godot(a, { timeoutSec: 120, wrap: true });
    // A single shot is written at <name>.png; older runs numbered it <name>_1.png.
    const numbered = path.replace(/\.png$/, "_1.png");
    console.log(existsSync(path) || existsSync(numbered) ? `  shot  ${existsSync(path) ? path : numbered}` : `  FAIL  ${v.name}: no frame written\n${tail(r.out, 6)}`);
    if (!existsSync(path) && !existsSync(numbered)) failures.push(`frame ${v.name}`);
    const arm = r.out.match(/chase arm .*/);
    if (arm) console.log(`        ${arm[0]}`);
    // Renderer counters for the same frame (RenderStats); frame time is render_stats.mjs's job.
    const rs = r.out.match(/^RENDER_STATS \S+ (\{.*\})\s*$/m);
    if (rs) {
      const s = JSON.parse(rs[1]);
      console.log(`        draws ${s.draw_calls}, triangles ${s.triangles}, objects ${s.objects}`);
    }
  }
  console.log("  -> open each PNG with the Read tool and judge it against STYLE.md / the checklist in PLAN.md.");
}

// ---- 4. Baseline update -------------------------------------------------
if (args.has("--update-baseline") && !framesOnly) {
  if (failures.length) { console.log("\nNot updating baseline: there are failures."); }
  else {
    writeFileSync(BASELINE_PATH, JSON.stringify(counts, null, 2) + "\n");
    const budget = readJson(BUDGET_PATH, {});
    for (const [size, m] of Object.entries(metrics)) {
      const sizeBudget = budget.bot_match?.[size];
      if (sizeBudget && m.stall_seconds != null)
        sizeBudget.max_stall_seconds = Math.min(sizeBudget.max_stall_seconds ?? Infinity, m.stall_seconds);
    }
    writeFileSync(BUDGET_PATH, JSON.stringify(budget, null, 2) + "\n");
    console.log("\nBaseline and budget updated (ratchet: they only tighten).");
  }
}

if (only.length) console.log(`\n(only: ${only.join(", ")})`);
console.log(failures.length ? `\nVERIFY: ${failures.length} problem(s)` : "\nVERIFY: healthy");
process.exit(failures.length ? 1 : 0);

function tail(text, n) {
  return text.trim().split("\n").slice(-n).map((l) => `        ${l}`).join("\n");
}
