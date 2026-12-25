// PT16-7: the two-instance multiplayer test. For each case, a headless host and a
// headless guest of the real game on this PC, through the real ENet transport with
// lag (default 100 ms each way) and 2 % loss on unreliable packets, going the way a
// player does: Multiplayer > Host, Join with the code, seats and the bots switch in
// the lobby, Start, play, results, Another feud, leaving (godot/game/debug/net_case.gd).
//
//   node autobuild/mp_cases.mjs                       # all nine cases, one after another
//   node autobuild/mp_cases.mjs --case=same_bots,rematch
//   options: --team-size=2 --speed=4 --latency=100 --loss=0.02 --json --verbose
//            --map=suburban (given to the host only; both ends must end up on it)
//
// Cases: opposite_bots, same_bots, opposite_nobots, same_nobots (Start refused),
// reseat_after_fill, rematch, guest_rejoin, host_leaves, typed_address (PT23-1: the
// guest types "127.0.0.1:24545" on the Join card; done once seated). Each prints one line:
// "ok   <case> ..." or "FAIL <case> at tick N: what". Exit 1 if any failed.
//
// Speed: both ends run their clocks `--speed` times faster (Engine.time_scale), and
// the latency is divided by it, so it stays 100 ms in game time. Not part of
// verify.mjs (too long for it); cases share UDP port 24545, so never run two at once
// or beside verify / net_smoke.
import { spawn } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const argv = process.argv.slice(2);
const opt = (name, fallback) => {
  const hit = argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : fallback;
};
const ALL = ["opposite_bots", "same_bots", "opposite_nobots", "same_nobots",
  "reseat_after_fill", "rematch", "guest_rejoin", "host_leaves", "typed_address"];
const cases = opt("case", "") ? opt("case", "").split(",") : ALL;
const teamSize = Number(opt("team-size", "2"));
const speed = Number(opt("speed", "4"));
const latency = Number(opt("latency", "100"));
const loss = Number(opt("loss", "0.02"));
const map = opt("map", "house");
const verbose = argv.includes("--verbose");
const CASE_TIMEOUT_MS = 600000;

const common = (name, role) => ["--headless", "--path", "godot", "--", "--menu",
  `--net-smoke-case=${name}`, `--net-smoke-role=${role}`, `--team-size=${teamSize}`,
  `--time-scale=${speed}`, `--net-latency-ms=${Math.max(1, Math.round(latency / speed))}`,
  ...(loss > 0 ? [`--net-loss=${loss}`] : [])];

function run(label, args, onLine) {
  const child = spawn(GODOT, args, { stdio: ["ignore", "pipe", "pipe"] });
  const result = { label, log: [], end: null, code: null };
  let buffer = "";
  const take = (chunk) => {
    buffer += chunk.toString();
    const lines = buffer.split(/\r?\n/);
    buffer = lines.pop();
    for (const line of lines) {
      result.log.push(line);
      if (line.startsWith("MPCASE end ")) result.end = JSON.parse(line.slice(11));
      if (verbose && line.startsWith("MPCASE")) console.log(`  [${label}] ${line}`);
      onLine?.(line);
    }
  };
  child.stdout.on("data", take);
  child.stderr.on("data", take);
  result.done = new Promise((resolve) => child.on("close", (code) => { result.code = code; resolve(); }));
  result.kill = () => child.kill();
  return result;
}

const waitFor = (promise, ms) => Promise.race([promise, new Promise((r) => setTimeout(() => r("timeout"), ms))]);

