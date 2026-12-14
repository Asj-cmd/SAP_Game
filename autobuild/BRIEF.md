# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (2): top PROGRESS entry is PT15-6 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (3): top PROGRESS entry is PT15-9. Judged autobuild/frames/pt15_9/closeup_redo.png
and turnaround_dad.png: the bundle reads as a stack of notes with rounded corners, small uneven ledges and a
cream band; the middle and far bundles sit on the carpet with a soft shadow; dad holds it flat above his head
in all four views, band facing front/back, no hand through it. The fanned top notes are barely visible at
this distance, which is fine. No REDO. -->

<!-- Planner 2026-12-13 (4): top PROGRESS entry is PT16-1 (no frames task): no REDO step. Briefed PT16-2..4,
the first three open tasks in file order (PT16-* sit above PT15-11/12 in PLAN.md). -->
<!-- Planner 2026-12-14: top PROGRESS entry is PT16-4. Judged autobuild/frames/pt16_4/connecting.png and
unreachable.png: the backdrop yard (orange family on the path, green dad on the right, fence, van) with the logo
top left; the cream card on the right reads "CONNECTING TO THE HOST...", "Code from the host", the code large,
three dots and a full-width dark Cancel; no under-ground view, no debug text. The unreachable shot is the JOIN A
FEUD card with the code still in the box, the red two-part message over three lines, green Join and Back;
nothing clipped. No REDO. Briefed PT16-5..7. -->
<!-- Planner 2026-12-14 (2): top PROGRESS entry is PT15-12. Judged autobuild/frames/pt15_12/after/room_a_gf_kitchen,
after/room_a_gf_backhall, redo/room_a_up_landing_se, redo/room_a_up_bedroom. Kitchen: Kenney units now in a fine oak
grain, but the worktops are flat navy, the fridge / microwave / hob flat white boxes, the rug a flat sage card with a
cream border. Back hall: oak sideboard fine; the runner rug a flat red card. Landing SE: the display shelves read as
real open oak cubbies with grey baskets (good); two flat-colour rug cards; the Kenney floor plant is a few flat green
blades in a white pot. Bedroom: oak wardrobes and bed frame fine; the duvet and pillows are one flat grey, no weave
visible. Walls, carpet, floors unchanged. Shapes are still Kenney boxes (the worker said no CC0 fit; accepted), but
the flat fabric and worktop surfaces are cheap to fix: REDO items at the top of PT15-13. Briefed PT15-13..15. -->

## PT15-13 — Realistic exterior

REDO (from PT15-12):
REDO: Rugs (kitchen, back-hall runner, landing, any `rug` / `doormat`) are flat colour cards with a cream border. Give their theme fabric row a woven-textile COLOUR texture (Poly Haven / ambientCG CC0 fabric or rug texture, 512², VRAM-compressed, mipmaps), keeping today's colours as the tint and the border.
REDO: The bed's duvet and pillows read as one flat grey (the linen normal map is invisible at play distance). Give the bed fabric a visible weave in its colour texture (same CC0 fabric family as the rugs) and a slightly lighter pillow tint.
REDO: Kitchen worktops are flat navy: give the worktop row a CC0 stone/granite colour texture (dark grey-brown, not navy); the fridge / microwave / hob get a faint brushed-metal or enamel roughness variation instead of flat white. Theme rows only, no new meshes. Check all three in the PT15-13 "after" set (add `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_a_up_landing_se`).

