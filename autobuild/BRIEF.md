# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

House A lot coordinates throughout: x, z as in PLAN; "y" is relative to the ground, world y = y + 300.
House B is (7280 - x, 3720 - z). Nothing was run for these briefs: positions marked "suggested" are
worked out on paper only.

## PT27-1 — Rebuild the suburban layout

**Approach**
1. Work in `godot/tools/build_suburban.gd` only (never `build_house.gd`). Change `JAIL_X` to 2145 and
   `PIT` to `Rect2(1880, 2395, 240, 676)`; `PIT_FLAT` stays 100. The earth's holes follow from these.
2. Take out `OUTSIDE_STAIR`, `PLATFORM_END`, the platform and its post, the upstairs outer door (gap and
   `_doorway`), the straight front and back flights, the old jail stairs and `STAIR_WALL`, and the
   `outside_stairs_<side>` zone with its `raid_way` line.
3. Rewrite the gaps and `_doorway` calls from PLAN's full doorway list. `_inner_doorways(base)` can no
   longer serve both storeys, because the upstairs doors are now in different places.
4. Draw the front stairs, back stairs and basement stairs from PLAN's numbers, then the two holes
   upstairs, the hole in the laundry floor, the rails and the closed box.
5. Rename the zones, move and add the furniture, update `PlainBoxBuilder.ROOMS`.
6. `node autobuild/build_levels.mjs suburban`. Confirm `house.tres` and `house.tscn` have no diff.
7. Rewrite the routes in `suburban_level_test.gd`, add the two new proofs, run that suite and
   `suburban_match_test.gd`, then the one full verify.

**Already decided**
- Zone ids (plus `_a` / `_b`): `garage`, `living_room`, `kitchen`, `laundry`, `study`, `playroom`,
  `bedroom`, `kids_room`, `jail`, `cellar`. Give the four new ids the blue the halls have now in
  `PlainBoxBuilder.ROOMS` and drop the four old ones (only the suburban map uses that table).
- The jail stays ONE zone covering the whole basement room, stairs included, as today. So nobody can be
  seized on the basement stairs (JAIL ground), also as today. Prisoners are put on the pen's lowest floor
  nearest its middle, so they land in the open part, not on the stairs. The flat floor at y 0 behind the
  basement doorway belongs to the laundry zone.
