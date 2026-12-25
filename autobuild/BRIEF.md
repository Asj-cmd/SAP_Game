# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-25: the top PROGRESS entry is PT24-5, so its eight after frames were opened. The
grade is even across rooms, garden, street, menu and front page; nothing broken or unfinished, so no
REDO. (Still visible, and already under "Left" in PROGRESS: grey room walls, a vivid patchy lawn. Not a
REDO: playtest 26 says the house must not change in looks.) -->

## PT26-1 — Second map in the game

**Approach**
1. `match_level.gd`: keep `LEVEL_PATH` as it is. Add a `MAPS` list (id, name, path): `house` / "House" /
   `LEVEL_PATH`, then `suburban` / "Suburban (grey)" / `res://content/levels/suburban.tres`. Add
   `DEFAULT_MAP = 0`, an index-by-id lookup, a path-by-index lookup (unknown = House), and "is this map
   available" (`ResourceLoader.exists`). Give `MatchLevel` a `map_index` beside `bot_difficulty`.
2. `player_settings.gd`: remember the pick as `[match] map`, saved by id, the way `bot_difficulty` is
   (about lines 107, 328, 593, 649). A saved map whose file is missing plays House.
3. `game_main.gd` `_start` (line 404) and `menu_flow.gd` `_show_menu_backdrop` (line 340) load the chosen
   map. When the choice differs from the one the menu world was built from, rebuild that world.
4. `main_menu.gd`: a Map picker on the Single player card, under Team size (about line 432).
5. `lobby_panel.gd`: a Map picker beside the difficulty one (lines 216-227, 319, 411, 427): an
   `OptionButton` for the host, a plain label for guests. Add the map to the refresh key at line 411.
6. `lobby_state.gd`: version 15, one map byte straight after `bot_difficulty`; `match_link.gd` fills it in
   where it fills `bot_difficulty` (line 993).
7. Guest loading: copy the team-size path. `MatchChannel.frame_seat` gains a third int (the map), the
   guest compares it with its own in the `TAG_SEAT` branch (`match_link.gd` line 898), and rejoins through
   `MenuFlow._rejoin_at`, which then takes size and map together.
8. Host changing the map in an open lobby: see "Already decided".

**Already decided**
- The Single player card has NO difficulty picker today (difficulty is in Settings and the lobby). Put
  the map under Team size there; do not add a difficulty picker.
- Old messages: `LobbyState.decode` refuses every other version, and that stays. "A version-14 message
  gives House" therefore means: a v14 body decodes to null, and a guest that has heard no valid lobby
  state reports House. Do not write a v14 reader. Log it.
- A map byte outside the list reads as House (unlike difficulty, which clamps to the hardest). Log it.
- `frame_seat`'s map is sent as index + 1, so 0 (or a short frame) means "not said" = House.
- A guest whose build lacks the host's map fails with a clear line, like the unknown team size does.
- Host switches map in the lobby: keep the transport, the lobby and its seats. Behind `settle_bots()`,
  swap in the new `MatchLevel` (carry over crouch rule, difficulty and profile), a fresh world and a fresh
  crew; rebuild geometry and views; then send every guest a new snapshot and seat frame, so each rejoins
  through step 7 and gets its own seat back. Refused once the match has started. Log as REVIEW.
- Practice always plays House and does not touch the saved pick. A `--map=house|suburban` argument wins
  over the setting, like `--bot-difficulty=`.
- With only one map available, both pickers are hidden (there is nothing to choose until PT26-2).
- Words go through `Words.say` / `Words.fill`, with keys in `godot/content/words.cfg` near `bots_line`.

**Files likely touched**
`godot/game/match/`: `match_level.gd`, `game_main.gd`, `menu_flow.gd`, `main_menu.gd`, `lobby_panel.gd`,
`match_link.gd`, `player_settings.gd`, `words.gd`. `godot/net/`: `lobby_state.gd`, `match_channel.gd`.
`godot/content/words.cfg`. Tests: `godot/tests/lobby_test.gd`, `match_level_test.gd`,
`player_settings_test.gd`. `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`.

**Done means**
- `lobby_test`: the map round-trips for 0 and 1; an out-of-range byte reads as House; a v14 body is
  refused and the map is then House; a guest's own frame says House. `lobby_test.gd` line 287 finds the
  difficulty byte by counting back from the end (`size() - 4`): the new byte makes that 5.
- `match_level_test`: House is first and the default; id gives path; unknown id and index give House.
- A host's pick reaches the guest: the seat frame carries the map, and a guest on another map asks to
  rejoin at the host's. The setting saves and reads back, and an unknown name gives House.
- `EXPECTED_CHECKS` and `test_baseline.json` raised to match. `house.tres` has no diff.
- `node autobuild/verify.mjs`, full, once, at the end, healthy, with the house's bot match unchanged
  (3v3 team_b, 43 captures, 401 s).

**Do NOT**
- Create `suburban.tres` or a stand-in for it; that is PT26-2.
- Change `LEVEL_PATH`, or the many tools and tests that read it.
- Put the map in `MatchCommand.start`: the guest needs it before it builds its worlds.
- Add a new test file, take frames, or touch bots, tuning or modes.

## PT26-2 — Build the suburban level

**Approach**
1. Before any edit, run `build_house.gd` then `bake_blockout_headless.gd` and see whether `house.tres`
   comes back byte-identical. If it does not on untouched code, restore it with git and log that; compare
   the content (zones, blockers, props, surface) instead.
2. Write `godot/tools/build_suburban.gd` -> `godot/game/blockout/suburban.tscn`, then bake with the headless
   baker (`--scene=`, `--out=`; its `LEVEL_ID` is fixed to `house`, so add `--id=`).
