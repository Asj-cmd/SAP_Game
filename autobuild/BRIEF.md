# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-18: top PROGRESS entry is PT18-6 (not a PT19 picture task), so no frames were
judged and there are no REDO items. Briefed PT19-1, PT19-2, PT19-3. Earlier planner notes are in git history. -->

## PT19-3 — Doors and doorways

**Approach**
1. Record the doorways. In `godot/tools/build_house.gd`, every `_at(..., DOOR)` opening (the four ring
   doorways per floor, `_ring` line ~763, and the outer doors G1 front, G4 side, G5 back, U5 to the back
   stair, lines ~661-743) is also appended to a new list: one AABB per opening (the gap's width, the wall's
   thickness, floor to `HEAD`), plus its kind (interior / front / outer). Write them to a new
   `@export var doorways: Array[AABB]` on `LevelDef` (`godot/content/levels/level_def.gd`) and the kinds to a
   parallel `doorway_kinds: Array[StringName]`. Data only: the sim never reads them. Windows (`WINDOW`
   openings: U4, G2, G6) are not doorways and get no door.
2. The clear zone. Each doorway's zone is the opening's full width, 125 cm deep on both sides of the wall,
   floor to `HEAD`. In `_piece` / `_run` / `_decor` / `_hang` (and the PT6-13 dressing), refuse any blocker or
   prop whose box enters a zone: `push_error` with the piece and the doorway, so a bake fails loudly. Wall
   pieces hung above `HEAD` (valances, pictures over the opening) are allowed.
3. Fix every room in both houses: move each piece that a zone refuses (the front hall console, and whatever
   else the check finds) to a free wall, keeping PT6's rule (flush to a wall or at least 120 clear of it) and
   keeping the cash markers, the stair approaches, the safes and the pen's middle clear. Rebake.
4. Test: add rows to `godot/tests/match_level_test.gd`: for both houses, no blocker in `level.furniture` and no
   prop in `level.props` enters any doorway's zone (one row per house, or per doorway, table-driven). Raise
   `EXPECTED_CHECKS` and `autobuild/test_baseline.json`.
5. Clip audit: add the same zone check to `godot/tools/clip_audit.gd`'s props section (`_check_props`, line
   ~207: a `_prop_doorways` beside `_prop_floating`), so `--only=props` reports it.
6. The doors: new `godot/game/art/door_swinger.gd` (presentation, under `game/art`, like the rest). For each
   doorway: a frame (casing) from the doors pack if PT19-1 imported one, else three thin plain boxes in the
   theme's trim wood; and two leaves, one hinged at each jamb, each fitted to half the opening (120 x 240:
   openings are 240 wide, `DOOR` = 240, `HEAD` = 240). Interior and outer doors use `door_interior_a`; the
   front door G1 uses `doors_front_double` fitted to the whole opening (its two leaves split by `--node` in
   PT19-1, or opened as two halves).
7. Swing: each frame, read the drawn body positions (the same ones `game/art` already draws from; never sim
   state). If any body is within 150 cm of the opening's centre, the leaves open 90 degrees toward the side
   away from the nearest body; with nobody in range they close. Ease with a critically damped spring (about
   0.35 s to open, 0.6 s to close). A leaf never moves into a body: if a body is inside the quarter circle
   the leaf would sweep next, the leaf holds where it is. Pure presentation: no physics body, no collision
   shape, not in the camera's collision mask.
8. Register the door node in the match scene where the furniture and exterior are built, on host and guest
   alike (both draw from their own drawn bodies, so no network traffic).
9. Check the frame time on the render gate views (32 leaves plus frames per house pair).

**Already decided**
- Zone depth 125 cm (not 100): the user's 1.0 m is the minimum, and a 120 cm leaf swinging 90 degrees reaches
  120 cm into the room, so the zone covers the sweep. Log REVIEW.
- Every 240 opening gets two leaves (a double door), not one stretched leaf: one 240-wide leaf would sweep
  240 cm into a room. The interior leaf is fitted per-axis to 120 x 240 (wider and taller than a real door:
  the openings are sized for play). Log REVIEW.
- Escape windows, the stair openings and the street gates get no doors.
- Doors are presentation only (DECISIONS rule: presentation never writes to the sim). No `class_name`
  needed; if you add one, run `--import` before the commit.
- Moving a blocker out of a zone changes bot routes: the bot match numbers WILL move. That is expected for
  this task; the gate's stall budgets (3v3 400 s) still apply. Symmetry must stay 190/190.
- Log in `DECISIONS.md`: `LevelDef.doorways` (data only), zone depth (REVIEW), double leaves (REVIEW), each
  moved piece and where it went (REVIEW), the swing rule.

**Files likely touched**
- `godot/tools/build_house.gd`, `godot/content/levels/level_def.gd`, the rebaked
  `godot/content/levels/house.tres` and house scene
- `godot/game/art/door_swinger.gd` (new), the match scene / builder that adds `FurnitureDresser` and
  `ExteriorBuilder` (find where they are instanced)
- `godot/tools/clip_audit.gd`, `godot/tests/match_level_test.gd`, `autobuild/test_baseline.json`
- `godot/art/theme/default_theme.tres` (door model ids, if the doors go through the theme)
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- `match_level_test` passes with the new rows: no blocker and no prop inside any doorway zone, both houses.
- `node autobuild/clip_audit.mjs --only=props` reports zero doorway findings.
- Symmetry 190/190; bot match within the gate's budgets; tick budget at 3v3 at most 5 of 600 (doors cost no
  sim time); network all ok.
- Render gate passes (approach 465 / 300k, railing 280k, kitchen B 218k) with the doors in.
- Full `node autobuild/verify.mjs` ONCE at the end, healthy.
- **Pictures (one set, at the end), `--quality=high`, windowed, clean, 1600x900, the `room_a_*` / `room_b_*`
  spots in `autobuild/views.json` (B the mirror of A):** one per room in each house showing its doorways with
  their frames and closed doors and nothing standing in the zone in front of them; one door mid-swing (a body
  walking through, e.g. `--capture-follow` on a bot near a doorway, or a stand-in body placed in range); the
  front double doors from the front path. Each must show: leaves inside their frames, no leaf through a wall,
  body or furniture, the swing away from the body. At most two redo rounds. Final pictures in
  `autobuild/slice/pt19/PT19-3/`, every path in `PROGRESS.md` with what it actually showed.

**Do NOT**
- Give doors any collision, occlusion of the camera's spring arm, or any effect on movement, bots or seizing.
- Send door state over the network.
- Change wall openings, their sizes or the house layout (`HOUSE_LAYOUT.md` is the spec).
- Fix floating or overlapping pieces outside doorways (PT19-4).
- Bot-balance work, seed sweeps, new test files.
