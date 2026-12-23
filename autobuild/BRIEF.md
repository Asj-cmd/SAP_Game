# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-23: the top PROGRESS entry is PT23-2 (not a PT24 task), so no REDO step.
Briefed PT24-1, PT24-2, PT24-3. -->

## PT24-1 — Look Bible

**Approach**
1. Read `STYLE.md` §3.3 (palette, saturation rule) and "Budgets (P1-1)", and the family colours in
   `godot/art/theme/default_theme.tres` (`family_palettes`, `family_roof_colours`).
2. Write `LOOK.md` at the repository root, one page, rules numbered `L1`..`L8` (PT24-4 cites them by
   number). Each rule: one sentence of intent, then the testable figure.
3. Add the two links in `STYLE.md`: a line at the top of "## 3. The house" and one at the
   top of "## Budgets (P1-1)": "3D assets follow `LOOK.md`; where they disagree, LOOK.md wins for 3D assets."
4. Make the swatch sheet with a scratch node script in `autobuild/logs/` (gitignored; Node's `zlib` writes
   a PNG, as `make_icon.mjs`/`png_squeeze.mjs` already do): one 160x160 block per palette colour, in
   LOOK.md's table order, family colours last behind a 16 px gap. No text in the image; name the blocks
   in order in PROGRESS.md.
5. Open the sheet with Read, describe it in PROGRESS.md, run the full verify once, commit.

**Already decided**
- Rules: L1 believable not photoreal (real proportions, simplified detail); L2 one wear level, lived-in but
  tidy, no grime/stains/rust on textures; L3 soft edges: a bevel or rounded corner of at least 0.5 cm
  (0.5 units) on any corner a player can see, or smooth shading across it; L4 palette (below); L5 density:
  props 512 px/m, allowed 256-768; big surfaces 256 px/m, allowed 128-384; big = walls, floors, ceilings,
  worktops, fences, paving, roofs, lawn, garden soil; L6 no lighting, AO or shadow painted into textures;
  L7 triangle and material budgets copied from STYLE "Budgets" (prop 2k typical, 6k hero, at most 2
  materials; cash 500; figures 6k); L8 not floating: rests within 0.5 cm of what it stands on or hangs from.
  L2 and L6 are judged by eye (say so: PT24-4 does not test them).
