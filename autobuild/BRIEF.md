# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

## PT11-2 — Mom's dress

**Approach**
1. The cause is in `godot/tools/rerig_character.gd` `_paint_apron` (~1331): the apron is a
   triangle-by-triangle repaint of the dress front. On the low-poly mesh its edge follows triangle edges,
   so it reads as a jagged white strip breaking the dress.
2. Replace the repaint with ONE clean overlay shape: an apron panel built as its own thin surface cast on
   the body, the way PT10-10 built the girls' straps (plane cuts of the mesh, 0.5–0.9 cm outside the
   dress, corners taking the skin weights of the nearest body point, `@skin`; see ~639 and ~1256). A bib
   from under the chest to the waist and a skirt panel from the waist to above the knee, straight sides,
   a little narrower than the dress front. The neck straps (`_bar`) can stay. The skirt panel's corners
   take the eased `--skirt` weights of the nearest dress corner, so it moves with the dress in a stride.
3. The dress itself stays its plain colour (no repaint at all).
4. Rebake only mom: `node autobuild/rerig_family.mjs --only=dress`, then a headless `--import` before
   anything draws it. Check the triangle count.
5. Frames, then the full verify once, then commit.

**Already decided**
- Keep the apron (D2: one accessory per member; it is mom's best tell at 20 m), drawn as one clean shape
  that follows the body. Fallback ONLY after two failed attempts: no apron, a plain dress, logged in
  `DECISIONS.md` as REVIEW (it changes D2's accessory list). Say which one shipped in `PROGRESS.md`.
- Apron colour stays `PAINT["apron"]` / theme `apron` (off-white 232, 226, 210), the same in both families.
- Mom ≤ 5,000 triangles (4,587 now); the apron panel ≤ 300.
- Mom is the only member on `figure_lp_dress`; there is no elder/younger mom. "Both families" means the
  team_a and team_b outfit colours on that one body.

**Files likely touched**
- `godot/tools/rerig_character.gd` (`_paint_apron`, the strap/plane-cut helpers)
- `autobuild/rerig_family.mjs` (the `dress` entry's args, only if a flag changes)
- `godot/art/characters/figure_lp_dress.gltf` and its `.bin` (rebaked output)
- `godot/game/art/art_theme.gd` (~517, only if the apron needs its own colour mapping)

**Done means**
- Mom rebaked, ≤ 5,000 triangles; the rerig output prints the apron's count.
- Full `node autobuild/verify.mjs` once, at the end, healthy (no sim change, so bot match and net match
  the last run).
- **Frames (ONE set, at the end):** `node autobuild/family_teams.mjs --clip=jog@0.2` (both families at
  9 m / 20 m / 40 m) and mom front and 3/4 from `node autobuild/turnaround.mjs --members=mom --clip=jog@0.2`.
  They must show a whole dress in the family colour, one clean light apron with straight edges, no green
  triangles through it, no jagged hem, no strip, no gap to the background mid-stride, in both families.
  Save under `autobuild/frames/pt11_2/`. **At most one redo.**

**Do NOT**
- Rebake the other five bodies, or change the bob, the skirt-weight easing or the body shape.
- Use a texture for the apron (figures are vertex-painted).
- Touch the carry pose (PT11-1) or game code beyond the theme colour mapping.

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
