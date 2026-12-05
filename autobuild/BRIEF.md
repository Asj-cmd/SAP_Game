# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT9-5 — Catching as the daughter

REDO (from PT9-4):
REDO: The son's wave does not read. In `autobuild/frames/pt9_4/lineup_4.png` and `zoom_son.png` the raised right hand ends behind the left side of his head: only a fingertip pokes up above the head and the forearm is hidden behind it, so it reads as scratching his head, not a wave. Change his aims in `FamilyLineup.arm_targets` so the upper arm goes out to the side (about 70–90° from the body) with the forearm up: the hand at about head height and at least 20 cm OUTSIDE the head's silhouette as seen from the front. Do this with the members' theme bone scales applied (the PT9-4 check said 2–10° off with them). Keep `match_status_test` passing (it checks that the son's right arm moves and his left does not).
REDO: Paint from the boys' sweatband runs onto the blank face. In `zoom_son.png`, ragged green streaks hang 1–2 cm below the band onto the forehead, like drips. Give the band's lower edge a clean line in the bake (`godot/tools/rerig_character.gd` via `node autobuild/rerig_family.mjs --only=male,casual`, both boys), then run the headless `--import` BEFORE any capture (a rebake draws the old mesh until it is imported). Faces stay blank (D2).

**Approach**
1. Do the two REDOs above first. Check them with one lineup close frame inside this task's single capture set (see Done means).
2. Read the seize path. In `sim/systems/capture_system.gd`, the seize is a 3D distance between body-sphere centres ≤ `tuning.capture_range` (80, `game/greybox/greybox_level.gd:93`), plus a wall check at `REACH_LIFT` 60 above the centre, the territory rule and the crouch rule (`may_seize_stance`). The sim has ONE `actor_radius` and ONE `actor_height` for everybody, and `sim/` never reads which family member a body is (the member is presentation: the roster slot → `FamilyMember` in `game/art/`). Confirm this with a grep, and say it in `PROGRESS.md`.
3. Add the table test to `tests/capture_system_test.gd` (one table function), at 4v4 so all four members exist:
   - captor slot 0–3 × target slot 0–3;
   - distances 60 / 79 / 80 / 81 / 100;
   - target standing and crouched, under SNEAK and under LOW_CATCH (crouched captor too);
   - plus one case with a target one stair tread below.
   Expect a seize iff the distance is ≤ 80 and the crouch rule allows it, the same for every pair. If any pair differs, that is the bug: fix it in data (content / tuning), not per member.