- Car: x 1300-1480, z 655-1075 (PLAN's own fix for the 200 clear). Log as REVIEW: moved 55 back.
- Bedroom bed: it does NOT fit as built. It starts at z 1720, inside the 200 clear (to z 1745) of the new
  playroom/bedroom door. Move it to x 2170-2370, z 1760-1920. Log as REVIEW.
- Other furniture (suggested; all clear the 200 on paper): sofa x 1750-1830, z 1290-1490, height `TOP`.
  Two washers, each 80 x 80, x 1640-1720, z 1610-1690 and 1690-1770, `TOP`. Playroom shelf x 1800-2040,
  z 695-735, `TALL`. Kids' bed x 1520-1720, z 2205-2365, `TOP`. Desk, island, fridge, bin and shed as built.
- The back stairs' first 3 steps and corner platform are SOLID down to the laundry floor. "60 thick, open
  underneath" is for the 8-step flight. Otherwise a 60-high slot under the platform shows from the
  basement stairs. Log it.
- The back flight's treads run the full x 1060-1280. The 20-thick side wall (x 1260-1280) stands under
  them, stepped up to each tread's underside, so it is not a second flight. From z 1545 to 1781 it goes to
  the ceiling, with the doorway cut in it.
- The solid under the flat floor stops at the slab's underside (y -40), so no two boxes share a volume.
- No doorway marker for the basement doorway: `_doorway` assumes a 30-thick wall, and `PlainBoxBuilder`
  would paint a grey sill in the same plane as the laundry's floor paint. Check its 200 clear by hand
  (x 1280-1480, z 1563-1763).
- Holes upstairs are exactly PLAN's size, NOT grown by a body's radius as the old ones were. The slab's
  edge then narrows the walkable strip on the long flights to about 180. If the bake or the driven body
  cannot use it, grow only the open flank by `BODY` (20) and move the rail with it; report it as a changed size.
- Rails: `RAIL_THICK` (4) and `LOW_RAIL` (100), just outside the hole. Front: x 2186-2190, z 831-1183, and
  the low end at z 831-835. Back: x 1280-1284, z 1877-2229, and the low end at z 2225-2229.
- `_doorways_clear()` tests only 125 in front of openings (`LevelDef.DOORWAY_CLEAR`). PLAN asks for 200:
  add a check in `build_suburban.gd` for its own furniture, covering the doors and the foot and top of each
  stair. Do not change the shared constant.
- "Standing place in the jail" for the sight test = a stance on the jail's floor (feet at y -360). From the
  upper basement stairs you can see out of the doorway; that is the way out, not the jail. Log as REVIEW.
- Leave `ZoneDef.raid_way` and the bot code that reads it alone here; PT27-2 removes them.

**Files likely touched**
- `godot/tools/build_suburban.gd`, `godot/game/art/plain_box_builder.gd`
- `godot/game/blockout/suburban.tscn`, `godot/content/levels/suburban.tres` (both generated)
- `godot/tests/suburban_level_test.gd`; `godot/tests/suburban_match_test.gd` only if it needs it
- `autobuild/test_baseline.json` (check counts), `PLAN.md`, `PROGRESS.md`, `DECISIONS.md`

**Test details (suggested)**
- `WAYS` holds the volumes that close a route (stances sit 20 above the feet, world y). Front stairs:
  x 2190-2410, y 440-660, z 895-1275. Back stairs: x 1060-1280, y 440-660, z 1785-2165. Jail stairs:
  x 1060-1260, y 40-295, z 1785-2165. Cellar: x 1880-2120, y -60 to 330, z 2396-3071. Delete "outside stairs".
- Walked legs, feet height last. Front: start (1910, 560); (1910, 795) at 300; (2300, 795) at 420;
  (2300, 1400) at 660. Back: start (1560, 2265); (1170, 2265) at 420; (1170, 1660) at 660. Basement: start
  (1400, 1663); (1160, 1663) at 300; (1160, 2265) at 30; (1500, 2265) at -60. Cellar: start (2000, 3150);
  (2000, 2200) at -60. Each also in reverse.
- PLAN wants the front door to EACH cash room by BOTH stairs, walked: carry the legs on through the doors to
  study and bedroom. Update `FRONT_DOOR`, the cellar-pit seizure point (now x 2000), the rescue legs, and the
  literal route count in "walked/every route in both houses".
- No other way up: on the surface, with both inner stairs closed, no upstairs stance is reachable from the
  yard. The surface knows no jumps, so the garage climb stays proved by its walked row. The study window is
  the only opening in the upstairs outer walls: check that from the level's doorways.
- Sight test: a verify suite is killed at 180 s. Do not test every pair against every blocker. Use the
  blockers near the house, try the one that blocked the last ray first, and thin the garage and laundry
  stances (say by how much in PROGRESS.md). Keep every jail stance.

**Done means**
- `suburban_level_test` and `suburban_match_test` pass at their new counts, both houses, with no jump
  outside the garage climb; the baseline is updated for these suites only.
- Suburban symmetry is exact (`node autobuild/verify.mjs --map=suburban --only=symmetry --no-import`; check
  the step's name in `verify.mjs`).
- `house.tres` is byte-identical.
- The joins are checked by numbers in the generator (no gap or overlap over 1), with the result in
  PROGRESS.md, and PLAN's six "tight" points are each answered there.
- Full `node autobuild/verify.mjs` (the house) healthy, once, at the end, with the house's bot matches
  unchanged: 3v3 team_b, 43 captures, 401 s, stall 30; 1v1 382 s, stall 13.

**Do NOT**
- Take pictures or run the camera probe, the match comparison or the full suburban verify: all PT27-2.
- Edit `build_house.gd`, `LevelDef`'s constants, tuning, or the house's zones and names.
- Start on bot behaviour. If `suburban_match_test` fails only on a stuck bot, first look for a layout cause
  (a stance on a sofa, a rail end). If it really is the bots, make two attempts at most, then commit as
  `PT27-1 (part)`, leave it `[~]` and say so.
- Add a new test file, dress the map, or delete repository files (`play-suburban.cmd` and the PT26 pictures stay).

## PT27-2 — Bots, camera and pictures

**Approach**
1. Remove the raid way from the code (below). Run `bot_director_test`, and check that the house's gate
   matches are the same before going on.
2. Suburban bots: run `bot_match.gd` on the new level at 2v2 seed 2 (PT26-3's cellar pacer) and look at
   stuck bots and stalls. Fix what paces or jams, cellar steps first.
3. Add the "cash room robbed" counter, then run the comparison.
4. Camera probe; fix any view inside a wall or under the ground.
5. Suburban verify, host and guest, then the picture set and at most one redo, then PLAYTEST.md.
6. The full house verify last. It is long: commit parts as you go (`PT27-2 (part)`), and leave the task
   `[~]` if it needs another session.

**Already decided**
- Raid way: delete `ZoneDef.raid_way`, `BlockoutZone.raid_way` (and its copy line), and its use in
  `BotDirector._via_point`. There, a task with no `zone_id` must return `destination` at once: that is what
  the house does today, so its matches must not move. Do not turn the dead "raid by another room" feature
  on (DECISIONS PT26-3, REVIEW). Then grep `raid_way`: no hits in code or levels. Log it.
- Cellar pacing: PT26-3 tried two wider fixes; both changed the house's matches and gave new jams, and both
  were taken out. Read `BotDirector._is_astray` and the block above it that uses it (about lines 870-957)
  first. Any fix must be reachable only where the house never goes, without naming a map in `sim/`. After
  every `BotDirector` edit run the quick house check (3v3 seed 1: 401 s, stall 30; 1v1: 382 s, stall 13).
- Robbed counter: in `match_counters.gd`, on `CarryEvent.KIND_PICKED_UP`, count it when the actor's zone is
  a `CASH_ROOM` owned by the other family, keyed by `_kind(zone.id)`. Print it per size and map in
  `map_compare.mjs`. Counting only; it must not touch the world or any random stream.
- Comparison: `node autobuild/map_compare.mjs --sizes=2,3,4`, default seeds and both maps. That is 24
  matches: split it by size and map so no run passes 10 minutes. PT26-3's table (PROGRESS.md) has no robbed
  column, so its suburban rows show "-" there. The house's other columns should match PT26-3's exactly; if
  not, say why.
- Suburban budgets: the layout is new, so if stalls pass `maps.suburban` in `metrics_budget.json`, first look
  for a real jam, then reset to measured + 15 % rounded up (PT26-4's rule). Log as REVIEW with old and new
  numbers. Never touch the house's budgets.
- A 3v3 tick-budget failure on this laptop may be load: rerun that step once, alone, and report both.
- Camera: `node autobuild/run_tool.mjs camera_probe -- --stride=7`, as PT26-3. The basement stairs show up as
  "jail (steps down)", the back stairs as "laundry (raised)". Fix geometry in the generator before touching
  `ChaseCamera`, which the house shares.

**Files likely touched**
- `godot/sim/ai/bot_director.gd`, `godot/content/zones/zone_def.gd`, `godot/game/blockout/blockout_zone.gd`
- `godot/tools/match_counters.gd`, `autobuild/map_compare.mjs`
- `autobuild/views.json` (the `sub_` views), `autobuild/metrics_budget.json` (suburban block only)
- `godot/tools/build_suburban.gd` and its two outputs, if a picture or the probe finds a fault
- `godot/PLAYTEST.md`, section "The new test map: Suburban (grey)"
- `autobuild/slice/pt27/PT27-2/` (new)

**Pictures: ONE set at the end, one redo round at most**
Replace the old `sub_` views that point at removed things, shoot all `sub_` views as PT26-4 did (High, free
camera), open every one, and save the finals in `autobuild/slice/pt27/PT27-2/` with each path listed in
PROGRESS.md. Suggested cameras, world y, `at` then `look`:

| view | at | look | must show |
|---|---|---|---|
| front stairs, foot | 1790,480,1000 | 2300,420,795 | 3 steps, platform, turn; closed box flush with the stair side |
| front stairs, top | 2300,840,1480 | 2300,400,800 | hole and rails tight, no slit at the top step |
| back stairs, foot | 1690,480,2100 | 1170,400,2265 | the same shape; side wall solid, no slot under the platform |
| back stairs, top | 1170,840,1580 | 1170,400,2300 | rails; no view down into the basement |
| basement doorway | 1590,470,1780 | 1270,420,1663 | a clear opening in the side wall, washers out of the way |
| basement stairs, top | 1160,470,1570 | 1160,60,2265 | steps down to the corner platform, no holes |
| basement stairs, foot | 1700,110,2265 | 1160,60,2265 | two steps up to the platform, open 200 wide |
| jail to the stairs | 2090,180,1600 | 1300,20,2300 | the hiding wall, floor to ceiling |
| jail to the cellar | 1400,180,1600 | 2000,20,2380 | the cellar door and daylight |
| back yard | 2600,900,3500 | 1900,300,2400 | cellar steps, back door onto lawn, no outside stairs, no old pit |

Also: every room of House A (garage, living room, kitchen, laundry, study, playroom, bedroom, kids' room),
shot from a corner like the PT26-4 room views; the jail, laundry and living room of House B; and
player-camera (`chase`) views on the back stairs, the basement stairs and the cellar steps. Look for slivers,
stray edges, lawn green indoors, flickering faces, and gaps where stairs, rails, walls and floors meet.

**Done means**
- `node autobuild/verify.mjs` healthy with the house's bot matches as listed under PT27-1, and
  `node autobuild/verify.mjs --map=suburban` healthy, each once, at the end.
- Zero stuck bots on the suburban map in the comparison, or each one named with its place and cause.
- The comparison table stands beside PT26-3's rows: raid time, rescue time, freed, stuck, one guard, robbed
  per cash room.
- Camera probe: 0 views under the level, and 0 inside a wall on any stair, under the back stairs or in the jail.
- Host and guest: `node autobuild/net_smoke.mjs --map=suburban` agrees, and
  `node autobuild/mp_cases.mjs --case=opposite_bots --map=suburban` reaches the results on both ends.
- Every final picture opened and described as it is.
- PLAYTEST.md has the new room names, the two L-shaped stairs, the basement doorway in the laundry side wall,
  the moved cellar steps, and the study window as the only way up from outside. Its lines on halls, landings
  and the outside staircase are gone, and its 2v2 line matches the new numbers.

**Do NOT**
- Tune anything to even out wins, raid times or the "one guard" share: report them. No extra seeds or sweeps.
- Add a jail guard role or change seizing rules, speeds or timers.
- Change how the house plays or looks, or shoot house pictures.
- Dress the map with models or textures: it stays plain and grey.
- Shoot a second full set: the redo covers only the views that looked wrong.