- Saturation: HSL saturation at most 0.35 for every palette colour except the family colours and cash
  (this is STYLE's "about 35 per cent", made exact).
- Palette (sRGB hex; check each against the 0.35 rule and nudge it if over, noting the change):
  warm white `#E6DFD2`, wall paint `#DBD4C4` (STYLE's wall), oak `#8C6645` (STYLE's oak floor), light
  oak `#B08F6A`, walnut `#5C4232`, charcoal `#3A3A3C`, brushed steel `#9A9C9E` (metallic), sage `#A3AD9A`
  (a grey sage, clearly paler and greyer than family A's green), and accents dusty blue `#8494A2`, ochre
  `#B49F78`, dusty rose `#B39A94`, slate `#5E6670`. Family colours listed with their theme values,
  marked "family items only".
- Precedence: LOOK.md wins for 3D assets (materials, density, edges, budgets); STYLE.md keeps the
  figures, motion, lighting, thresholds and UI. STYLE §3.3's "2 texels per unit" is replaced by L5 for
  3D assets: say so in the STYLE link line.
- Log in DECISIONS.md as REVIEW: the palette hex values and the density figures.

**Files likely touched**
- `LOOK.md` (new), `STYLE.md`, `DECISIONS.md`, `PROGRESS.md`
- `autobuild/slice/pt24/PT24-1/palette_swatches.png` (new), `autobuild/logs/swatches_pt24_1.mjs` (new, scratch)

**Done means**
- LOOK.md fits on one page (about 60 lines), every rule numbered and with a figure where testable.
- Both STYLE.md links present. Full `node autobuild/verify.mjs` once at the end, healthy.
- **Capture set (one):** the swatch sheet only. It must show every palette colour as a flat block, in
  table order, family colours set apart at the end; colours visibly one family (no colour jumps out
  except the family ones). At most two redo rounds. Final picture:
  `autobuild/slice/pt24/PT24-1/palette_swatches.png`, path listed in PROGRESS.md.

**Do NOT**
- Write game code, change materials or the theme (PT24-2 does that).
- Shoot game frames or sweeps; the sheet is made from hex values.
- Copy a palette or rule set from another game's art bible.
- Change the family colours or the cash green.

## PT24-2 — Material library

**Approach**
1. Inventory: list what `default_theme.tres` (28 ext_resources), `exterior_builder.gd` (tiled materials
   near line 1033-1070) and `shell_builder.gd` already use, and the textures in `godot/art/textures/`.
2. Map each of the 20 library materials to an existing texture first (table below). Fetch only what is
   missing, at most 3 new textures, with `node autobuild/fetch_polyhaven.mjs <slug> --res=1k` (or ambientCG
   by hand); each gets an ASSETS.md row and a CREDITS.md line (and the byte-identical copy in
   `godot/content/credits.md`). If a slug fails twice, make that material untextured and move on.
3. Write one StandardMaterial3D `.tres` per material in `godot/art/materials/`, grade by albedo colour
   toward LOOK.md's palette (never overwrite a source image).
4. Write the registry `godot/game/art/material_library.gd` (`class_name MaterialLibrary`): a const table
   name -> {path, kind (`big`/`prop`), texels_per_m} and `static func material(name) -> StandardMaterial3D`.
   New class_name: run headless `--import` (node spawnSync), commit the `.uid`, restore `project.godot`
   if the import added MCP autoloads (see memory notes).
5. Point the users at the library: theme surface materials in `default_theme.tres` become ext_resource
   references to the library files; `exterior_builder.gd` and `shell_builder.gd` take theirs from
   `MaterialLibrary`. Models are PT24-3.
6. Add the sample-board capture (below), shoot the set, judge, redo at most twice, verify once, commit.

**Already decided**
- Names and sources (reuse first): `light_oak` (oak_veneer_01 or laminate_floor_02, whichever reads
  cleaner), `walnut` (oak_veneer_01 graded darker), `charcoal_paint` (untextured, rough 0.6), `white_paint`
  (untextured, rough 0.85), `plaster` (painted_plaster_wall), `brick` (brick_wall_001), `pale_stone_tile`
  (floor_tiles_06 or interior_tiles), `white_stone_worktop` (granite_004a graded pale), `brushed_steel`
  (untextured, metallic 0.9, rough 0.35), `chrome` (metallic 1, rough 0.12), `black_metal` (metallic 0.6,
  rough 0.45), `grey_fabric` (rough_linen), `green_fabric` (poly_wool_herringbone tinted the LOOK sage),
  `leather` (untextured walnut-brown, rough 0.5, or one fetched leather), `ceramic` (untextured warm white,
  rough 0.2), `glass` (alpha, rough 0.05), `rubber` (untextured charcoal, rough 0.9), `grass` (the theme's
  current lawn texture), `soil` (fetch one if the theme has no garden-bed texture), `paving`
  (concrete_pavement). Keep `kitchen_tile` as an extra if the splashback needs it.
- Big surfaces get a world-triplanar variant `<name>_world.tres` (`uv1_triplanar` + `uv1_world_triplanar`).
  Scale for 1 unit = 1 cm: a 1k texture at 256 px/m tiles every 4 m, so `uv1_scale` = 1/400 = 0.0025 on
  all three axes; at 512 px/m (prop variant, if triplanar) 0.005. The registry lists both variants.
- Prop variants are UV-mapped at prop density; PT24-3 decides per model whether to use them or triplanar.
- Family-coloured pieces (front door, roof albedo, fascia, family vault dressing), the figures, the cash
  and the vertex-coloured dressing materials (`dressing_paint`, `dressing_cloth`) stay as they are.
- Imports: 1k, mipmaps on, VRAM compressed as the existing texture `.import` files (new `.import` files
  start uncompressed: copy the settings).
- Sample board: a debug flag `--capture-materials` in `godot/game/debug/capture_posing.gd` lays out, on a
  clear patch of lawn (exterior ground y = 300; check the patch in the first frame), one 40-unit sphere and
  one 100x100 tile per library material in a 5x4 grid, same light, fixed camera; presentation only.
- Log in DECISIONS.md: the registry form and the triplanar scales; REVIEW: the walnut/worktop grading and
  any material made untextured.

**Files likely touched**
- `godot/art/materials/*.tres` (new folder), `godot/game/art/material_library.gd` (+ `.uid`, new)
- `godot/art/theme/default_theme.tres`, `godot/game/art/exterior_builder.gd`, `godot/game/art/shell_builder.gd`
- `godot/game/art/art_theme.gd` (only if the theme needs a field for library refs)
- `godot/game/debug/capture_posing.gd`
- `godot/art/textures/<new>/` (at most 3), `ASSETS.md`, `CREDITS.md`, `godot/content/credits.md`
- `DECISIONS.md`, `PROGRESS.md`

**Done means**
- 20 library materials exist and load; every surface the theme, `exterior_builder.gd` and `shell_builder.gd`
  draw comes from the registry (grep shows no new inline StandardMaterial3D for those surfaces).
- All suites at their counts (`autobuild/test_baseline.json`); texture memory well under 256 MB and the
  three render-counter views inside `render_budget.json` (verify prints both).
- Full `node autobuild/verify.mjs` once at the end, healthy.
- **Capture set (one):** (1) the sample board from `--capture-materials`: each material readable on its
  sphere and its tile, no two library materials confusable, nothing over-saturated, grain sizes similar;
  (2) the kitchen, both houses, from PT18-8's spot (`room_a_gf_kitchen`, `room_b_gf_kitchen` in
  `autobuild/views.json`): floor, walls and worktops show the library grain at a believable size, no
  stretched or swimming texture, no tile seams; (3) the street, `ext_street_south` and `ext_street_along`:
  paving, brick and lawn at one grain size, no visible 4 m repeat pattern. At most two redo rounds. Final
  pictures in `autobuild/slice/pt24/PT24-2/`, each path listed in PROGRESS.md.

**Do NOT**
- Re-texture the imported models (PT24-3) or build the style gate (PT24-4).
- Touch collision, `build_house.gd` blockers, zones or anything in `content/` numbers; no re-bake needed.
- Change lighting or tonemap (PT24-5).
- Delete or overwrite any existing texture or material file; out-of-use files stay.
- Fetch textures beyond the 3, or at 2k/4k.
- Add new test files; bot or balance work; sweeps.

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