async function runCase(name) {
  const started = Date.now();
  const procs = [];
  const failures = [];
  let onListening;
  const listening = new Promise((r) => { onListening = r; });
  let onTakeover;
  const takeover = new Promise((r) => { onTakeover = r; });
  const host = run("host", common(name, "host").concat([`--map=${map}`]), (line) => {
    const code = line.match(/^MPCASE host listening code=(\S+)/);
    if (code) onListening(code[1]);
    if (line.startsWith("MPCASE host takeover")) onTakeover();
  });
  procs.push(host);
  const timer = setTimeout(() => { failures.push("timed out"); for (const p of procs) p.kill(); }, CASE_TIMEOUT_MS);
  const code = await waitFor(listening, 90000);
  let guest = null;
  let rejoined = null;
  if (code === "timeout") {
    failures.push("host never started listening");
    host.kill();
  } else {
    // PT23-1: typed_address's guest types an address with its port, not the code.
    const typed = name === "typed_address" ? "127.0.0.1:24545" : code;
    guest = run("guest", common(name, "guest").concat([`--net-smoke-code=${typed}`]));
    procs.push(guest);
    if (name === "guest_rejoin") {
      await guest.done;
      const seat = guest.log.map((l) => l.match(/^MPCASE guest seated actor=(\d+)/)).find(Boolean);
      if (guest.end?.ok && seat) {
        if ((await waitFor(takeover, 120000)) === "timeout") {
          failures.push("no bot took the left guest's seat within 120 s");
        } else {
          rejoined = run("guest2", common(name, "guest").concat([`--net-smoke-code=${code}`,
            `--net-smoke-rejoin-actor=${seat[1]}`]));
          procs.push(rejoined);
        }
      }
    }
  }
  await Promise.all(procs.map((p) => p.done));
  clearTimeout(timer);

  for (const p of procs) {
    if (!p.end) failures.push(`${p.label}: no end line (exit ${p.code})`);
    else if (!p.end.ok) failures.push(`${p.label}: ${p.end.problem}`);
  }
  // Cross-checks between the ends.
  const h = host.end;
  const g = guest?.end;
  if (h?.ok && g?.ok) {
    for (const [label, end] of [["host", h], ["guest", g]])
      if (end.map !== map) failures.push(`the ${label} ended on ${end.map}, not ${map}`);
    if (["opposite_bots", "same_bots", "opposite_nobots"].includes(name) && !(h.results && g.results))
      failures.push("the results never showed on both ends");
    if (name === "rematch" && !(h.rematched && g.rematched)) failures.push("Another feud did not start on both ends");
    if (name !== "host_leaves" && name !== "same_nobots" && h.guest_actor !== g.actor && name !== "guest_rejoin")
      failures.push(`the host plays the guest on actor ${h.guest_actor}, the guest drives ${g.actor}`);
    if (name === "guest_rejoin" && !(h.takeover && h.reclaimed)) failures.push("the seat was not held and reclaimed");
  }
  const ticks = h?.tick ?? -1;
  const wall = Math.round((Date.now() - started) / 1000);
  const problem = failures[0];
  const tickOf = problem?.match(/tick (\d+)/)?.[1] ?? ticks;
  const line = problem
    ? `FAIL ${name} at tick ${tickOf}: ${failures.join("; ")}`
    : `ok   ${name}  ticks ${ticks}  raids ${h?.round ?? "-"}  map ${h?.map ?? "-"} / ${g?.map ?? "-"}  wall ${wall} s`;
  if (problem && !verbose) {
    for (const p of procs) {
      console.log(`--- ${p.label} (exit ${p.code}), last lines ---`);
      console.log(p.log.filter((l) => l.trim()).slice(-12).join("\n"));
    }
  }
  return { case: name, ok: !problem, ticks, wall_s: wall, failures, host: h, guest: g, guest2: rejoined?.end ?? null, line };
}

const results = [];
console.log(`mp_cases: ${cases.length} case(s), ${teamSize}v${teamSize}, speed x${speed}, ` +
  `latency ${latency} ms (game time), loss ${loss * 100} % unreliable`);
for (const name of cases) {
  const result = await runCase(name);
  results.push(result);
  console.log(result.line);
}
if (argv.includes("--json")) console.log(JSON.stringify(results));
process.exit(results.every((r) => r.ok) ? 0 : 1);
