// Tests for planning.mjs (which task the loop works on next, and whether BRIEF.md covers it).
// No Claude call, no loop.   node autobuild/planning_test.mjs
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { briefHeadings, firstOpenTaskId, firstOpenTaskLine, hasBriefFor, pickWorkerModel } from "./planning.mjs";

let bad = 0;
const check = (ok, line) => { if (!ok) bad++; console.log(`${ok ? "ok " : "BAD"}  ${line}`); };

console.log("== Task ids ==");
const ids = [["P3-4", "P3-4"], ["P2-1b", "P2-1b"], ["PT14-1", "PT14-1"], ["PT2-5b", "PT2-5b"], ["PA-1", "PA-1"], ["PA-12", "PA-12"], ["PB-3", "PB-3"]];
for (const [id, want] of ids) {
  const got = firstOpenTaskId(`intro\n- [ ] **${id} Some task.** text\n`);
  check(got === want, `open "${id}" -> ${got}`);
}
for (const notId of ["PLAN-1", "PAX-1", "P-1", "XPT1-1"]) {
  const got = firstOpenTaskId(`- [ ] **${notId} Not a task id.**\n`);
  check(got === null, `"${notId}" is not a task id -> ${got}`);
}

console.log("== Which task is first ==");
const plan = [
  "## Playtest 14",
  "- [x] **PT14-1 Done.** *(Done.)*",
  "- [-] **PT14-2 Deferred.**",
  "- [B] **PT14-3 Blocked.**",
  "- [~] **PT14-4 Half done.**",
  "- [ ] **PT14-5 Open.**",
  "## Production audit",
  "- [ ] **PA-1 Colour-blind option.**",
].join("\n");
check(firstOpenTaskId(plan) === "PT14-4", `[x], [-] and [B] are skipped, [~] counts -> ${firstOpenTaskId(plan)}`);
const auditOnly = plan.replace("- [~] **PT14-4", "- [x] **PT14-4").replace("- [ ] **PT14-5", "- [x] **PT14-5");
check(firstOpenTaskId(auditOnly) === "PA-1", `only the audit task left -> ${firstOpenTaskId(auditOnly)}`);
check(firstOpenTaskLine(auditOnly)?.startsWith("- [ ] **PA-1"), `its line is found too`);
check(firstOpenTaskId(auditOnly.replace("- [ ] **PA-1", "- [x] **PA-1")) === null, "nothing open -> null");
check(pickWorkerModel("- [ ] **PA-2 Error log.** (worker: fable)\n", { workerModel: "opus" }).model === "fable", "a worker tag on an audit task is read");

console.log("== BRIEF.md headings ==");
const brief = "# Brief\n\n## PT14-6 — Receipt\ntext\n\n## PA-1 — Colour-blind option\ntext\n\n## P3-4 — Old\n";
check(JSON.stringify(briefHeadings(brief)) === JSON.stringify(["PT14-6", "PA-1", "P3-4"]), `headings -> ${briefHeadings(brief).join(", ")}`);
check(hasBriefFor(brief, "PA-1") && !hasBriefFor(brief, "PA-2") && !hasBriefFor(brief, null), "hasBriefFor PA-1 yes, PA-2 no, null no");

console.log("== The real PLAN.md ==");
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const real = readFileSync(join(root, "PLAN.md"), "utf8");
const openLines = (real.match(/^- \[[ ~]\] /gm) ?? []).length;
const first = firstOpenTaskId(real);
check(openLines === 0 ? first === null : first !== null, `${openLines} open line(s); first open task id: ${first}`);

console.log(bad ? `\n${bad} BAD` : "\nall ok");
process.exit(bad ? 1 : 0);
