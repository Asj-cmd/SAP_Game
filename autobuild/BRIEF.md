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

## PT22-7 — Real outside doors that open as you come

**Approach**
1. Read `door_swinger.gd` `_build` (about line 217) and `_slider` (about line 635 on). Today every
   doorway of kind `outer` or `window` gets a sliding glass door (line 233). The outer doorways are in
   `godot/tools/build_house.gd` (about lines 1033-1130): G4 is the kitchen side door (east wall,
   `FAR_MID`), G5 is the Back Hall back door (north wall, `NEAR_MID`, which equals `BACK_DOOR_X`), and
   U5 is Landing B's door onto the outside back staircase (also `BACK_DOOR_X`, upper floor).
2. Measure first. Use a scratch print, or extend the PT22-6 `gaps` style section in
   `godot/tools/clip_audit.gd` (see step 6). For every slider, record which doorway it is, where each
   panel parks, and what that strip overlaps: a stair flight (`_stairs`/`_back_stair` boxes, `STAIR_A_*`,
   `STAIR_B_*`), a furniture blocker, another opening, or a window. Write the list in `PROGRESS.md`.
3. Make a half-glazed hinged leaf. First look for a CC0 model (Poly Haven, then Kenney; `node
   autobuild/fetch_polyhaven.mjs`, `autobuild/import_asset.mjs`). If none fits in about 20 minutes,
   use the interior leaf (`LEAF_MODEL`, `door_interior_a.glb`): keep its triangles below a cut height,
   replace the upper part with a glass quad, and frame the glass with thin rails and stiles in the
   leaf's material. Use the same LOD reduction (`ModelLod.reduced`, `LEAF_TRIS`) and the `_mirror_z`
   copy for the second side. Reuse `SLIDE_GLASS_SHADER` (the `_glass` material) for the pane.
4. In `_build`, send G4 and G5 to the hinged path: one leaf per doorway (not a pair), swinging INTO the
   room on `doorway_rest_face`, with `doorway_swing_clear`, `INSIDE_RANGE`, the same reach and spring,
   and stops like the inside doors (`_stops`). Pick them out by kind `outer` on the ground floor
   (`opening.position.y` at GROUND). Do not add a new doorway kind to the level data: that needs a
   rebake and touches the sim's level.
5. Sliders stay only where both panels park on clear wall. Drop to "frame only" (`_bare`) or no slider
   at every doorway where a panel would cross a stair, furniture or another opening. The panel over the
   staircase is to be removed.
6. Add an audit check `panels` to `clip_audit.gd`/`clip_audit.mjs`: each slider panel's parked box
   against stair flights, blockers and other openings. It must end at zero, and PT22-9 reruns it.
   Rerun `--only=doors,gaps,panels` and extend `gaps` to the new hinged leaves (0.5 cm rule).
7. Light patch: PT21-6's door-driven patch (`room_shading.gd` and `game_main.gd`; grep `PT21-6`) must
   follow the hinged leaf's opening amount as it does for the inside doors. Check it is wired to the new
   doors.
8. Check the guest: the doors are built from level data on both machines. Confirm the same
   `doors: ...` print lines in a host and a guest run (`run_game.mjs` host+guest pattern) or by reading
   that nothing in the path is host-only.

