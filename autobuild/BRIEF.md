# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

House A lot coordinates throughout: x, z as in PLAN; "y" is relative to the ground, world y = y + 300.
House B is (7280 - x, 3720 - z). Nothing was run for these briefs: positions marked "suggested" are
worked out on paper only.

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
- `node autobuild/verify.mjs` healthy with the house's bot matches unchanged (3v3 team_b, 43 captures,
  401 s, stall 30; 1v1 382 s, stall 13), and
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
