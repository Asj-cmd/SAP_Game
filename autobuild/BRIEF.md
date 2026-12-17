# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-16 (PT18 start): top PROGRESS entry is "no open task left" (not a PT18 picture task), so no
frames judged and no REDO. Briefed PT18-7, PT18-8, PT18-9. Earlier planner notes are in git history. -->

## PT18-9 — Performance check on the GT 730M

**Approach**
1. "Before" numbers are taken at the start of PT18-8 (read them from PROGRESS.md). If they are missing, take them
   now from the commit before PT18-8 (`git worktree` or a checkout of the theme/dresser files in a scratch copy,
   not `git stash`: memory says other workers may share the tree).
2. Busiest room: measure `room_a_gf_kitchen`, `room_b_gf_kitchen`, `room_a_up_bedroom` and the
   `approach_from_south` view. Tool: `node autobuild/render_stats.mjs --views=<names>` windowed, which runs
   `--capture-stats --capture-timing=N` (frame_ms / seat_gpu_ms median, draws, tris). Run it with
   `--quality=high` and `--quality=low` (check render_stats.mjs passes extra args to Godot; if not, add a
   pass-through flag). `godot/tools/perf_probe.gd` is the SIM tick probe, not FPS: not needed here.
3. Write a before/after table (High and Low, per view: frame ms → FPS, GPU ms, draws, tris) in PROGRESS.md.
4. If Low is slower than before (beyond noise: repeat a view twice; differences under ~0.5 ms are noise): first
   hide small decor on Low (a `hide_small_props` entry in `player_settings.gd` QUALITY, read by the dresser),
   then share materials, then merge the small static pieces; re-measure after each.
5. High must stay inside `render_budget.json` per_view (frame_ms_median 12, seat_gpu_ms_median 9 kitchen).
6. Clip audit re-run: PT18-2 does it (it doesn't exist yet). Say so in PROGRESS.md; do not build it here.
7. Verify once, commit.

**Already decided**
- Low ≥ old Low FPS is the pass line; High is held to the P1-1 budgets, not to its old FPS.
- Small props hidden on Low are non-blocking decor only (never a blocker's drawn piece). Log REVIEW if any hidden.

**Files likely touched**
- `PROGRESS.md`; only if Low regressed: `godot/game/match/player_settings.gd` (QUALITY),
  `godot/game/art/furniture_dresser.gd`; maybe `autobuild/render_stats.mjs` (arg pass-through).

**Done means**
- Table in PROGRESS.md with before/after on High and Low; Low after ≥ Low before in the busiest room.
- Full `node autobuild/verify.mjs` once at the end healthy (render gate within `render_budget.json` `gate`).
- No frames, sheets, sweeps or probes beyond the render_stats timing runs this task is about.

**Do NOT**
- Touch the sim/tick budget, bot code or `metrics_budget.json`.
- Raise a render budget to make a number pass.
- Build the clip audit (PT18-2), redo furniture placement (PT18-8), or capture look frames.
