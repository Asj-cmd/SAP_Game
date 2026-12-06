# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

## PT11-3 — Grass patches

**Approach**
1. Reproduce both before changing anything, with two diagnostic shots that count against the one
   capture set: the raid-1 lineup wide shot (`--capture-lineup=0.8`, see `greybox_main.gd` ~346) and an
   exterior view over team_a's (green) picnic table (`team_a/yard_table` → `picnic_table`,
   `furniture_dresser.gd` ~624). Crop with `tools/crop_frame.gd`.
2. (a) Faded lawn with horizontal lines. Check in this order and name the cause in `PROGRESS.md`:
   - the `lawn` material in `godot/art/theme/default_theme.tres` (~279) has no `texture_filter = 5`
     (anisotropic), unlike `path` and the others, so at a grazing angle the mipmaps blur it pale and the
     generated texture's mowing stripes (`make_outdoor_textures.gd` `_lawn`, two pairs a tile) alias into
     horizontal bands;
   - z-fighting: the lot lawn (`exterior_builder.gd` `LAWN_LIFT` 0.3) under the outdoor yard patches
     (`greybox_main.gd` `PATCH_THICKNESS` 0.6) at lineup distance, with `ChaseCamera.NEAR_PLANE` 10;
   - the material's `albedo_color (1.0, 0.92, 1.1)` tint washing the green out.
3. (b) The flat faded patch under the table: the yard patches follow the walkable floor and leave a hole
   round everything standing in a yard (`exterior_builder.gd` `_lot_ground` comment ~179). Under the
   table either the lot lawn shows with different UVs/scale, or the plain `lawn_colour` ground box shows.
   Find which, and make the ground under props the same lawn as around it.
4. Fix both, then check every exterior camera: the lineup, play (chase in the yard), the menu orbit
   (`menu_backdrop.gd`) and the end sequence.
5. Full verify once, commit.

**Already decided**
- The lawn gets `texture_filter = 5` like the other outdoor finishes. If the stripes still band, soften
  the mowing stripes in the generated texture (re-run `make_outdoor_textures`, deterministic) rather than
  removing the grass detail.
- Z-fighting is fixed by separation, not by moving the near plane: lift the yard-patch top clear of the
  lot lawn (≥ 1.5 cm apart), or don't draw the lot lawn where a patch covers it. Presentation meshes
  only; walkable floors and collision never move.
- The same lawn material with the same world UVs everywhere, under and around props; no separate patch colour.
- Stay inside the P1-1 budgets (`STYLE.md`, `autobuild/render_budget.json`); no new lights or shadows.
- Not REVIEW (a bug fix): one `DECISIONS.md` log line per cause found.

**Files likely touched**
- `godot/art/theme/default_theme.tres` (the `lawn` sub-resource)
- `godot/game/art/exterior_builder.gd` (`_lot_ground`, `LAWN_LIFT`, `_flat`)
- `godot/game/greybox/greybox_main.gd` (outdoor patch mesh ~3414, `PATCH_THICKNESS`)
- `godot/game/art/shell_builder.gd` (`floor_mesh`)
- `godot/tools/make_outdoor_textures.gd` and `godot/art/textures/generated/lawn_diff.png` (only if the
  stripes are softened)

**Done means**
- Full `node autobuild/verify.mjs` once, at the end: every suite at its pin, the render gate views within
  budget, bot match and net unchanged (no sim change).
- **Frames (ONE set, at the end):** in `autobuild/frames/pt11_3/`: the raid-1 lineup wide shot
  (`--capture-lineup=0.8`), an exterior or chase view over team_a's picnic table and one over team_b's
  barbecue, the menu orbit (`--capture-screen=menu`) and the end winners' shot (`--capture-screen=end`).
  Each must show an even, saturated lawn with no horizontal bands or lines, and no flat differently
  coloured patch under any yard prop. **At most one redo.**

**Do NOT**
- Move collision, the walkable surface, zones or yard boundaries (`build_house.gd`, `LevelDef`).
- Change the near plane, the tonemap or the lighting setup.
- Re-dress the yards or add props; no render-stats sweeps beyond the verify gate.
