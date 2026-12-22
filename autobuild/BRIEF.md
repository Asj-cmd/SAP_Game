# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-21 (playtest 21): top PROGRESS entry is PT21-3 (a picture task): judged its frames in
autobuild/slice/pt21/PT21-3/ (climb_in_a, back_in_a, side_in_a, groundwin_in_a, interior_open_a, climb_out_b,
street_corner_b). The study window, inside doors, front doors and the outside faces look right. REDO items
from PT21-3 go at the top of PT21-4. Briefed PT21-4, PT21-5, PT21-6. Earlier planner notes are in git history. -->

## PT21-5 — Hedges and shrubs

**Approach**
1. Read `exterior_builder.gd` `_hedge` (about line 1021: a chamfered box, `HEDGE_HEIGHT` 380, `HEDGE_DEPTH` 160), its callers
   `_street` (about lines 557-560) and `_garden_hedge` (about line 1042), and the fence blobs (`_blob(&"solid", &"crown", ...)` at
   about line 239 in `_lot_ground`).
2. Hedge body: replace the flat box faces with a gently bulged mesh. Split each long face into segments about 80 along by
   60 up. Push the vertices out by a smooth fixed-seed noise, up to ±12 cm on the sides and ±18 cm on the top. Round the top
   edge with two chamfer steps instead of one. Add end caps.
3. Colour: per-vertex colour, darker toward the base and inside the chamfers (about 0.65 at the base to 1.0 at the top),
   with a gentle low-frequency hue/value wobble (±6 %). A soft dark ground strip (alpha falloff) along each foot, like
   `RoomShading`'s seams, outside on the lawn and pavement.
4. A fringe: leaf cards (the `hedge_leaves.png` texture, `_leaf_cards` about line 1130) along the top edges and the corners
   only. Put them in one MultiMesh or one merged mesh per hedge group, at most 300 cards in the whole level.
5. Fence shrubs: replace the `_blob` crowns along the fences with shrub_03 and shrub_sorrel_01 placed by `_rng` (already
   seeded). Mix the two about half and half, scale 0.7-1.3, any yaw. Keep the same spots.
6. Check the frame budget: `render_stats.mjs` for the street views is the gate's job. Only the full verify runs it.

**Already decided**
- Collision unchanged: the hedge blockers and every zone stay as they are. Only the drawn mesh changes, and it may bulge at
  most 12 cm past the blocker (never inward, so nobody's head pokes through).
- Leaf cards ≤ 300 in all. The noise comes from the fixed seed, so every machine and run looks the same.
- Fence shrubs replace the blobs one for one (no new spots). This supersedes the P3-4 "not done: rounding the hedges"
  row; log that as a REVIEW row in DECISIONS.md.

**Files likely touched**
`godot/game/art/exterior_builder.gd`, maybe `godot/tools/make_foliage.gd` (only if the card texture needs an edge
variant), `godot/art/theme/default_theme.tres` (if the shrubs need theme ids), `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- The full `node autobuild/verify.mjs` healthy, run ONCE at the end (the tick and render budgets hold).
- ONE capture set at the end (1600x900, High, clean, mirrored spots). The hedges close up, a body's height from about 3 m:
  the bulge, the fringe, the dark base. The hedges from the street, about 20 m: they read as clipped hedges, not walls. The
  shrubs along the fences. Each in both houses. At most two redo rounds. Final pictures in `autobuild/slice/pt21/PT21-5/`,
  every path listed in PROGRESS.md with what it actually shows.

**Do NOT**
- Don't change the hedge blockers, the street exits, the lot size or `HEDGE_HEIGHT`/`HEDGE_DEPTH`.
- No per-leaf geometry over the whole face. Don't decimate the Poly Haven shrubs with `--max-tris` far under source
  (it deletes parts).
- Don't touch the trees, the timber fence or the railings. No new test files and no sweeps.

## PT21-6 — Light leaks

**Approach**
1. First, the "before" set: the front hall and the back hall, in both houses, with the doors shut and open (stand a stand-in
   in the doorway to hold a door open). This is the only capture allowed before the fix. Save it as `before_*.png`.
2. The known source: `game/art/room_shading.gd` `window()` (about lines 152-175). It adds a fixed additive sun patch inside
   every exterior opening that faces the sun (and a cool sky patch inside the others). `shell_builder.gd` calls it for every
   opening (about line 552), whatever the door is doing. The patch on the front-hall mat inside the shut double door is this.
3. Fix: build the patch per doorway as its own small mesh (or a per-doorway alpha uniform), not merged into the shared light
   mesh. Tag it with the doorway index. `DoorSwinger` sets its strength each frame from that doorway's leaf opening
   (0 = shut → 0, fully open → full), and so sets the front door's and every swinging door's patch. The sliding glass doors and
   the open climb windows are always open, so their patches stay at full strength. An inside door has no sun patch.
4. The real sun: check `world_backdrop.gd` (about lines 85-105) and `theme.sun_shadow_distance`. The indoor views must be
   inside the shadow distance, and the walls and roof must cast shadows both ways. Set `cast_shadow = SHADOW_CASTING_SETTING_DOUBLE_SIDED`
   on the shell's wall, ceiling and roof meshes if they're single-sided. If the real sun still lands on a floor behind a shut
   door, the leak is a gap in the shell (find it: the roof/wall join or the ceiling edge).
5. Lamps: give the floor and table lamps a small warm OmniLight only if the frame budget allows. Otherwise use a soft
   additive warm floor patch under each lamp in the same `RoomShading` light mesh (fixed, since lamps are always on).
6. The "after" set from the same spots.

**Already decided**
- The door-following patch fades linearly with the leaf's open fraction. Presentation only: no sim state, and every machine
  works it out from the door it already draws (the guest too). **REVIEW**
- The lamps get patches, not real lights, unless the measured frame time stays within STYLE.md's budget. Log which one you
  chose.
- Nothing changes in collision, zones or doors' timing.

**Files likely touched**
`godot/game/art/room_shading.gd`, `godot/game/art/shell_builder.gd`, `godot/game/art/door_swinger.gd`,
`godot/game/match/world_backdrop.gd`, maybe `godot/art/theme/default_theme.tres` (`sun_shadow_distance`), `DECISIONS.md`,
`PROGRESS.md`.

**Done means**
- The full `node autobuild/verify.mjs` healthy, run ONCE at the end.
- ONE capture set at the end, plus the "before" set from step 1 (the task asks for both). Spots: the front hall and the back
  hall in both houses (mirrored), doors shut and open. Shut: no sunlit patch on the floor or mat inside a shut door. Open:
  a warm patch in the doorway's shape. Lamps: a soft warm glow. At most two redo rounds. Final pictures (before_* and after_*)
  in `autobuild/slice/pt21/PT21-6/`, every path listed in PROGRESS.md with what it actually shows.

**Do NOT**
- Don't remove the seams or the furniture contact shadows, and don't turn the "Rich" lighting off to hide the leak.
- Don't add a real light per window. Don't change the sun's angle (the shots and the patches depend on it).
- No new test files. No sweeps. Don't touch the PT21-3 door models.