**Already decided**
- The doors are hinged and single-leaf at G4 and G5 only. Landing B's upper door U5 keeps whatever
  `_slider` gives it, provided its panels are clear (the brief's reading: the user named "the back door and
  the kitchen side door", which are the two ground-floor ones). Log as REVIEW.
- No collision and no blocker. The opening is always passable and the sim is untouched. The leaf swings
  into the room; never out to the yard.
- The hinge goes on the side whose swing area is clear (`doorway_swing_clear`). If both are clear, hinge
  it on the side nearer a room corner. Log as REVIEW.
- Glass: the existing slide-glass shader, upper ~55 % of the leaf glazed, a single pane (no leading or
  bars). Log as REVIEW.
- Open on approach within the inside doors' reach (~1.5 m), then close after them: same `Door` class and
  springs.

**Files likely touched**
`godot/game/art/door_swinger.gd`, `godot/tools/clip_audit.gd`, `autobuild/clip_audit.mjs`, maybe
`godot/game/art/room_shading.gd` / `godot/game/match/game_main.gd` (light patch wiring),
`godot/tools/build_house.gd` (comments only, e.g. line 781-784 about the side door's panels; only move a
hung piece if a new leaf's swing hits it, then run `bake_blockout_headless`), `DECISIONS.md`,
`PROGRESS.md`. A new model under `godot/art/props/...` (new) plus `ASSETS.md`/`CREDITS.md` if one is
imported.

**Done means**
- `node autobuild/clip_audit.mjs --only=doors,gaps,panels` (plus `swing`, if that is a separate section)
  reports total=0.
- The `doors:` print lines show 2 more hinged doors per house, and how many sliders, stacked and frame
  only are left. Write the numbers in `PROGRESS.md`, with why each remaining slider has clear wall for
  both panels.
- The full `node autobuild/verify.mjs` runs ONCE at the end, just before committing. Symmetry, suites
  at their counts, render: cam_railing_backed must stay under 280,000 triangles (it is at 278,808 now;
  watch the new leaf's triangles).
- **Pictures** (one set at the end, 1600x900 High clean, pattern `autobuild/logs/shoot_pt22_6.mjs`; B
  from the mirrored spot, `capture-world-coords` memory). For G5 and G4 in both houses: shut, half open
  (`--door-slow=` or a stand-in at the reach edge) and open, each from inside and outside. Plus every room
  where a slider was removed or kept (Front Hall G2, Back Hall G6, Landing B U5, the study window U4, and
  any other). Each must show: the leaf inside the casing with glass in its upper part and the yard
  visible through it, the leaf swung into the room clear of furniture, no panel over a stair, and the
  light patch following the leaf. At most two redo rounds. Final pictures go in
  `autobuild/slice/pt22/PT22-7/`, every path listed in `PROGRESS.md`.

**Do NOT**
- Add collision, blockers or a new doorway kind, or rebake the level for the doors. Do not touch
  `sim/`.
- Make the outside doors swing out to the yard, or make them double.
- Rework the inside or front doors' PT22-6 fit constants.
- Do bot-balance work, sweeps or write new test files (presentation is not tested).

## PT22-8 — Kitchen colour pass

**Approach**
1. Find where each kitchen colour comes from. The units are built in code, not from a glb:
   `godot/game/art/furniture_dresser.gd` (about lines 1200-1290) builds the fronts, tops, handles and
   plinths. It takes the theme materials `kitchen_door`, `worktop`, `steel` and `kitchen_plinth` from
   `theme.by_source_name`; `default_theme.tres` has `prop_kitchen_door`/`prop_kitchen_plinth` at about
   line 420, mapped at about line 670. So recolour the kitchen in `default_theme.tres` (data, not code).
   Grep how the island (`kitchen_drawers` at `build_house.gd` line 600) gets its top. Then give its
   seating end an oak top: a second top box on the half toward the table, in the theme's oak/wood
   material.
2. Floor: `floor_tile` (`default_theme.tres` line 245, used for `&"kitchen"` at line 691). Make a pale
   grey large-format tile (about 60x60 cm tiles, thin light-grey grout) with a tool that writes PNGs
   (pattern: `godot/tools/make_foliage.gd`), or a CC0 ambientCG/Poly Haven texture. Normal map at
   most 1024, mipmapped. Mind the "new texture .import starts uncompressed" memory and restore
   `project.godot` after `--import`.
3. Fridge `res://art/props/sketchfab/fridge.glb`: a brushed stainless material (metallic about 0.8,
   roughness about 0.35, pale grey albedo, a faint brushed normal) with a darker handle. Apply it in the
   theme or where the fridge is placed.
4. Walls: the kitchen's wall finish warm white. Check how a room kind picks its wall colour
   (`wall_colour` line 683, `art_theme.gd` room-kind lookups at about line 117 and line 472). If there is
   no per-kind wall, add a per-kind wall colour entry as data.
5. Rugs: the kitchen rugs are `rug/1` (runner by the sink) and `rug/2` (centre) in `build_house.gd`
   lines 788 and 792. Point them at a neutral oatmeal/pale weave (a theme rug entry). Do not change the
   vault rugs.
6. Table: fetch `wooden_table_02` (`node autobuild/fetch_polyhaven.mjs wooden_table_02 --res=1k`,
   then `autobuild/import_asset.mjs` into `res://art/props/polyhaven/`). Point `&"dining_table"`
   (`default_theme.tres` line 720, its height at 773) at it. The box `Rect2(1740, 1180, 200, 140)` and
   the four chairs stay. Scale it to the box's footprint without stretching: uniform scale, so it may be
   a little shorter or narrower than the box. Run `bake_blockout_headless` only if the placement data
   changed; it should not.
7. Shoot, judge, redo (at most two), commit.

**Already decided**
- Charcoal doors about `Color(0.20, 0.21, 0.22)`, roughness 0.7. The plinth a shade darker. Handles:
  the existing `steel`, brushed (roughness 0.35, metallic 0.9).
- Worktop: white stone, about `Color(0.92, 0.91, 0.89)`, roughness 0.35, faint veining if a texture
  exists, else plain. The island the same, with an oak top on its seating end (the half facing the
  table).
- Floor tile pale grey about `Color(0.78, 0.78, 0.77)`, about 60 cm tiles, grout a little darker. The
  kitchen only: other rooms using `floor_tile` (check `floor_by_kind`) keep theirs, so make a new
  sub-resource `floor_tile_kitchen` if `floor_tile` is shared.
- Walls warm white about `Color(0.93, 0.90, 0.84)`. Rugs oatmeal about `Color(0.78, 0.73, 0.64)`.
- Table: `wooden_table_02` (in the cached list); `round_wooden_table_01` only if 02 will not fit the
  200x140 box. Log the colour scheme and table choice in `DECISIONS.md` as REVIEW.
- One set of materials shared by both houses. Colours are linear-vs-sRGB sensitive on this GPU
  (`compat-source-color-raw` memory): judge from the frame.

**Files likely touched**
`godot/art/theme/default_theme.tres`, `godot/game/art/furniture_dresser.gd` (oak top on the island,
only if it cannot be data), `godot/game/art/art_theme.gd` (only if a per-kind wall colour is
missing), `godot/tools/build_house.gd` (rug ids only), new `godot/art/props/polyhaven/wooden_table_02.*`,
a new floor texture under `godot/art/...` (new), maybe a new `godot/tools/make_floor_tile.gd`, plus
`ASSETS.md`, `DECISIONS.md` and `PROGRESS.md`.

**Done means**
- No change to blockers, zones or the dining box. The PT20-2 duplicate rule, the PT19-3 doorway
  zones and the PT20-1 swing areas still hold: `node autobuild/clip_audit.mjs --only=props` is clean for
  the kitchen.
- The full `node autobuild/verify.mjs` runs ONCE at the end, before committing. room_b_gf_kitchen
  render must stay in budget (now 310 draws / 187,941 triangles): write the new numbers in
  `PROGRESS.md`.
- **Pictures** (one set at the end, 1600x900 High clean): both kitchens from PT18-8's camera spots
  (grep `PT18-8` in `PROGRESS.md` or `autobuild/views.json` for `room_*_kitchen`), plus one close-up of
  the island and the fridge. They must show charcoal fronts with steel bars, white tops, the oak end on
  the island, pale grey large tiles (no terracotta), a stainless fridge with a darker handle, warm white
  walls, neutral rugs, and a plain wooden table with four chairs. No cloth. At most two redo rounds.
  Final pictures go in `autobuild/slice/pt22/PT22-8/`, every path listed in `PROGRESS.md`.

**Do NOT**
- Move or resize kitchen pieces or their blockers. Do not touch collision or the sim.
- Restyle rooms other than the kitchen, or the vault rugs.
- Use a non-CC0 table, or stretch the table to fill the box.
- Do sweeps, bot work or write new test files.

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
