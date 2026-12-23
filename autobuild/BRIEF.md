# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (after PT22-6): top PROGRESS entry is PT22-6 (a picture task). Judged
inner_rest_a, inner_far_a, inner_jamb_a, inner_head_b, inner_meet_b, front_out_a, front_in_b,
front_jamb_b, back_in_a in autobuild/slice/pt22/PT22-6/. What they show: the inside double doors sit
tight in a thin white casing, with no stone or light between leaf, stop and casing; the leaves meet in a
hairline; the levers mirror each other; the front pair fits its reveal with one dark meeting line. Only
the 1.5 cm floor notch shows, and the rule excludes it. back_in_a's navy slider is PT22-7's work. No
REDO. One note outside PT22-6's scope: front_in_b shows no levers on the front door's INSIDE face
(only a small dark keyhole). The task did not ask for them, so it is not a REDO. Briefed PT22-7,
PT22-8, PT22-9. Earlier notes are in git history. -->

## PT22-9 — Credits, audit, speed

**Approach**
1. Credits (CC BY 4.0): add "Lace Up Ankle Boots (Retopologized)" by billionlioe and "house slippers"
   by headless_christ, with the URLs from `PLAN.md`, to `CREDITS.md`, `godot/content/credits.md` (the
   in-game credits screen reads it: check by grep `credits.md` in `godot/ui`), and `ASSETS.md`. Mark
   "(modified)" if PT22-1's import mirrored, recoloured or cut them: read PT22-1's `PROGRESS.md` entry
   and the `.source.json` files. Follow the PT21-9/PT19-11 entries' format.
2. Log the PT22-8 table (and any PT22-7 door model, plus the new floor texture) in `ASSETS.md` as CC0.
3. Run the full clip audit: `node autobuild/clip_audit.mjs`, in three runs per the `clip-audit-split-runs`
   memory (props / other tool sections including doors, gaps and panels / ending). It must end at zero
   findings. Fix what it finds within the rules. Anything it cannot fix goes to the user as a list in
   `PROGRESS.md`.
4. FPS: as PT21-10 (its numbers in `PROGRESS.md`; PT22-5's Low reading: approach 7.7 ms,
   ext_street_along 8.3 ms). `node autobuild/render_stats.mjs` (High counters vs
   `autobuild/render_budget.json`) and `godot/tools/perf_probe.gd` / `--capture-timing=120` for Low:
   the busiest rooms, both kitchens, the back garden and the street. Low must not be slower than
   PT21-10's. If it is: LODs, hide small props or leaf cards on Low, share materials.
5. Update the "Still low-poly" list in `PROGRESS.md` and `godot/PLAYTEST.md`.

**Already decided**
- The credit lines are exactly as `PLAN.md` gives them: title, author, URL, licence "CC BY 4.0".
- Measurement noise: a Low reading within 0.2 ms of PT21-10's counts as "not dropped". Log as REVIEW
  if used.
- cam_railing_backed is close to its 280,000 limit. If PT22-7/8 pushed it over, cut triangles in
  what those tasks added first.

**Files likely touched**
`CREDITS.md`, `godot/content/credits.md`, `ASSETS.md`, `godot/PLAYTEST.md`, `PROGRESS.md`, maybe
`DECISIONS.md`; fixes, if the audit finds any, in the art files it names.

**Done means**
- Both credits are in all three places, and the in-game credits screen shows them. Check by reading the
  file the screen loads; no capture.
- The whole clip audit gives total=0 (or the user list is in `PROGRESS.md`).
- A table of High/Low numbers per view in `PROGRESS.md`, with Low not below PT21-10's.
- The full `node autobuild/verify.mjs` runs ONCE at the end, before committing. No pictures for this
  task.

**Do NOT**
- Take frames, sheets or sweeps (none for this task).
- Do bot-balance work or write new test files.
- Re-import or re-decimate models to fix FPS without checking the `decimation-breaks-models` memory.
- Change gameplay or collision to fix FPS.
