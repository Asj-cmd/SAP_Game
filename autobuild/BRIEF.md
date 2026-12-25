# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-25: the top PROGRESS entry is PT24-5, so its eight after frames were opened. The
grade is even across rooms, garden, street, menu and front page; nothing broken or unfinished, so no
REDO. (Still visible, and already under "Left" in PROGRESS: grey room walls, a vivid patchy lawn. Not a
REDO: playtest 26 says the house must not change in looks.) -->

## PT26-3 — Rules and bots on the new map

**Approach**
1. Run `bot_match.gd --team-size=1 --once --level=res://content/levels/suburban.tres` and read what breaks
   before changing anything. Then 3v3 with `--stall-log`.
2. Rules: test capture on every floor, the holding spots in the basement, and rescue by the jail stairs and
   by the cellar steps, using the real level.
3. Bots: check that routes use the front, back and outside stairs and both jail entrances. Change bot code
   only where a run shows it fails.
4. Camera: walk the chase rig numerically through the basement, jail stairs, cellar steps and outside
   stairs; no camera point may be inside a blocker or under the ground outside the basement.
5. Add the missing counters to `bot_match.gd`, then run 1v1 to 4v4 on both maps with the same seeds.
6. Write the table in PROGRESS.md.

**Already decided**
- Rules find the jail by role (`CaptureSystem._jail_for`), holding spots on the jail's lowest floor, and
  jailed bodies cannot walk. Expect no rule change; if one seems needed, look at the level data first.
- `MatchLevel.MODE_PATH` (`house_NvN.tres`) serves both maps, so round and jail times stay the same. No
  suburban mode files.
- Bots need not use the garage climb: the surface has no jumps, so they never will.
- Zone names: the bots choose by role and owner. If a pick turns out to depend on the house, make it read
  zones and doorways from the level, never a map id.
- The jail guard's two entrances: the points where the jail zone meets other zones on the walkable surface,
  worked out once per level. The guard posts where both are nearest by route. If this would move the
  house's bot match, apply it only to a jail in its own storey below the yard, and log it as REVIEW.
- "One guard covers both entrances": while someone is jailed, the share of ticks when the same defender is
  the nearest (route distance) to both entrances. "Raid length": from entering enemy ground to leaving it
  or being seized. "Rescue time": from the seizure to the release by a teammate. "Stuck": 10 s or more of
  stall in one place. Log these definitions.
- Seeds: `bot_match`'s default plus three more, `--once`, both maps, at each size. That is 32 runs: run
  them in the background, a few per call. Report wins per house over them; do not tune to them.
- The new counters only print. They must not change the match or the existing lines `verify.mjs` reads.

**Files likely touched**
`godot/tools/bot_match.gd`; `godot/tests/suburban_level_test.gd` (from PT26-2). Only if a run shows the
need: `godot/sim/ai/bot_director.gd`, `godot/sim/ai/bot_crew.gd`, `godot/game/match/chase_camera.gd`,
`godot/tools/build_suburban.gd` (then re-bake). `autobuild/test_baseline.json`, `DECISIONS.md`,
`PROGRESS.md`.

**Done means**
- Tests: seized upstairs, on the ground floor and in the cellar pit, each lands in the basement jail;
  rescue by both ways in; the same for both houses; a 1v1 and a 4v4 bot match on the new map finish with
  nobody stuck. Keep each suite under 180 s; split the match cases out if needed.
- The table in PROGRESS.md: per size and map, wins per house, mean raid, mean rescue, stuck bots, and the
  one-guard share. Say plainly what looks unfair or slow.
- `bot_match` on the house gives the same result as before (3v3 team_b, 43 captures, 401 s, stall 30), or
  the change is explained and logged as REVIEW.
- `node autobuild/verify.mjs`, full, once, at the end, healthy. A lone 3v3 tick-budget failure with an
  identical sim is usually machine load: rerun that once.

**Do NOT**
- Balance the bots or the map: report the numbers and leave them. No seed hunting.
- Change speeds, jump, jail or round time, or cash count, on either map.
- Special-case the map by name in `sim/`.
- Teach bots the garage climb, or take frames (camera checks here are numbers; PT26-4 takes the pictures).
