# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

Nothing below has been built or run: every coordinate was worked out on paper from the PLAN and the
generator. The generator's own checks and the tests decide.

## PT28-2 — Starting positions

**Approach**
1. Set `SPAWNS` in `build_suburban.gd` to (3000, 1485), (3000, 1735), (3000, 1985), (3000, 2235). This generator
   already works in lot coordinates, so the user's numbers go in unchanged. House B comes out turned.
2. Centre smaller teams. Add `centre_spawns: bool = false` to `LevelDef`, set by the suburban generator through
   a root meta, as `plain` is. When it is on, `MatchLevel` shifts each team's whole row along itself by
   (4 - team size) x half the spacing, after `mode` is built. The level is already a duplicate there.
3. Check facing before changing it. On paper `FamilyLineup.frame` picks +x for House A on its own, because the
   row lies further from the cash along x than along z, and `face_at_start` already looks at the other family.
4. The raid 1 line-up and the menu backdrop stage both families from the middle between the two rows. That
   middle stays (3640, 1860), so they should need no change. Prove it with numbers.
5. The end scenes do break: `EndFlow._end_frame` takes "front" from the spawn row, which now points at the
   fence. Give the level an optional end-scene anchor per team and use it there instead of the row.
6. Rebuild, run the two test files, then the gate.

**Already decided**
- Shift all four points; do not drop any. Slots 0 to n-1 then land on 1610/1860/2110, 1735/1985 and 1860, and no
  caller of `spawn_point_for_slot` changes. Every peer gets the same row from the team size.
- The end anchor is the middle of the old row, (425, 200) at lawn height, facing the street (-z), turned for
  House B. With it the existing `END_*` numbers put both sets where they stand on this map today: back yard about
  (1400, 2950), kerb about (1655, -140) for House A. No new per-map distances. REVIEW.
- Store the anchor as level data (a point and a direction per team, empty by default). Empty means today's code
  path, which is what the house uses. Defaults are not saved, so `house.tres` does not change.
- The winners' set must stay clear of the new cellar pit (x 1304-2120, z 2395-2635). If its footprint overlaps,
  move the anchor for this map only and list it.
- The main gate is centred on z 1860 by construction (`LOT_D` / 2, 400 wide). Confirm from the baked fence boxes.
- The camera should have room: its arm is 350 and the house wall is 560 behind the row.

