// Runs one or more godot/tests/<name>_test.gd suites headless and prints the
// summary lines (passed/failed and each failure). Usage:
//   node autobuild/run_test.mjs capture_system movement_system
import { spawnSync } from "node:child_process";

const GODOT = process.env.GODOT_BIN || "godot";
let failed = false;
for (const name of process.argv.slice(2)) {
  const r = spawnSync(GODOT, ["--headless", "--path", "godot", "--script", `res://tests/${name}_test.gd`],
    { encoding: "utf8" });
  const out = `${r.stdout ?? ""}${r.stderr ?? ""}`;
  const keep = out.split("\n").filter((l) => /passed|FAIL|^\s+- |ERROR|Parse|SCRIPT/.test(l));
  console.log(`--- ${name} (exit ${r.status})`);
  console.log(keep.join("\n"));
  if (r.status !== 0) failed = true;
}
process.exit(failed ? 1 : 0);
