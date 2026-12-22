# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-21 (playtest 21): top PROGRESS entry is PT21-3 (a picture task): judged its frames in
autobuild/slice/pt21/PT21-3/ (climb_in_a, back_in_a, side_in_a, groundwin_in_a, interior_open_a, climb_out_b,
street_corner_b). The study window, inside doors, front doors and the outside faces look right. REDO items
from PT21-3 go at the top of PT21-4. Briefed PT21-4, PT21-5, PT21-6. Earlier planner notes are in git history. -->

## PT21-4 — A real balcony on the study's escape window

REDO (from PT21-3):
REDO: `side_in_a.png`: the kitchen side door is a bare hole with two thin navy jambs (frame only). The wall left of it is
  empty from the floor up to the spice shelf and clock, which hang at about head height just left of the jamb. The spice
  shelf and clock are wall decor with no collision. Move them along that wall away from the door (or onto the wall over the
  dining table), far enough that the left rest strip is clear (the panel width is half the opening + 4, plus a margin), so
  `doorway_panel_sides` gives the side door its two panels stacked on that side. Do this in both houses (`tools/build_house.gd`
  kitchen block, the `_hang` calls about lines 699-720; re-bake `house.tres`). Don't move any furniture box.
REDO: `back_in_a.png`: the snug's stacked back-door panels read as a flat opaque light-grey board at normal distance: no
  wall shows through. Make the pane read as glass at play distance: lower the pane's albedo (darker and cooler, not light
  grey), alpha about 0.2, and add a faint diagonal sheen or edge highlight on the pane only (`door_swinger.gd` `_slider`,
  about line 364). One attempt; don't touch the frame model.
  Reshoot `side_in_a/b` and `back_in_a/b` as part of this task's capture set and overwrite them in
  `autobuild/slice/pt21/PT21-3/`. Say in PROGRESS.md what they show now. The two ground climb windows stay frame only
  (no room either side); leave them.

**Approach**
1. Do the two REDO items above first (they are art plus one re-bake; no sim change).
2. Read `tools/build_house.gd` `_patio` (about line 440, PT20-4) and the U4 rows (about lines 975-1031), plus
   `LevelDef.landing_zone` / `landing_zones` (`content/levels/level_def.gd` about lines 236-290).
3. Add the balcony outside U4 in house-local space (west of the west wall, x < 0), mirrored to B by `_stamp`, like the patio.
   The balcony is BALCONY_DEPTH 150 deep. It runs from the opening's south jamb − 60 to its north jamb + 240 (the extra length
   on the north side takes the table set).
4. Collision (level blockers, not art). (a) The balcony volume: one blocker from GROUND up to the study floor top, so the sim
   has no overhang to walk under. (b) The side railings and the front railing: thin blockers 230 tall (TALL) above the balcony
   floor. The front railing has a gap at the opening's width + 60 a side, centred on U4. (c) The balcony table set: a TOP (120)
   blocker standing flush on the house wall at the north end.
5. Move the landing zone out by BALCONY_DEPTH: `landing_zone` takes an outward offset (or the level says how far out the drop's
   edge is), so the zone starts at the balcony's front edge. The drop now starts at the gap. Check that the walkable surface
   gets a directed balcony→lawn edge, and no edge back (D7 one-way; `walkable_surface.gd` about lines 24 and 728).
6. Art: the balcony slab (stone flags on top, about 20 thick) on two dark steel brackets. The column under it is drawn as a
   raised planting bed: a low brick kerb plus shrub_03 and shrub_sorrel_01, so it reads as why nobody walks under it. The railing
   is slim dark metal about 105 high, posts plus top rail plus balusters. Put the Poly Haven outdoor_table_chair_set_01 (the
   current `patio_set`) at the north end, with a plant (monstera) and the wall lantern beside the opening, clear of the gap.
7. Ground patio: remove the table set from it. Add a Poly Haven bench or picnic table (search the Poly Haven list for
   "bench" / "picnic" and fetch with `node autobuild/fetch_polyhaven.mjs <slug> --res=1k`, CC0). It goes as a TOP blocker flush
   on the house wall, outside the moved landing zone and the back door's swing and rest strips. Credit it in ASSETS.md.
8. Re-bake `house.tres`. Update `tests/match_level_test.gd` (the PT20-4 landing check about line 272): the landing zone is clear,
   and nobody gets from the ground (or from the bench, or from the table set) onto the balcony. Then the bots' plans
   (`BotDirector`) use the moved drop.

**Already decided**
- Balcony blocker = a full column from the lawn to the study floor (no walk-under space). Drawn as a slab on brackets over
  a planting bed. **REVIEW**
- Railing blockers 230 tall over a 105-high drawn railing. The invisible part is above head height, which follows §12's
  "≥210 stops you". **REVIEW**
- Balcony 150 deep. It reaches 240 past the north jamb for the table set and 60 past the south jamb. The gap in the front
  railing = the opening's width + 60 each side.
- The landing zone moves 150 out (it keeps LANDING_DEPTH 200 and LANDING_SIDE 60 from the balcony's edge).
- Log in DECISIONS.md: "the user replaced PT20-4's 'no balcony' (2026-12-20)". Also log the two REVIEW rows above, and the slug
  and size you picked for the patio seat.

**Files likely touched**
`godot/tools/build_house.gd`, `godot/content/levels/house.tres` (re-bake), `godot/content/levels/level_def.gd`,
`godot/game/art/exterior_builder.gd` (`_patios` about line 249: the balcony slab, the kerb, the bed),
`godot/game/art/door_swinger.gd` (REDO), `godot/tests/match_level_test.gd`, `godot/art/props/polyhaven/<seat>.glb` (new),
`godot/art/theme/default_theme.tres` (the seat's model id), `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`.
Maybe also `godot/content/collision/walkable_surface.gd` and the BotDirector drop plan, only if the edge isn't found by itself.

**Done means**
- `tests/match_level_test.gd` passes, including the new no-climb-back check. The clip audit's props and doors sections report 0
  (run them, not the whole audit; under 10 min). The full `node autobuild/verify.mjs` is healthy, run ONCE at the end, with
  the routes gate passing.
- ONE capture set at the end (1600x900, High, clean, B at the mirrored spot). (1) The balcony from the lawn: the railing, the gap,
  the table set, the plant, the lantern, the planting bed under it. (2) The balcony from inside the study, through U4: the
  railing either side, the open gap ahead, the lawn below. (3) The ground patio with its new seat, the moved landing spot clear.
  All three in both houses, plus the four REDO reshoots. At most two redo rounds. Final pictures go in
  `autobuild/slice/pt21/PT21-4/` (the REDO ones overwrite theirs in `.../PT21-3/`), every path listed in PROGRESS.md with what
  it actually shows.

**Do NOT**
- Don't let the balcony make a climb-up route: nothing at 120 under or beside it from the lawn side.
- Don't move the study window, its sliding panels, the stair or any room wall. No bot-balance work and no sweeps.
- Don't write a new test file (extend match_level_test). Don't change tuning (drop distance or jump heights).
- Don't put the same outdoor table set on both the balcony and the patio.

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
