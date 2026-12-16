# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-16 (PT18 start): top PROGRESS entry is "no open task left" (not a PT18 picture task), so no
frames judged and no REDO. Briefed PT18-7, PT18-8, PT18-9. Earlier planner notes are in git history. -->

## PT18-8 — Put the new models in both houses

**Approach**
1. FIRST, before any change: take PT18-9's "before" numbers (see PT18-9) and write them in PROGRESS.md.
2. Read `godot/tools/build_house.gd` (table: `_piece` = blocking, `_decor` = not blocking, about lines 300-520)
   and list each room's pieces: kitchen (fridge, counters, sink, stove, drawers, dining_table), laundry/jail
   (washer, dryer, shelf_open), bedroom (bed_double, wardrobe x2, dresser), study (desk, screen, bookcase),
   halls (console, coat_stand, sideboard, bookcase), yard (yard_table, plants).
3. Swap by model id in `godot/art/theme/default_theme.tres` `furniture_models`: point each existing id at its new
   .glb (bed_double -> sketchfab bed, wardrobe, fridge, washer, screen -> tv, kitchen_* -> kitchen set parts or
   Poly Haven cabinet/drawer pieces, dining_table -> polyhaven dining_table, desk -> metal_office_desk, plants,
   bookcase stays). Same id = same blocker box = same footprint.
4. Pieces with no slot in the table (sofa, armchairs, coffee table, toilet, bathtub, vanity, office chair, lamps,
   fan, clock, picture frame, pillows, outdoor set, aircon, street lamp): add them as `_decor` (non-blocking)
   only where they sit inside an existing blocker's box or against a wall away from every path, doorway, vault,
   jail, hiding spot and climbable. Anything that would need a NEW blocker is not placed: list it in PROGRESS.md.
   If the house has no bathroom room, do not make one; toilet/bath/vanity stay unplaced (REVIEW note).
5. Mirroring is free: the table is written once in house-local space for both houses; never place per house.
6. `game/art/furniture_dresser.gd`: extend `OWN_LOD_DIR` so `res://art/props/sketchfab/` pieces are also kept
   unmerged with their own LODs (memory: merged-mesh LODs do nothing). Keep the "fitted piece fills its box"
   rule; if a per-axis stretch makes a piece look wrong (bed, fridge), fit uniformly inside the box instead
   (scale = min over axes, stood on the floor, centred, back to the wall), as a per-model flag in the theme.
7. Kitchen set: if it carries wall panels or a backsplash, trim it at import (`--fit=` or drop the node) so
   nothing passes through a wall or window; if it can't be fitted, keep the Kenney run and note it.
8. Rebake `content/levels/house.tres` only if `build_house.gd` changed (decor rows); `--import` before frames
   (memory: rebake needs import). `match_level_test` must pass unchanged apart from counts.
9. Shoot the ONE picture set at the end, judge it, redo at most twice, then verify once and commit.

**Already decided**
- Swap through the theme (data), not code paths (godot/CLAUDE.md: data in content/*.tres).
- A failed import: keep the old piece, write it in PROGRESS.md and BLOCKED.md (not STATUS.md: rewritten by the loop).
- PT17-3 objects above the vaults, the safes and the jail pen are unchanged.
- Log REVIEW in DECISIONS.md: which models went where, uniform vs per-axis fit, unplaced models.

**Files likely touched**
- `godot/art/theme/default_theme.tres`, `godot/game/art/furniture_dresser.gd`, `godot/tools/build_house.gd`
  (decor rows only), `godot/content/levels/house.tres` (rebake), `godot/tests/match_level_test.gd` (counts only),
  `autobuild/test_baseline.json`, `autobuild/render_budget.json` (gate limits only if measured and justified),
  `autobuild/slice/pt18/PT18-8/` (new), `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `match_level_test` passes with only counts changed; symmetry 190/190; bot match identical numbers (art only).
- Full `node autobuild/verify.mjs` once at the end: healthy, incl. render gate (approach_from_south ≤445 draws /
  272k tris, cam_railing_backed ≤436 / 259k, room_b_gf_kitchen ≤371 / 194k). If a gate trips, cut draws
  (share materials, drop small decor) before raising any limit.
- Pictures: ONE capture set at the end, `--quality=high`, windowed, clean: one frame per room in each house from
  the same mirrored spot, i.e. the `room_a_*` / `room_b_*` pairs in `autobuild/views.json` (gf_jail/laundry,
  gf_fronthall, gf_kitchen, gf_backhall, up_study, up_landing_se, up_bedroom, up_landing_nw) plus one yard view
  per house. Each must show the new models standing on the floor, against walls, nothing through a wall, door
  or window, no stretched/squashed piece, no floating, no missing (box-placeholder) piece, both houses alike.
  At most two redo rounds. Save the final set in `autobuild/slice/pt18/PT18-8/` (committed) and list every
  path, with what each shows, in PROGRESS.md.

**Do NOT**
- Move, resize, add or remove any `_piece` blocker, door, vault, jail, hiding spot, climbable or path.
- Place per house by hand, or let the two houses differ.
- Touch the characters, the sim, `content/` numbers, or bot tuning; run sweeps.
- Merge the realistic pieces into the furniture cells; add particles or new lights.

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
