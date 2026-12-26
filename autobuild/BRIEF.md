# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

Nothing below has been built or run: every coordinate was worked out on paper from the PLAN and the
generator. The generator's own checks and the tests decide.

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