4. Check the human side: `game/greybox/local_player_input.gd` `_nearest(world, _is_capture_target, capture_range)` picks the player's target. It must not depend on the member either, so read it.
5. Camera: `game/greybox/chase_camera.gd` uses one `PIVOT_HEIGHT` 120, `ARM_LENGTH` 350, FOV 75 and pitch −12° for every member, while the daughter is drawn 145 (younger) or 160 (elder) against the 180 sim body. Shoot the camera check (below) and judge: does an enemy at 80 (in reach) look as close for the daughter as for the dad? Does her small body or the camera hide a crouched target?
6. Only if the frames show a real difference, make the smallest presentation fix: a camera pivot per member, as a fraction of drawn height, in the theme. Never change the sim reach per member.
7. Write in `PROGRESS.md` what differed (very likely: nothing in the sim; then say what the user probably felt, e.g. the kid's short drawn arms or the low view).

**Already decided**
- Every member has the same reach (80) and the same sim body. Do not add per-member reach, radius or height to the sim.
- If a camera change is needed, it is per member, in `ArtTheme` (data), presentation only. Log it in `DECISIONS.md` as REVIEW. If no change is needed, log "camera unchanged, measured" (not REVIEW).
- The test goes into the existing `capture_system_test.gd` and moves its pin (95 → new) in `autobuild/test_baseline.json`.

**Files likely touched**
- `godot/game/greybox/family_lineup.gd` (REDO wave)
- `godot/tools/rerig_character.gd` and the rebaked male/casual figure gltfs under `godot/art/characters/` (REDO band)
- `godot/tests/capture_system_test.gd`
- `autobuild/test_baseline.json`
- maybe `godot/game/greybox/chase_camera.gd`, `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`
- maybe `godot/game/debug/frame_capture.gd` / `godot/game/greybox/greybox_main.gd` (see Done means)
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`
- Frames: new `autobuild/frames/pt9_5/`.

**Done means**
- `capture_system_test` passes with the new table, and the pin is raised. `match_status_test` stays at 241 or more.
- The full `node autobuild/verify.mjs`, ONCE at the end, just before the commit: every suite at its pin, symmetry 190/190, bot match healthy, net_smoke agrees, the render gate passes.
- ONE capture set at the end (at most one redo), 1600x900, solo, own lawn:
  - **Chase shots** through the real rig (`--capture-chase` + `--capture-figure=...,team_b:N` for the target at the given distance in front):
    (a) own body dad, target at 80;
    (b) own body younger daughter, target at 80;
    (c) younger daughter, target at 100;
    (d) younger daughter, crouched target at 80.
    If the chase stand-in cannot be drawn as a chosen member, add a debug-only member option to the chase stand-in (`frame_capture.gd` / `greybox_main.gd` `_stand_in`, capture path only).
    Each must show the target clearly, not hidden by the own body. In (a) and (b) the gap must look the same, and (c) must look visibly further than (b).
  - **One lineup frame** at 4.1 s (4v4, the `autobuild/frames/pt9_4/shoot.mjs` pattern, saved under `pt9_5/`). It must show the son's right hand out to the side and clear of his head, and a sweatband with a clean lower edge and no green on the face.
  - Describe what each frame actually shows in `PROGRESS.md`.

**Do NOT**
- No bot-balance work, no sweeps, no bot_match tuning.
- Don't change `capture_range`, `actor_radius` or `actor_height` for one member, or add member data to `sim/`.
- No new test files.
- Don't touch collision, zones or the house.
- Don't redo the other gestures (mom, dad and daughter read fine in the frames).
- Don't capture more than the one set.

## PT9-6 — Real cars and street

**Approach**
1. Today the only car is the menu backdrop's box car (`game/greybox/menu_backdrop.gd` `_build_car` / `_car_box`). Match streets have none. `ExteriorBuilder._street(f)` (`game/art/exterior_builder.gd`) builds the pavement / kerb / road / far pavement for both streets (`streets[0]`, `streets[1]`, so it is mirrored through `Frame.at(along, up, outward)`).
2. Fetch the CC0 packs with `node autobuild/fetch_kenney.mjs car-kit` and `node autobuild/fetch_kenney.mjs city-kit-suburban`. If the suburban kit has no street furniture, use `city-kit-roads` for lamps and signs. The tool refuses non-CC0 and writes the sha256 to `SOURCE.txt`.
3. Import with `node autobuild/import_asset.mjs <glb> --out=res://art/props/kenney/<name>.glb --units=m --pivot=base --role=prop`, as in the PT7-5 rows of `ASSETS.md`:
   - 3 or 4 cars: a sedan, a hatchback, an SUV, a van (no police car, taxi, race car or ambulance);
   - 4 to 5 street props: a street lamp, a mailbox, a wheelie bin, a fire hydrant, a low street sign.
   Map Kenney's materials to theme names (car paint, glass, tyre, chrome). Kenney's texture colours are dropped, as for the furniture.
4. Menu: the driving car becomes one of the imported cars, picked at random with a random theme paint colour, on the same lanes and timing. Delete the box car.
5. Match streets, in `_street(f)` or a small new builder it calls, so both streets get the same layout:
   - 2 parked cars along the far kerb, nose to tail with a gap, not opposite the main gate;
   - 1 more car parked on the near side, well clear of the gate path;
   - by each street's railings: 2 lamps, 1 mailbox, 2 bins and 1 hydrant on the pavement, outside the lot.
   Put them on the outdoor render layer (`OUTDOOR_LAYER`, as the yard finishes are), with no shadows if that helps the budget.
6. Merge to save draws. The approach view has only about 20 draw calls spare (the gate is 445, last measured 424). Merge all street props of one material into one mesh per street (as `ExteriorBuilder` merges its groups), or use one `MultiMeshInstance3D` per model. Target: at most +10 draw calls in `approach_from_south`.
7. Log every model in `ASSETS.md` (pack, URL, CC0 proof, sha256, flags) and the packs in `CREDITS.md`.

**Already decided**
- Cars are parked and static in matches. Only the menu car drives.
- Car paint: muted, realistic colours from the theme (`car_colours` in `ArtTheme` / `default_theme.tres`, seeded per slot, so the same on every machine and in both streets): silver, dark grey, navy, a dull red, white, beige. Log as REVIEW.
- The chosen car models and the street prop set: log as REVIEW (D2: the street is the realistic side; nothing toy-like or cartoon-coloured).
- If a pack can't be fetched, write in `BLOCKED.md` the exact page (`https://kenney.nl/assets/car-kit` or the other slug) and the folder for the zip (`autobuild/Incoming/kenney/<slug>/`, then `--zip=`). Carry on with whatever fetched; if the cars failed, keep the box car.

**Files likely touched**
- `godot/game/greybox/menu_backdrop.gd`
- `godot/game/art/exterior_builder.gd` (or new `godot/game/art/street_dresser.gd`)
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`
- new `godot/art/props/kenney/car_*.glb`, `street_*.glb` (+ `.source.json`, `.import`)
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`; maybe `BLOCKED.md`
- A new `class_name` needs a headless `--import` and its `.uid` committed.

**Done means**
- The full `node autobuild/verify.mjs`, ONCE at the end, just before the commit:
  - every suite at its pin; symmetry 190/190;
  - bot match numbers IDENTICAL to PT9-4's (3v3 team_b 217 s / 21 s stalls; 1v1 team_b 256 s / 5 s), which proves the art touched no sim;
  - net_smoke agrees;
  - the render gate passes (`approach_from_south` ≤ 445 draws and ≤ 257000 triangles, `cam_railing_backed` ≤ 436).
- ONE capture set at the end, at most one redo, 1600x900:
  - (a) the menu title screen at a moment the car is in view (or a menu frame with the car forced visible);
  - (b) `approach_from_south` (views.json);
  - (c) a chase view from the front railings looking along the street, e.g. `cam_railing_backed`;
  - (d) the same from the other house's street.
  Each must show real car shapes (wheels, windows, bodywork, not boxes) in muted colours, parked by the kerb, and lamps / bins / mailbox on the pavement outside the railings. Nothing floats, sinks into the road or stands inside the lot. Describe what each shows in `PROGRESS.md`.

**Do NOT**
- Don't give the cars or props collision, nav or zones. Don't move the railings, the lot or the street geometry. The `house.tres` bake is untouched.
- No moving traffic in matches. No paid or non-CC0 assets. Don't copy any real game's street or car designs.
- Don't add props inside the yards or the house.
- No sweeps, probes or render_stats runs beyond the gate in verify.
- No new test files (presentation is not tested).