**Files likely touched**
- `godot/tools/build_suburban.gd`, `godot/game/blockout/blockout_baker.gd`
- `godot/content/levels/level_def.gd`, `godot/game/match/match_level.gd`, `godot/game/match/end_flow.gd`
- `godot/game/match/game_main.gd` only if the facing check fails
- `godot/game/blockout/suburban.tscn`, `godot/content/levels/suburban.tres` (generated)
- `godot/tests/match_level_test.gd` (it has the house's spawn row cases) or `suburban_level_test.gd`
- `autobuild/test_baseline.json`, `DECISIONS.md`, `PLAN.md`, `PROGRESS.md`

**Done means**
- Baked markers read back: House A x 3000, z 1485/1735/1985/2235; House B x 4280, z 2235/1985/1735/1485.
- Table-driven cases on the suburban map for team sizes 1 to 4: the row is centred on z 1860; both rows are turned
  twins; each family's facing is within a few degrees of the other house; the camera point 350 behind each body,
  and the line to it, is in no blocker and no body. Work the camera out from `ChaseCamera`'s constants.
- Raid 1 and later raids use the same facing code, so cover both by its inputs, not by running two matches.
- House: spawns, facings and end frames the same numbers as before, and `house.tres` unchanged in git.
- The full `node autobuild/verify.mjs`, once, at the end.

**Do NOT**
- Change `STAGE_OUT`, `WIDE_BACK`, `CAMERA_BACK` or any `END_*` constant: the house uses them.
- Write `if map == suburban` in game code. The level carries the data.
- Add a new test file, restage the end scenes, or take pictures (PT28-3 shoots them).
- Touch bots because they now start somewhere else.

## PT28-3 — Bots, camera and pictures

**Approach**
1. Run `node autobuild/map_compare.mjs --sizes=2,3,4` once (its default seeds; check they match PT27-2's). Keep
   it under 10 minutes per command: split by `--sizes` or `--maps` if needed.
2. Fix only what it shows as stuck or not finishing. Look at the level first (a face a bot brushes, a tight
   corner), then `BotDirector`. After any `BotDirector` edit, check that the house's matches are unchanged.
3. Run `node autobuild/run_tool.mjs camera_probe -- --stride=7`. Look at the cellar rows first: under the cover
   the ceiling is 260 to 320 over the steps and the bottom.
4. Host and guest: `mp_cases --case=opposite_bots --map=suburban`, as PT26-4 and PT27-2 ran it.
5. Update the `sub_*` views in `autobuild/views.json` for the moved walls, shoot the one set, open every picture,
   fix what looks broken, one redo round.
6. Update `godot/PLAYTEST.md`, then both verify runs, then commit. This can take more than one session: commit
   parts and leave the task `[~]` rather than tick a picture that looks wrong.

**Already decided**
- The table has PT27-2's columns, with its rows copied beside the new ones. Four matches a size say little about
  who is favoured; say that and do not tune for it.
- The house's rows must equal PT27-2's. If they differ, find out why before anything else.
- The 35 views on top of the fridge and the playroom shelf that PT27-2 reported may remain; report the count.
  Anywhere else the target is zero views inside a wall or under the ground.
- If the camera fails under the cover, move the cover's edge (PT28-1's fallbacks) before touching
  `ChaseCamera`, which the house shares.
- Suburban budgets in `metrics_budget.json` stay (stalls 63 s at 3v3, 19 s at 1v1). Fix a jam rather than raise
  them. If one has to rise, log it as REVIEW with the measured number.

**Files likely touched**
- `autobuild/views.json`, `godot/PLAYTEST.md`, `autobuild/slice/pt28/PT28-3/` (new)
- `godot/tools/build_suburban.gd` and the generated level, for level fixes
- `godot/sim/ai/bot_director.gd`, only for a jam the level cannot fix
- `godot/game/match/game_main.gd`, only if raid 1's first frame needs a capture flag
- `DECISIONS.md`, `PLAN.md`, `PROGRESS.md`

**Done means**
- No stuck bot on the suburban map in the comparison, or each one named with its place and cause.
- Full `node autobuild/verify.mjs` and `node autobuild/verify.mjs --map=suburban` healthy, once each, at the end.
- Host and guest reach the results, both reporting suburban.
- ONE capture set, final pictures in `autobuild/slice/pt28/PT28-3/`, every path listed in PROGRESS.md with what it
  showed. One redo round at most. The views:
  - the lot from above: both houses, lawns, fence, gate; no doorway facing the fence, only panes;
  - raid 1 and raid 2, first frame of play in the player's own view: the other house ahead, own body not
    filling the screen. Raid 2 has `--start-raid=2 --capture-raid-start=<path>`. That flag ignores raid 1, and
    raid 1 opens on the line-up, so its frame is the first one after the line-up;
  - every room in House A: floors tell the rooms apart, furniture is clear of the doors, no gaps or slits;
  - House B's laundry, living room and jail, as in PT27-2;
  - the back yard: the new steps, the cover flush with the lawn, solid ground at the kitchen back door, the old
    pit gone; plus one player view on the covered part of the steps;
  - the winners' back yard and the losers' kerb (`--capture-screen=end`, `--capture-end-view=win` or `lose`):
    the set on solid ground, not over the pit or inside the house.
- PLAYTEST.md's suburban section: new rooms and doors, the start on the lawn, the covered cellar steps, and the
  floor colour key (it still says blue is every other room).

**Do NOT**
- Balance bots, sweep extra seeds, or add a jail guard role (PT26-3 decided against it).
- Dress the map with models, textures or lamps: it stays plain and grey.
- Shoot stair close-ups that did not change, or a second redo round.
- Merge or push to `claude/autobuild-v2`.
</content>
