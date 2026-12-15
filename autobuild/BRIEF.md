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
