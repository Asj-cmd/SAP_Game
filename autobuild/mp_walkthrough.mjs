// PT10-7: the multiplayer walkthrough, two windows on this PC. Starts the host
// pilot, then the guest pilot once the host has written its join code, waits for
// both, prints both reports and copies their frames to
// autobuild/slice/mp_walkthrough/{host,guest}/.
//   node autobuild/mp_walkthrough.mjs [--speed=2] [--team-size=3] [--timeout=1500] [--host-leaves]
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const GODOT = process.env.GODOT_BIN || "C:/Godot/Godot_v4.7.1-stable_win64_console.exe";
const arg = (name, fallback) => {
  const found = process.argv.find((a) => a.startsWith(`--${name}=`));
  return found ? found.slice(name.length + 3) : fallback;
};
const speed = arg("speed", "2");
const teamSize = arg("team-size", "3");
const timeout = Number(arg("timeout", "1500")) * 1000;
const appData = process.env.APPDATA || path.join(os.homedir(), "AppData", "Roaming");
const userDir = path.join(appData, "Godot", "app_userdata", "Cash Grab");
const codeFile = path.join(userDir, "pilot_code.txt");
const outRoot = path.join("autobuild", "slice", "mp_walkthrough");

for (const stale of [codeFile, path.join(userDir, "pilot_guest_done.txt")]) fs.rmSync(stale, { force: true });
for (const role of ["host", "guest"]) fs.rmSync(path.join(userDir, `pilot_${role}`), { recursive: true, force: true });

const noise = /Leaked instance|utilities\.cpp|ObjectDB instances|object\.cpp|resource\.cpp|still in use at exit|^\s*$/;
function launch(role, extra) {
  const child = spawn(GODOT, ["--path", "godot", "--", `--pilot=${role}`, `--pilot-speed=${speed}`,
    `--team-size=${teamSize}`, ...extra], { stdio: ["ignore", "pipe", "pipe"] });
  const lines = [];
  const take = (chunk) => {
    for (const line of chunk.toString().split("\n")) {
      if (noise.test(line)) continue;
      lines.push(line);
      if (line.startsWith("PILOT") || /ERROR|SCRIPT ERROR/.test(line)) console.log(`[${role}] ${line.trimEnd()}`);
    }
  };
  child.stdout.on("data", take);
  child.stderr.on("data", take);
  const done = new Promise((resolve) => child.on("exit", (code) => resolve(code)));
  const killer = setTimeout(() => child.kill("SIGKILL"), timeout);
  done.then(() => clearTimeout(killer));
  return { child, done, lines };
}

// PA-3: --host-leaves = the host leaves first and the guest times its way back to
// the title ("The host left.", within 2 s).
const hostLeaves = process.argv.includes("--host-leaves") ? ["--pilot-host-leaves"] : [];
fs.rmSync(path.join(userDir, "pilot_host_left.txt"), { force: true });
const host = launch("host", [...hostLeaves]);
const started = Date.now();
while (!fs.existsSync(codeFile) && Date.now() - started < 90_000) await new Promise((r) => setTimeout(r, 500));
if (!fs.existsSync(codeFile)) console.log("mp_walkthrough: the host never wrote a code");
const guest = launch("guest", ["--identity=pilot-guest-window", ...hostLeaves]);
const [hostExit, guestExit] = await Promise.all([host.done, guest.done]);

for (const role of ["host", "guest"]) {
  const from = path.join(userDir, `pilot_${role}`);
  const to = path.join(outRoot, role);
  fs.rmSync(to, { recursive: true, force: true });
  fs.mkdirSync(to, { recursive: true });
  if (!fs.existsSync(from)) continue;
  for (const file of fs.readdirSync(from)) fs.copyFileSync(path.join(from, file), path.join(to, file));
  const report = path.join(from, "report.txt");
  console.log(`\n==== ${role} report ====\n${fs.existsSync(report) ? fs.readFileSync(report, "utf8") : "(none)"}`);
}
console.log(`exit host ${hostExit}, guest ${guestExit}`);
if (hostExit !== 0 || guestExit !== 0) {
  console.log("---- host tail ----\n" + host.lines.slice(-25).join("\n"));
  console.log("---- guest tail ----\n" + guest.lines.slice(-25).join("\n"));
}