**Approach**
1. Shoot the "before" set FIRST, before any change (see Done means): `node autobuild/verify.mjs --frames-only --views=ext_` plus `lot_overview`, saved to `autobuild/frames/pt15_13/before/`.
2. Do the three REDO items above (theme rows in `art/theme/default_theme.tres` / `ArtTheme`, textures via `autobuild/fetch_texture.mjs` or `fetch_polyhaven.mjs`). Low keeps working (normal maps already off there).
3. Ground: lawn gets low-frequency variation (a second, large-scale tint/detail texture or a noise term in the ground material: patches of drier and greener grass); road gets a CC0 asphalt texture, pavements a concrete-slab texture, gravel a real gravel texture. All world-triplanar or world-UV like PT15-12's oak.
4. Hedges (`_hedge`, `_garden_hedge`): keep the boxes and their extents; dress them with a CC0 leaf/hedge colour + normal texture (world-triplanar, ~1.5 m repeat) and a slightly irregular top edge only if it is a cheap vertex jitter on the drawn mesh.
5. Trees (`_tree`, today blob crowns): check Poly Haven's model list (`fetch_polyhaven.mjs`) for a CC0 tree that decimates to ≤ 3,000 triangles with alpha-scissor leaf cards; use 2-3 variants instanced (MultiMesh per variant), no shadow casting for the belt trees. If none survives decimation (look at it), keep the trunk + crown layout and give crowns a leaf texture with alpha-scissor cards and trunks a bark texture.
6. Cars (`STREET_CARS` / `ALL_CARS`, Kenney car kit): look for a CC0 realistic car that fits the Kenney boxes (Poly Haven first); if none, keep the shapes and dress them through theme rows: metallic paint (low roughness, one colour per car), dark tinted glass, rubber tyres, chrome trim. Same rule for street furniture (lamps, mailbox, bins, hydrant, sign).
7. Fences / railings: timber fence panels a CC0 weathered-plank texture; railings painted metal. Keep `fence_cutaway.gdshader` working on them.
8. The pool exists only in the end set (`EndSet._pool`, `end_set.gd` ~line 1475). Here: a shared water material (new `game/art/water.gdshader`: two scrolling normal maps, depth-tinted blue-green, Compatibility-safe) and a CC0 pool-tile texture on the coping; `_pool` uses them. PT15-15 reuses them; do not restage the end set.
9. render_stats on the ext_ views and the three gate views; then the after set; then verify once.

**Already decided**
- Shapes and positions of every exterior piece stay; only materials/meshes change. Collision, zones, routes and `SimWorld` untouched (exterior pieces are presentation; the blocker boxes come from the level, not from these meshes).
- Realism through shared theme materials first, per-piece models only where a CC0 model fits its box (the PT15-12 rule, DECISIONS 2026-12-14). Imports through `tools/import_asset.gd` (`--keep-textures` for pieces with their own maps), recorded in `ASSETS.md`.
- Textures 512² (1024² only for the lawn/road), VRAM-compressed, mipmaps. No new lights.
- Log as REVIEW in DECISIONS: the tree choice (model or textured cards), the car choice, the water look. Plain log: texture picks, the redo rows.
- Gate tripwires may be raised by at most what is measured + ~3 % (logged), like PT15-12; draws must stay within 1000 / triangles 300k per view.

**Files likely touched**
`godot/game/art/exterior_builder.gd`, `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`, `godot/game/match/world_backdrop.gd` (`ground`, only if the lawn material lives there), `godot/game/match/end_set.gd` (`_pool` materials only), `godot/game/art/water.gdshader` (new), `godot/art/props/polyhaven/` (new models if any), `godot/art/textures/` (new textures; check the folder PT15-12 used), `ASSETS.md`, `DECISIONS.md`, `autobuild/render_budget.json` (gate numbers only if needed), `PROGRESS.md`.

