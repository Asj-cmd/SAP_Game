# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-23 (2): the top PROGRESS entry is PT24-3, so its after frames were judged
(kitchen A, study A, jail A, back hall A, bedroom B, street). REDO items are at the top of PT24-4,
the first open task. Only two tasks are open in PLAN.md: PT24-4 and PT24-5. -->

## PT24-4 — Style gate

REDO (from PT24-3):
REDO: The walnut dining chairs in `after_room_a_gf_kitchen.png` still read plum/mauve (a purple-brown), not LOOK L4's walnut `#5C4232`. Warm the walnut tint further (less blue: blue clearly below green, green below red) in `MaterialLibrary.SPECS`, rewrite `walnut.tres` with `make_material_library`, and check the chairs in the after shot of this task's capture set.
REDO: The code-drawn rugs are far over L4's 0.35 saturation: the back hall's crimson runner, bedroom B's red-orange rug with a yellow stripe, study A's green mat with a bright blue stripe. Recolour `FurnitureDresser.RUGS` to L4 palette colours (ochre, dusty rose, sage, dusty blue, with walnut/warm-white borders), keeping the cash green the most saturated small object in each room.
REDO: Jail A's floor is dark grey with streaky dark scuff marks (L2: no grime or dirt). Find the jail floor's material (theme surface in `default_theme.tres` or `shell_builder.gd`) and swap it to a clean library material (for example `charcoal_paint` world-triplanar or a graded copy with the streaks lifted), at L5 big-surface density.

