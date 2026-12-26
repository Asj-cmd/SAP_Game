// Runs several node scripts of this folder side by side and prints each one's output
// when all are done, optionally only the lines that match a regex.
//   node autobuild/run_parallel.mjs [--max=3] "<script.mjs args...>" "<script.mjs args...> ## <regex>" ...
import { spawn } from "node:child_process";

const max = Number((process.argv.find((a) => a.startsWith("--max=")) ?? "--max=3").slice(6));
const queue = process.argv.slice(2).filter((a) => !a.startsWith("--max="));
const results = [];
let failed = false;

function run(line, index) {
  const [command, filter] = line.split(" ## ");
  const [script, ...args] = command.trim().split(/\s+/);
  const began = Date.now();
  return new Promise((resolve) => {
    let out = "";
    const child = spawn(process.execPath, [`autobuild/${script}`, ...args]);
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (out += d));
    child.on("close", (code) => {
      if (code !== 0) failed = true;
      const wanted = filter ? new RegExp(filter) : /./;
      results[index] = `=== ${command.trim()} (exit ${code}, ${Math.round((Date.now() - began) / 1000)} s)\n`
        + out.split("\n").filter((l) => wanted.test(l)).join("\n");
      resolve();
    });
  });
}

let next = 0;
await Promise.all(Array.from({ length: max }, async () => {
  while (next < queue.length) {
    const index = next++;
    await run(queue[index], index);
  }
}));
console.log(results.join("\n"));
process.exit(failed ? 1 : 0);