**Done means**
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: healthy; suites at their counts; symmetry 190/190; bot match identical to PT15-12's (3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s) since nothing in the sim changes; render gates pass.
- ONE capture set, before/after: `before/` and `after/` of the `ext_` views + `lot_overview` (after also `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_a_up_landing_se` for the REDO, and one end-set pool frame: `--capture-stage=end --capture-end-at=7` from a winner's seat). Each after frame must show: textured lawn with visible variation, asphalt road, textured hedges, trees that are not blobs, cars with glossy paint and dark glass, nothing floating, no z-fighting on ground layers, fence cutaway still working in `cam_fence_backed`; rugs/duvet with a visible weave, a stone worktop; the pool water not a flat colour. At most one redo of the frames that fail. Describe what each frame shows in PROGRESS.md.

**Do NOT**
- Move, resize or remove any hedge, fence, railing, gate, car or tree position; touch collision, zones, `content/` numbers or the sim.
- Re-stage the end set, its roles or camera (PT15-15's job); build lighting changes (PT15-14).
- Run sweeps, bot-balance work, or extra frame sets; write new test files.
- Use a non-CC0 or login-only source; use any paid credits.

## PT15-14 — Lighting trial

**Approach**
1. Time-boxed LightmapGI check (at most two tries, ~20 min): the house is built at runtime (`shell_builder.gd`, `FurnitureDresser`), and LightmapGI baking is an editor operation that needs a RenderingDevice renderer and UV2 on every mesh. Try once with a tiny scene (`godot/tools/`, run via `node autobuild/run_tool.mjs`) baked under `--rendering-method forward_plus` and shown under `gl_compatibility`. If it cannot bake headless here, or the result cannot be loaded into the code-built house, stop and write why in PROGRESS.md (expected outcome). Do not convert the house into a saved scene.
2. Fake AO, corners: a darker gradient strip along every floor-wall and wall-ceiling seam and down vertical wall corners: one merged mesh per house (multiply blend, unshaded, no depth write, no shadows), built from the same room boxes `shell_builder.gd` uses.
3. Fake contact shadows under furniture: a soft dark blurred quad under each furniture footprint (from `FurnitureDresser`'s placements), one MultiMesh, the same style as `ContactShadows` (`contact_shadows.gd`).
4. Window light: a faint warm unshaded (additive) floor patch inside each window, offset along the sun's direction, one merged mesh per house.
5. Rich also lowers `ambient_energy` and slightly raises the room lamps (theme values applied in `WorldBackdrop.apply_mood` / `interior_lights`), so corners read darker.
6. Setting: `PlayerSettings.lighting` ("standard" / "rich"), saved as `[video] lighting`, applied live by a static `WorldBackdrop.apply_lighting(rich)` that toggles the three meshes' visibility and the ambient/lamp numbers. Settings row "Lighting: Standard / Rich" in the Picture block; `--lighting=standard|rich` for capture runs (captures ignore the saved choice).
7. Budget: `node autobuild/render_stats.mjs --views=room_` in Standard and Rich, on High and Low. Rich adds ≤ 3 draws per view. Default = Rich only if every room view stays within the STYLE budgets on High AND Low and the kitchen seat GPU time rises < 1 ms; else default Standard.
8. Shoot the frames, stitch `autobuild/slice/lighting_compare.png` (Standard left, Rich right, one row per view) with a small node/Godot tool (reuse an existing sheet maker in `autobuild/` if one fits), verify once.

**Already decided**
- No new shadowed lights, no SSAO/GI (Compatibility has none, STYLE §4). Fake layers are presentation-only, cast nothing, are not in the sim.
- Default Standard unless step 7's numbers hold; log the default and the Rich look as REVIEW in DECISIONS, and the bake result (plain).
- Low with Rich: allowed, but the fake layers must not be drawn twice; if Low is over budget with Rich, Low forces Standard (logged).
- `player_settings_test` gets the new key's cases (missing -> default, saved values, garbage -> default, round trip) in its existing table, baseline raised. No other test changes.
- Settings must still fit 900 px high: `node autobuild/layout_check.mjs --screens=settings` (and `--show-mac-settings`): 0 off-screen / overlap.

**Files likely touched**
`godot/game/match/world_backdrop.gd`, `godot/game/art/shell_builder.gd` (seam/window data only), `godot/game/art/furniture_dresser.gd` (footprints), `godot/game/art/room_shading.gd` (new, the three fake layers), `godot/game/match/player_settings.gd`, `godot/game/match/settings_panel.gd`, `godot/content/words.cfg` (row label, if labels live there), `godot/tests/player_settings_test.gd`, `autobuild/test_baseline.json`, `autobuild/slice/lighting_compare.png` (new), `DECISIONS.md`, `PROGRESS.md`, `HOW_TO_PLAY.md` (one line on the setting).

**Done means**
- `player_settings_test` up by the new cases; layout_check 0 off-screen / overlap at all sizes; `--check-only` clean on changed scripts; headless `--import` if a new class_name is added.
- Full `node autobuild/verify.mjs` ONCE at the end: healthy, bot match identical (3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s), render gates pass.
- ONE capture set at the end: `room_a_gf_kitchen`, `room_a_gf_fronthall`, `room_a_up_bedroom`, `room_a_up_study` in Standard and in Rich (8 frames, `autobuild/frames/pt15_14/`), which also make `lighting_compare.png`. Rich must show: visibly darker room corners and floor-wall seams, a soft dark patch under the bed, wardrobes, kitchen units and table, a warm light patch under at least one window; no hard-edged dark rectangles, no strips floating off the walls, no seams through doorways; Standard identical to today. At most one redo.

**Do NOT**
- Switch the renderer, add Forward+-only features, add shadowed omni/spot lights, or move lights the game relies on.
- Restructure the house into a baked scene; spend more than the two bake tries.
- Touch furniture materials or exterior (PT15-12/13), the sim, or collision; run sweeps or extra frame sets.

## PT15-15 — Ending redo (cuts and front page)

**Approach**
1. Read `end_sequence.gd` (timeline, `scene_at`, `jingle_between`, captions), `end_set.gd` (roles, props, `_pool`, the fire/smoke ~lines 1161-1190), `end_flow.gd` (start, bundle mesh, receipt), and the DECISIONS rows PT12-2, PT13-5, PT14-3, PT14-4.
2. Timeline as a shot table: losers shot 1 (0-2.5 s), losers shot 2 (2.5-5), winners shot 1 (5-7.5), winners shot 2 (7.5-10), front page (10-13), then the receipt. `scene_at` returns the shot; `LENGTH` 13, `SPLIT` replaced by the table; `SKIP_AFTER` 3 unchanged; `jingle_between` fires at the losers' start, the winners' start (5 s) and the front page (10 s) — PT15-16 retimes, keep it one function.
3. Each shot is a hard cut with its own fixed camera (a slow push-in is fine), framed on ONE gag that reads in a still: L1 dad on his box crying into his noodle cup (close, waist up); L2 the elder child toasting one noodle on a stick over the bin fire (2v2: the mom). W1 dad lying ON the cash pile doing the money angel with mom's victory lap passing behind; W2 the kids' cash cannon by the pool spraying bundles (2v2: the mom fires it and the laps move to W1 only). Other family members may stand in frame slumping / dancing, never stealing the read.
4. Cut the roles that don't read: `sell_sofa` (and its car) and `sign_sledge` (the SOLD board may stay as set dressing on its post). Keep `skim` only if it sits in W2's background at 4v4 without hiding the cannon.
5. Money angel: the body's back/front lies on the pile's top layer (no gap > 1 cm, never below the top), checked in `match_status_test`.
6. Props: fire = an animated flipbook (Kenney Particle Pack, CC0) on camera-facing quads with additive blend plus 2-3 soft smoke billboards, or CPUParticles3D with those textures; replaces the `CylinderMesh` cones and `SphereMesh` puffs. Cash cannon: a leaf-blower-style body built from code meshes (orange plastic body, black tube, a hopper with bundles) with theme materials, ≤ 1,500 triangles, held at the hip. Pool: PT15-13's water shader and coping. Loungers / props: theme-dressed (PT15-12 oak/fabric rows) or a Poly Haven piece if one fits. Bundles: the PT15-9 bundle (`end_flow._end_bundle_mesh`).
7. Front page: at 10 s grab the viewport image (`get_viewport().get_texture().get_image()`) of the last winners' frame; a Control "newspaper": masthead (an invented paper name, e.g. "THE DAILY FEUD", in UiTheme's title font), today's date, the winners' caption as the headline, the frozen photo, a photo caption "Pictured: …" naming the winners via `FamilyLineup.seat_name`, and a small "Classifieds" box with the losers' caption. Cream newsprint panel, black type, slight tilt, fade in over 0.3 s. Remove the top-band captions over the shots.
8. "Save picture" button on the page: saves the page as PNG to `OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Cash Grab")` (`DirAccess.make_dir_recursive_absolute`), file `cash-grab-YYYY-MM-DD-HHMMSS.png`, then a line "Saved to <path>". Local only, never sent.
9. Extend `match_status_test`: shot table / `scene_at` / `jingle_between` timings, end-shot clearances for the new props and roles at 2v2, 3v3, 4v4 (2v2 has no children), money-angel contact. Baseline raised.
10. DECISIONS: new rows for the ending (REVIEW) that state which earlier PT12-2 / PT13-5 / PT14-3 / PT14-4 rows they replace; a D2 note: "PT15-15: in the end sequence only, the bin fire and smoke may be a flipbook / particles".

**Already decided**
- Shot lengths 2.5 s, front page 3 s (total 13 s); Space skips after 3 s as now, and a skip goes straight to the receipt.
- The front page auto-advances after 3 s unless the player moves the mouse or presses Save, which holds it until Space / Enter / a "Continue" button (REVIEW). Guest and host see the same shots and words; Save is per machine.
- The paper name, layout and date format: REVIEW. Words in `words.cfg` (masthead, "Pictured:", "Classifieds", "Save picture", "Saved to"); captions stay in `content/end_captions.cfg`.
- Positions stay pure functions of the scene time (PT13-5 rule); the fire flipbook may run on its own clock.
- No captions over the shots; no confetti; faces stay blank (D2).

**Files likely touched**
`godot/game/match/end_sequence.gd`, `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/front_page.gd` (new), `godot/game/match/results_panel.gd` (only if the hand-off changes), `godot/game/debug/capture_posing.gd` (a `--capture-end-at` that can land on the front page), `godot/content/words.cfg`, `godot/content/end_captions.cfg` (only if a caption group must change), `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`, `godot/art/fx/` (new, flipbook textures), `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `match_status_test` up by the new cases and green; `--check-only` clean on changed scripts; headless `--import` for any new class_name.
- Full `node autobuild/verify.mjs` ONCE at the end: healthy, bot match identical (3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s).
- ONE capture set at the end (3v3, `--capture-stage=end`, `autobuild/frames/pt15_15/`): `--capture-end-view=lose` at 1.2 s and 3.7 s (L1, L2), `--capture-end-view=win` at 6.2 s and 8.7 s (W1, W2), and the front page at 11.5 s. Each must show: L1 dad's hands on his blank face with the cup, read in a still; L2 a noodle on a stick over a flickering textured fire with smoke, no cones or spheres; W1 dad lying flat ON the pile (no air under him) with mom behind; W2 the cannon, bundles in the air, the pool water shimmering; front page with masthead, date, headline, the photo, "Pictured:" names, Classifieds, the Save button, nothing clipped at 1600x900. No caption bands over shots. At most one redo. Also one 2v2 frame of L2 or W2 only if that shot's 2v2 stand-in changed the framing.

**Do NOT**
- Retime or replace the jingles' sounds (PT15-16), touch the receipt's content, or the match/sim.
- Keep the old 4 s split, the top-band captions, the sofa sale or the SOLD-board sledge.
- Copy another game's or show's ending, newspaper masthead or characters; invent the paper.
- Add sweeps, new test files, or more than the one frame set.