**Approach**
1. Do the three REDO items first (they are small and visible in this task's capture set).
2. Read `LOOK.md` (L3, L5, L7, L8 have figures; L2, L4, L6 are by eye, but add an L4 saturation check, it is cheap), `godot/game/art/material_library.gd` (`names()`, `kind()`, `texels_per_m()`), `godot/art/materials/model_materials.cfg` (the whitelist), and how `godot/tools/clip_audit.gd` builds a match world and walks its meshes.
3. Write the pure predicates in a new `godot/tools/style_predicates.gd` (or beside the existing ones in `audit_predicates.gd`, whichever keeps that file readable): density in px/m from texture size and UV-area/world-area ratio (triplanar: from `uv1_scale`), library-or-whitelisted, triangle budget by kind, hard-edge share for a mesh, floating gap from a down ray, saturation of an albedo.
4. Write the tool `godot/tools/style_gate.gd` (new): build the 3v3 match world (both houses, garden, street; pass `level.surface` to avoid rebuilds) and the menu backdrop, walk every `MeshInstance3D`/`MultiMeshInstance3D`, apply the predicates, print one line per problem: `STYLE: <rule> <node name> <model path or builder> <measured> (limit <x>)`, and a last line `STYLE: <n> problems`. Exit code non-zero when n > 0. Quit on error (memory: a tool script error hangs run_tool).
5. Wire it into `autobuild/verify.mjs` as its own `== Style gate ==` section beside Render counters, failing on any problem line; it must finish well under verify's 180 s suite cap.
6. Run the tool alone (`node autobuild/run_tool.mjs style_gate`), read every problem, and fix: bevel/soft-edge code-built boxes, swap materials to the library, cut or swap over-budget meshes, drop floating pieces to their surface. Where a rule cannot apply, whitelist in `model_materials.cfg` with a reason (and regenerate the PROGRESS table with `node autobuild/model_materials_table.mjs`).
7. One small test suite for the pure predicates (the plan asks for it). Then the capture set, docs, verify once, commit.

**Already decided**
- Scope of L3 (soft edges): props, furniture, dressing, exterior props and the ending set. The house shell (walls, floors, ceilings, stairs, skirting), fences, paving, lawn and the hedges are exempt: they are big surfaces, and their corners are room junctions. Log as REVIEW.
- L3 test: a `BoxMesh` (or any code-built box with 8 corner vertices / split normals on every 90° edge) fails outright. An imported mesh fails when **more than 50%** of its edges longer than 2 units are hard (dihedral ≥ 60° with split normals). Print the share for every model on the first run; if the distribution shows 50% is plainly wrong, move it once and log the figure as REVIEW. Code-built boxes get a new small bevelled-box helper (`godot/game/art/soft_box.gd`, new, `class_name SoftBox`, chamfer ≥ 0.5 units, run headless `--import` once for the class name and commit the `.uid`).
- L5: textured surfaces only; untextured pass. Kept (whitelisted) textures are still density-checked; kept atlases that fail get a whitelist reason "atlas", not a remodel.
- L7: hero = names in the cfg's `hero` plus the safe/vault, jail pen and jail door. Kenney ending pieces count as props.
- L8: within 0.5 units, ray down to the collision/visual surface below; hanging pieces (pictures, clocks, lamps, curtains, shelves, sconces, mirror, ceiling lights) are checked against the wall behind or the ceiling above, by a list in the tool. Floor-standing carried cash bundles and figures are skipped (they move).
- L4 check: HSL saturation of the material albedo (flat colour, or the mean of the graded texture) ≤ 0.35, except family items (`family_colours`/`family_palettes` users) and the cash. This catches the rugs (REDO).
- Problem lines are the only failure; there is no "allowed count". Whitelisting is by the cfg only, never by a list inside the tool.
- Log in DECISIONS.md: the L3 scope and share (REVIEW), the hanging list, anything whitelisted with its reason.

**Files likely touched**
- `godot/tools/style_gate.gd` (new), `godot/tools/style_predicates.gd` (new) or `godot/tools/audit_predicates.gd`
- `godot/tests/style_predicates_test.gd` (new, predicates only)
- `godot/game/art/soft_box.gd` (new) and its users: `godot/game/art/furniture_dresser.gd`, `godot/game/match/end_set.gd`, `godot/game/match/match_render.gd` (they hold the 9 `BoxMesh.new()` calls)
- `godot/game/art/material_library.gd`, `godot/art/materials/walnut.tres`, `godot/art/materials/model_materials.cfg`
- `godot/art/theme/default_theme.tres` / `godot/game/art/shell_builder.gd` (jail floor)
- `autobuild/verify.mjs`, `autobuild/model_materials_table.mjs` (run only)
- `PROGRESS.md`, `DECISIONS.md`, `PLAN.md` (tick)

**Done means**
- `node autobuild/run_tool.mjs style_gate` prints `STYLE: 0 problems` over the 3v3 match world and the menu backdrop, and the verify section passes.
- The new predicate suite passes and is pinned in the baseline; every other suite at its count.
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: healthy. Symmetry 191/191 (fixes must be mirrored in both houses). Bot match: the art fixes must not change the sim (3v3 team_b, 43 captures, 401 s, stall 30 as in PT24-3); if it changes, a fix touched collision: undo it. Tick budget at its limits (memory note: rerun once if the sim is identical). Render counters must not rise.
- **Capture set (one, at the end):** the "before" pictures are PT24-3's `after_*.png` in `autobuild/slice/pt24/PT24-3/` (do not reshoot them). Shoot "after" with the same scratch shooter (`autobuild/logs/shoot_pt24_3.mjs`, same views) for every view that shows an asset the gate made you change, at least `room_a_gf_kitchen` (chairs), `room_a_gf_backhall`, `room_a_up_study`, `room_b_up_bedroom` (rugs), `room_a_gf_jail`, `room_b_gf_jail` (floor), plus one close shot for any changed asset not visible in those views. Each must show: walnut chairs warm brown (no purple), rugs in muted palette colours, a clean jail floor with no streaks, bevelled corners where boxes were changed, nothing floating, no black or stretched material. At most **two redo rounds**. Save the final pictures as `after_<view>.png` in `autobuild/slice/pt24/PT24-4/` and say in PROGRESS.md what each shows.

**Do NOT**
- Touch collision, the sim, the baked `house.tres` blockers or bot code from these art fixes (a bevel is a visual mesh change only). If a fix needs a rebake, run `build_house` then `bake_blockout_headless` and confirm the bot match is unchanged.
- Edit `.glb` files, or remodel/split atlases; whitelist instead.
- Add a "max problems" allowance, sweeps, FPS runs or extra probes; no extra test files beyond the one predicate suite.
- Run the whole clip audit (it is ~12 min, three runs); the gate is a separate fast tool.
- Start on the colour grade (PT24-5).

## PT24-5 — One colour grade

**Approach**
1. Take the "before" pictures first (see Done means), and the before FPS on Low.
2. Find every place an `Environment` is made: today only `WorldBackdrop` (`godot/game/match/world_backdrop.gd` about line 155, values from `ArtTheme` about line 302); the menu reuses it through `WorldBackdrop.apply_mood` (`menu_flow.gd` about line 372). Confirm the ending (`end_set.gd`, `end_flow.gd`) has no Environment of its own (a quick grep found none) and so inherits the match's; the front page (`front_page.gd`) is 2D UI.
3. Put the grade in one place: the theme's tonemap fields plus new adjustment fields in `ArtTheme`, applied by one static function (for example `WorldBackdrop.apply_grade(env, theme)`) that every Environment goes through, the mood overrides included.
4. Test each setting alone on this renderer before relying on it: tonemap mode, white point, exposure, then `adjustment_enabled` with brightness/contrast/saturation. A setting that does not change the frame on Compatibility is dropped (frame_diff.gd on two frames, memory note).
5. Tune indoor and outdoor light energies only as far as needed for both to sit under the one grade; list every value that moved.
6. UI: bring `UiTheme` colours toward LOOK.md's palette (warm white, charcoal, ochre, dusty blue, sage), keeping text contrast (≥ 4.5:1 for body text) and the family colours as they are.
7. After pictures and after FPS, docs, verify once, commit.

**Already decided**
- Tonemap: **Filmic**, white point **6.0**; exposure tuned so the kitchen wall's mean brightness in the frame stays within ±5% of today's. If Filmic flattens the whites badly on this GPU, AgX if available on 4.7 Compatibility, else stay Linear and use adjustments only. Log the choice as REVIEW.
- Adjustments if they work on Compatibility: contrast **1.05**, saturation **0.95**, brightness 1.0. No colour-correction texture unless the two above are not enough (it costs a texture lookup; check FPS).
- One grade for match, menu and ending. The menu's mood may change sky/fog/light, never the grade values.
- No glow, SSAO, SSR, or anything not on the Low preset; Low must cost the same.
- FPS rule: per view, Low median frame ms after ≤ before + 0.3 ms (the run-to-run spread in PT22-9's table). Same tool and settings as PT22-9: `node autobuild/render_stats.mjs --args="--quality=low"`, windowed, 3v3 default, its 120 timed frames, views `approach_from_south`, `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_b_gf_kitchen`, `ext_street_along`. Report both numbers per view.
- Log in DECISIONS.md: the tonemap/exposure/white/adjustment values, any light energies moved, the UI colour changes (REVIEW).

**Files likely touched**
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`
- `godot/game/match/world_backdrop.gd`, `godot/game/match/menu_flow.gd`
- `godot/game/match/end_set.gd` / `godot/game/match/end_flow.gd` (only if they light their own set)
- `godot/game/match/ui_theme.gd`, `godot/game/match/front_page.gd` (its `BACKDROP` colour)
- `PROGRESS.md`, `DECISIONS.md`, `PLAN.md` (tick)

**Done means**
- One function sets the grade; grep shows no other place assigning `tonemap_*` or `adjustment_*`.
- FPS on Low as above: no view slower than before + 0.3 ms; both numbers in PROGRESS.md.
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: healthy; the sim is untouched, so the bot match matches PT24-4's numbers; render counters do not rise; the style gate still at 0.
- **Capture set (one, before and after):** before (taken first, before any change) and after, from the same spots: front hall, kitchen, bedroom, study (house A, PT18-8's `room_a_gf_fronthall`, `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_a_up_study`), garden (`ext_gravel_a`), street (`ext_street_south`), the menu (`--capture-screen` of the main menu), and the ending's front page (`--capture-screen=results` route, memory note "ending capture checks"). Each after must show: walls and ceilings keep their warm-white/wall-paint look (no grey or yellow cast), whites not blown, darks not crushed (charcoal units still show their handles), the outdoor sky and lawn not oversaturated against the rooms, the menu's UI colours sitting with the 3D behind it, text readable. At most **two redo rounds**. Save as `before_<view>.png` / `after_<view>.png` in `autobuild/slice/pt24/PT24-5/` and say in PROGRESS.md what each shows.

**Do NOT**
- Re-texture or re-grade materials or textures (that was PT24-2/3/4); this task is the camera grade, light energies and UI colours only.
- Add post effects the Low preset does not have, or a per-room grade.
- Change family colours, the cash green, or HUD layout/sizes.
- Run sweeps, extra probes or new tests; no bot or sim work.
