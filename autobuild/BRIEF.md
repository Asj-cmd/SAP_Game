# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-23: the top PROGRESS entry is PT23-2 (not a PT24 task), so no REDO step.
Briefed PT24-1, PT24-2, PT24-3. -->

## PT24-3 — Re-texture every model

**Approach**
1. **Before frames first** (at the very start, before any change): the 16 PT18-8 room views
   (`room_a_*`, `room_b_*` in `autobuild/views.json`), the back gardens (`ext_gravel_a`, `ext_b_north`)
   and the street (`ext_street_south`), with `--capture-stats` so the draw counts print. Use a scratch
   script in `autobuild/logs/` like `shoot_pt22_8.mjs`. Save as `before_<view>.png`.
2. List every model: the theme's `furniture_models`, the props baked into `content/levels/house.tres`,
   what `exterior_builder.gd`, `end_set.gd` and the menu backdrop load; then the code-built pieces
   (`furniture_dresser.gd`, `shell_builder.gd`, `exterior_builder.gd`). Mark the ~129 `.glb` under
   `godot/art/props/` as placed or unused.
3. Write the map `godot/art/materials/model_materials.cfg` (ConfigFile): one section per model path,
   keys = surface name (or old material name) -> library material name, plus `kept` = list of
   "surface: reason" for kept own textures.
4. One helper, `ArtTheme.apply_library(root: Node, model_path: String)`, sets surface override materials
   from the map; call it wherever models are loaded (beside the existing `dress`, which keeps working for
   anything unmapped). Do not edit any `.glb`.
5. Kept textures (books, screens, pictures, labels): grade a copy (`<name>_graded.png` beside the original:
   lifted shadows, grime removed, palette tint) and point the material at the copy.
6. Placed models first, room by room; Kenney pieces on PLAYTEST's "Still low-poly" list get library
   materials too; unused models last (map them only if cheap).
7. Print the PROGRESS.md table from the cfg with a scratch node script, so the two never disagree.
8. After frames from the same spots, judge, up to two redo rounds, verify once, commit. If not
   finished, commit what is done as `PT24-3 (part)`, leave `[~]` with a note of which models remain.

**Already decided**
- The cfg is the source of truth and the machine-readable whitelist for PT24-4; the PROGRESS.md table is
  printed from it in a fixed form: `| model path | surface -> material | kept textures (why) |`. Log this
  in DECISIONS.md (PT24-4 reads the cfg, not the markdown).
- Kenney atlas-UV models use the library's triplanar variant in local (object) space, not world space,
  so a moving piece (doors, drawers) does not swim; static big pieces may use `_world`.
- A model with several surfaces may map each to a different library material; at most 2 materials per
  prop where the shape allows (LOOK L7). Merge surfaces that end up on the same material only if the
  existing merge path (`mesh_merge.gd`) already does it; no new merging system.
- Family items keep family colours; figures and cash untouched.
- Log as REVIEW: any model whose look changed noticeably (e.g. a sofa from patterned to grey fabric).

**Files likely touched**
- `godot/art/materials/model_materials.cfg` (new), `godot/game/art/art_theme.gd`
- `godot/game/art/furniture_dresser.gd`, `godot/game/art/exterior_builder.gd`, `godot/game/art/shell_builder.gd`,
  `godot/game/match/end_set.gd`, `godot/game/match/menu_flow.gd` (only where models load)
- `godot/art/props/**/<texture>_graded.png` (new copies), `godot/art/theme/default_theme.tres`
- `PROGRESS.md`, `DECISIONS.md`, `godot/PLAYTEST.md` ("Still low-poly"), `ASSETS.md` if a graded copy needs a note

**Done means**
- Every placed model appears in the cfg (mapped or kept with a reason); unused ones listed as unused.
- Dressing draw calls per room do not rise (compare the `--capture-stats` counts before/after; STYLE
  limit 60), texture memory under 256 MB, verify's render-counter views inside budget.
- All suites at their counts; full `node autobuild/verify.mjs` once at the end, healthy.
- **Capture set (one, plus the before set from step 1):** after frames from the same spots: every room in
  both houses (`room_a_*`, `room_b_*`, the same spot mirrored), the back gardens (`ext_gravel_a`,
  `ext_b_north`) and the street (`ext_street_south`). Each must show furniture in library materials that
  match the floors and walls in grain and palette, no leftover pack colours or stylised textures, kept
  textures without baked shadows or grime, no stretched UVs or black/missing materials. At most two redo
  rounds. Final pictures (before and after) in `autobuild/slice/pt24/PT24-3/`, each path in PROGRESS.md.

**Do NOT**
- Edit or re-export `.glb` files, or overwrite any original texture.
- Touch collision, blockers, `build_house.gd` placements, zones or `content/` numbers; no re-bake.
- Re-decimate or swap models for new downloads (out of scope; decimation breaks models).
- Build the style gate's checks (PT24-4) or touch lighting/tonemap (PT24-5).
- Tick the task early: leave it `[~]` with a remaining list if not every placed model is done.
- New test files, bot work, sweeps.