3. Ground with holes: terrain in pieces round the basement and the cellar pit, top at y 300. Then the
   basement, ground floor, upstairs, stairs, garage climb, rails, fence, zones, spawns and cash.
4. Stamp House B with the house's half turn.
5. Point `symmetry_probe.gd` at a `--level=` path and get "exact" on the new file.
6. Write the route tests (below). Fix sizes only where a test proves a body cannot pass.
7. Draw it with one small plain-box builder, chosen in `GameMain._build_geometry`.

**Already decided**
- FRAME: PLAN's x and z are lot coordinates (House A's 350, 350 offset is already in them).
  `build_house.gd`'s `_place` ADDS that offset, so subtract 350 first or do not use it for House A.
- HEIGHTS: ground 300, upstairs 660, garage roof top 660, basement floor -60. Shell bottom at y -120, not
  -100: the walkable grid's layers are 30 high (`step_up_height`) from the shell's bottom, and -120 keeps
  every floor on the same phase as the house. The basement slab fills -120 to -60.
- The baker, not hand-written data, makes the zones and surface, so the content validator gates the file.
- Zones per house, priority 1, owned by the family: `garage`, `front_hall`, `kitchen`, `back_hall`,
  `landing_a`, `landing_b` HOME; `study`, `bedroom` CASH_ROOM; `jail` JAIL, y -60 to 300. Keep the
  `_a` / `_b` suffixes (`landing_b_a` and so on), as in the house. Plus `cellar`: HOME, outdoor, priority
  1, over the pit, y -60 to 300. Without it the pit belongs to nobody and nobody can be seized there.
- Four cash markers per team, two in the study and two in the bedroom, and four spawns in a row on the
  front lawn clear of the garage and front doors, so modes and the win target match the house.
- Back stairs over the jail stairs: each back-stair tread is a floating box at most 60 thick (30 step plus
  30), which leaves the 300 headroom. Do not fill under them the way `_straight_flight` does. The garage
  climb, front stairs and outside flight may be solid; the outside platform is a slab on posts, because the
  ground-floor back door (1180, 2380) opens under it.
- Stair holes: the whole footprint, grown by the body radius (20) on open sides and the foot end only, as
  `_stairwell` does. At the back landing that leaves 104 of floor between the hole (z 2261) and the wall
  face (z 2365), less the rail: put the rail tight to the hole and check that strip first.
- Rails: 100 high, 4 thick, blocking (a body can jump them; that is fine).
- Cover boxes: at most two or three per large room, 120 high (you can get onto it) or 230 (it stops you),
  none within `LevelDef.DOORWAY_CLEAR` of an opening or in the 120 at a stair's ends.
- Drawing: new `godot/game/art/plain_box_builder.gd`. A flag on `LevelDef` (default off, so `house.tres`
  does not change) says "draw plain". For such a level it replaces the shell, exterior, dresser, doors and
  floor finishes; camera bodies are still made for every blocker. Log the flag, and that this map is
  exempt from LOOK.md and the style gate.

**Files likely touched**
New: `godot/tools/build_suburban.gd`, `godot/game/blockout/suburban.tscn`,
`godot/content/levels/suburban.tres`, `godot/game/art/plain_box_builder.gd`,
`godot/tests/suburban_level_test.gd` (PLAN asks for this test). Changed:
`godot/tools/bake_blockout_headless.gd`, `godot/tools/symmetry_probe.gd`,
`godot/content/levels/level_def.gd`, `godot/game/match/game_main.gd`, `world_backdrop.gd`,
`minimap_outline.gd`, `autobuild/test_baseline.json`. Only if sharing code: `godot/tools/build_house.gd`.

**Traps found in the code**
- `WorldBackdrop.ground` draws an unbroken lawn plane at y 298.5 across the whole lot. It would cover the
  cellar pit and the jail stairwell. For this map it needs holes, or to start outside the lot.
- `WorldBackdrop.widest_blocker` takes the largest-footprint box as "the ground". With the ground in
  pieces, or a basement slab, check it still picks a box whose top is 300; otherwise say it in the level.
- `MinimapOutline.build` takes the lowest indoor zone as the ground floor, so a basement would make the
  real ground floor count as "upstairs". Take the ground from the yard zones; the house must come out the
  same. The minimap may show the basement on the ground-floor page.
- `_slab_at` cannot carry a negative x, and the gardens start at x -320.
- `WalkableSurface` links steps (30) and drops (up to 480) only, never jumps. The garage climb is NOT in it.
- A new `class_name` needs a headless `--import`; restore `project.godot` afterwards and commit the `.uid`.
  Pass the baked `surface` to test worlds, or the suite passes its 180 s limit.

**Done means**
- The new suite, both houses, one table of cases: front door to study and to bedroom by the front stairs
  and by the back stairs; outside stairs to both; jail stairs and cellar steps into the jail and back out.
  These walk the baked surface.
- The garage climb (ground, bin, shed, roof, study) is proved by driving one body with move and jump
  commands through the movement system, in both houses.
- The bake passes `ContentValidator` (the jail has two ways out); `symmetry_probe` says exact on the new
  file and on the house; `house.tres` is byte-identical (or as step 1 found).
- Every size that differs from PLAN is in PROGRESS.md and DECISIONS.md, before and after, with the reason.
- `node autobuild/verify.mjs`, full, once, at the end, healthy, house numbers unchanged.
- It is a big task: if it does not fit one session, commit the baked level with its tests first, leave
  `[~]`, and say what is left.

**Do NOT**
- Edit `house.tres`, `house.tscn`, or the house's numbers in `build_house.gd`.
- Change tuning (step, jump, drop, body size) to make a stair or the climb work: change the level's size.
- Add models, textures, doors, a balcony or a patio, or run the style gate on this map.
- Start on bots, jail behaviour or the camera (PT26-3). Take no frames.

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
