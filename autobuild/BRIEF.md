# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 21): top PROGRESS entry is PT21-9 (not a picture task), so no frames
judged and no REDO. PT21-10 is the only open task in PLAN.md; briefed it. Earlier planner notes are in git history. -->

## PT21-10 — Full audit and speed check

**Approach**
1. Read PT20-6's entry in `PROGRESS.md` (its "Clip audit" line and FPS table) and PT19-12's
   "Left for the user" list: these are the baselines. Then work in this order: audit, fix, speed, list.
2. Clip audit, in three runs (each under 10 minutes; the whole audit is ~12, over the limit):
   `node autobuild/clip_audit.mjs --only=props` (~8 min), then
   `--only=doors,bundles,bodies,lineup` (~6 min), then `--only=ending` (~7 min, 4v4 + 2v2).
   Save each run's output to a scratch file under `autobuild/logs/` with node (run_tool shows only the tail).
3. Sort every finding into NEW (not in PT20-6's set: PT21-2's furniture, PT21-3's doors, PT21-4's balcony
   and patio, PT21-5's hedges/shrubs, PT21-6's wall glow / jamb lap, PT21-7's shorter receipt) or OLD
   (PT19-12's 25: bundles 14, bodies 11). Fix every NEW one in presentation or placement (move, raise,
   shrink, turn the drawn piece; or mark it in the audit's allow lists only where it is by design, e.g.
   ROOTED / FLAT / COPY_SETS as PT21-2 did). Rerun only the section whose code or content you changed.
4. Speed: `node autobuild/render_stats.mjs --views=approach_from_south,room_a_gf_kitchen,room_a_up_bedroom,room_b_gf_kitchen,ext_street_along --args="--quality=low"`,
   then the same with `--quality=high` (if PT20-6/PT19-12 passed a `--team-size`, pass the same). Two runs at
   Low. Compare against PT20-6's "Now" column.
5. If a Low view's median frame ms is more than 0.5 ms over PT20-6 on both runs, cut on Low only (order below),
   then measure that view again. High stays as it is.
6. Update the "Still low-poly" list in `PROGRESS.md` (in this task's entry) and `godot/PLAYTEST.md`
   (§"Still low-poly", line ~238) against what the theme really places now (`default_theme.tres` furniture
   map, the exterior builder): take out pieces that PT21-2..5 replaced, keep the rest.
7. Full `node autobuild/verify.mjs` once, at the end; then commit, tick, delete this section.

**Already decided**
- "Zero findings" means zero NEW findings. The 25 OLD lines (PT19-12: 14 bundles falling past an edge,
  8 head-room lines of mom's crouch-walk on the tall tops, 3 pose-wider-than-gap lines) were tried and
  reasoned there; do not retry them (a sim radius moves the bot match; a crouch re-bake risks every crouch).
  If the same lines come back, re-list them for the user in `PROGRESS.md` under "Left for the user",
  pointing to PT19-12. If their count changed, say which and why.
- A NEW finding you cannot fix in two tries goes into that same user list with the reason (not BLOCKED.md).
- The noise line for FPS is 0.5 ms (as PT19-12 / PT20-6). "Not below the PT20 numbers" = no Low view more
  than 0.5 ms slower on both runs.
- Low-only cuts, in this order, stop at the first that brings it back: (a) add the PT21 small pieces
  (papers, computer peripherals, the plants and lamp on the chests, hook rack, welcome mats) to
  `FurnitureDresser.SMALL_DECOR` (Low already drops those via `small_props`); (b) a lower Low
  `prop_lod_bias` in `player_settings.gd`; (c) a Low-only shorter own-draw range than `OWN_RANGE` (30 m),
  e.g. 15 m. Log the cut as REVIEW in `DECISIONS.md`.
- The render gate's railing view is ~2.5k triangles under its 280,000 limit: no fix may add triangles
  there; do not raise any `render_budget.json` limit.
- Log in `DECISIONS.md`: one PT21-10 row for each audit allowance added and each fix; the Low cut (if any)
  as REVIEW.

**Files likely touched**
- `godot/tools/clip_audit.gd` (allow lists, only for by-design cases)
- `godot/art/theme/default_theme.tres` (placement offsets / sizes of drawn pieces)
- `godot/game/art/furniture_dresser.gd` (SMALL_DECOR, ranges), `godot/game/match/player_settings.gd` (Low LOD bias)
- `godot/game/art/door_swinger.gd`, `godot/game/art/room_shading.gd` (only if a door/glow finding)
- `godot/tools/build_house.gd` + `godot/content/levels/house.tres` only if a blocker must move (then re-bake;
  symmetry and match_level must still pass)
- `PROGRESS.md`, `godot/PLAYTEST.md`, `DECISIONS.md`, `PLAN.md`

**Done means**
- Clip audit final code: props 0, doors 0, lineup 0, ending 4v4 0 and 2v2 0; bundles and bodies show no line
  outside PT19-12's listed 25 (fewer is fine). Each run's summary line quoted in `PROGRESS.md`.
- FPS table in `PROGRESS.md` (same 5 views x Low/High, ms / GPU ms / draws / tris, PT20-6 vs now): no Low view
  more than 0.5 ms over PT20-6.
- "Still low-poly" list updated in both places.
- Full `node autobuild/verify.mjs` healthy (once, at the end): every suite at its count, symmetry ok, render gate
  (approach <= 465 / 300,000, railing <= 436 / 280,000, kitchen B <= 371 / 218,000). A 3v3 tick-budget fail with
  an identical bot match: rerun `perf_probe` once (machine load, as PT21-7..9).
- No frames: `render_stats.mjs` writes its own stats PNGs; do not open, judge or reshoot them.

**Do NOT**
- Shoot capture sets, contact sheets, side sweeps or probes (this is not a picture task).
- Touch the sim, collision or bot code to make bundle or body lines go away; no bot-balance work.
- Write new test files; run the whole audit in one go (over 10 minutes); run verify before the end.
- Re-decimate hero models with deep `--max-tris` cuts or merge them (memory: decimation and ModelLod cuts
  break models; merged-mesh LODs do nothing).
- Change the High look, or anything outside the audit, the speed check and the list.
