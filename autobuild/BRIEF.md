# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT26-4 — Playable build

**Approach**
1. First allow the pictures. In `autobuild/PROMPT.md` (testing diet: the "unless the task is ..." list and
   the "For those five" text), `autobuild/PLANNER_PROMPT.md` (sections 3 and 4) and `DECISIONS.md` (the
   "Visual work is done only when ..." line), replace the PT24 list with PT26-4 only, folder
   `autobuild/slice/pt26/PT26-4/`. Commit that as a part.
2. Give the tools that only know the house a level option, default the house: `perf_probe.gd`,
   `net_loopback.gd` and `net_lobby.gd` get `--level=<path>` (they call `MatchLevel.new()` or use
   `LEVEL_PATH`; copy how `symmetry_probe.gd` does it). `bot_match.gd` and `symmetry_probe.gd` have it.
3. `net_smoke.mjs` and `mp_cases.mjs` get `--map=<id>`, passed to the HOST process only. The guest gets no
   map flag, so the run proves that the host's pick reaches it. Matching tick hashes do not say which map was
   played: add the map id to the end line each side prints (`net_smoke.gd`, `net_case.gd`) and fail unless
   both ends report the asked map.
4. `verify.mjs --map=suburban`: only the map-dependent steps, on the new level: symmetry, bot match (3v3 and
   1v1), tick budget, network. It skips the suites, render counters and style gate. With no `--map`, verify
   does exactly what it does today.
5. Add the views below to `autobuild/views.json`, shoot them once
   (`node autobuild/verify.mjs --frames-only --views=sub_`), open every one, fix what is broken.
6. Measure frame cost on both maps, Low and High (settings below).
7. Run one two-instance case through the real lobby:
   `node autobuild/mp_cases.mjs --case=opposite_bots --map=suburban`.
8. Write the `godot/PLAYTEST.md` section. Copy the final pictures to the slice folder.
9. `node autobuild/verify.mjs --map=suburban` once, then the full `node autobuild/verify.mjs` once, one after
   the other (they share the network port). Then tick, log and commit.

**Already decided**
- Suburban budgets are a new block in `autobuild/metrics_budget.json` (for example `maps.suburban`); the
  house's numbers stay as they are, and `--update-baseline` must not touch the new block. Bot match: 3v3 with
  seed 1 needs a winner, 1v1 does not. Stall limit = the first measured value plus 15 %, rounded up. Tick
  budget: the same limit of 5 ticks over, 4v4 printed only. If 3v3 goes over, rerun that probe once (this
  laptop's load does that); if it is really over, record the measured number as this map's limit and say so
  plainly. Log as REVIEW.
- The content validator needs no new step: `suburban_level_test` passes the level through the content gate,
  and it runs in every verify.
- The clip audit is NOT run on the new map, although PLAN's notes list it: it checks dressed props, doors
  and bundles, and this map has no models or doors. Style gate: house only (already in DECISIONS PT26-2).
  Log the clip audit as REVIEW.
- Pictures come from the free camera, except two through the chase rig. Every new view carries
  `"args": ["--map=suburban"]`. Capture and net-smoke runs ignore the saved map, so house runs need no flag.
- No exe build: the user starts this copy with `play-suburban.cmd`. `autobuild/build.mjs` stays untouched.
- Fixes: only what is broken on the grey map (a hole, a box in the wrong place, z-fighting, a wrong colour, a
  view through the ground, a room too dark to read). Plain is not broken. A geometry fix goes in
  `build_suburban.gd`, then `node autobuild/build_levels.mjs suburban`.

**Pictures** (one set, up to two redo rounds, retaking only the views whose fix changed them). x, y, z in
world units; House A unless said. Coordinates come from the generator, not from a look: if a camera sits in a
wall, move it.

| view | at | look | must show |
|---|---|---|---|
| `sub_street` | 3640,700,-2500 | 3640,400,1860 | both houses, fence, gate, pitched roofs |
| `sub_a_front` | 1735,560,-400 | 1735,480,680 | open garage, front door, study window above |
| `sub_a_garage` | 1690,560,1480 | 1080,300,480 | grey room, car-sized box, open front |
| `sub_a_fronthall` | 1780,560,1480 | 2400,300,720 | blue room, front stairs |
| `sub_a_kitchen` | 1780,560,1575 | 2380,300,2340 | teal room, island, fridge, side door |
| `sub_a_backhall` | 1690,560,2340 | 1080,300,1580 | back stairs, no gap beside them |
| `sub_a_study` | 1690,920,1480 | 1080,660,720 | yellow room, desk, cash, window |
| `sub_a_landing` | 1780,920,1480 | 2400,660,720 | stair hole with low rails |
| `sub_a_bedroom` | 1780,920,1575 | 2380,660,2340 | yellow room, bed, cash |
| `sub_a_backlanding` | 1690,920,2340 | 1080,660,1580 | stair hole, rails, outside door |
| `sub_a_jail` | 2000,200,1575 | 1100,-60,2340 | red basement, cellar door |
| `sub_a_jail_stairs` | 1250,130,2350 | 1150,200,1700 | the jail stairs from their foot |
| `sub_a_yard_back` | 1900,900,3500 | 1250,400,2400 | outside stairs, platform, back door, pit |
| `sub_a_pit` | 1570,700,3400 | 1570,-60,2400 | cellar steps down to the door, no hole in the earth |
| `sub_a_climb` | 500,700,-50 | 1000,450,650 | bin, shed, garage roof |
| `sub_b_jail` | 5280,200,2145 | 6180,-60,1380 | as House A, turned |
| `sub_b_study` | 5590,920,2240 | 6200,660,3000 | as House A, turned |
| `sub_b_bedroom` | 5500,920,2145 | 4900,660,1380 | as House A, turned |

Through the chase rig (`chase` = feet, `facing`): `sub_cam_jail_stairs` chase 1180,120,1977 facing
1180,120,1000; `sub_cam_cellar` chase 1570,120,2759 facing 1570,120,3600. Each must show the body on the
steps with nothing seen through the ground. Final pictures: `autobuild/slice/pt26/PT26-4/`, every path listed
in `PROGRESS.md` with what it actually showed.

**Frame cost:** `node autobuild/render_stats.mjs --views=... --args="--quality=low"`, then `--quality=high`,
windowed, 3v3, 120 frames, as PT22-9 did. House: `approach_from_south`, `room_a_gf_kitchen`,
`room_a_up_bedroom`, `room_b_gf_kitchen`, `ext_street_along`. New map: `sub_street`, `sub_a_kitchen`,
`sub_a_bedroom`, `sub_a_jail`, `sub_a_yard_back`. Run the maps back to back; one table with frame and GPU
median, draws and triangles. The new map should cost no more than the house; if it does, say where.

**PLAYTEST.md section** (`godot/PLAYTEST.md`, short, plain words): start this copy with `play-suburban.cmd`
in the suburban folder; pick **Map > Suburban (grey)** on the Single player card or in the host's lobby
(guests see its name; everyone needs this version of the game); it is a grey test map on purpose. What to look
for: getting stuck, the stairs, reaching and leaving the jail both ways, the garage climb (bin, shed, roof,
study window; bots never use it), the camera underground, and whether 2v2 drags (three of PT26-3's four 2v2
bot matches had no winner). Say that the house is still the default.

**Files likely touched**
- `autobuild/PROMPT.md`, `autobuild/PLANNER_PROMPT.md`, `DECISIONS.md`, `PLAN.md`, `PROGRESS.md`
- `autobuild/verify.mjs`, `autobuild/net_smoke.mjs`, `autobuild/mp_cases.mjs`, `autobuild/metrics_budget.json`,
  `autobuild/views.json`
- `godot/tools/perf_probe.gd`, `godot/tools/net_loopback.gd`, `godot/tools/net_lobby.gd`
- `godot/game/debug/net_smoke.gd`, `godot/game/debug/net_case.gd`
- `godot/PLAYTEST.md` (the handout, not the root `PLAYTEST.md`)
- new: `autobuild/slice/pt26/PT26-4/*.png`
- only if a picture shows a fault: `godot/tools/build_suburban.gd`, `godot/game/art/plain_box_builder.gd`, and
  the rebuilt `godot/game/blockout/suburban.tscn` and `godot/content/levels/suburban.tres`

**Done means**
- Full `node autobuild/verify.mjs` healthy, run once at the end. The house is unchanged: 3v3 team_b, 43
  captures, 401 s, stall 30; 1v1 382 s, stall 13; `house.tres` has no diff; render counters inside their limits.
- `node autobuild/verify.mjs --map=suburban` healthy: symmetry exact, bot matches deterministic, `net_smoke`
  with and without 3 % loss agreeing on every compared tick, both ends reporting `suburban`.
- `mp_cases` `opposite_bots` with the host on Suburban reaches the results on both ends, both on that map.
- The frame cost table for both maps, Low and High, is in `PROGRESS.md`.
- All 20 pictures opened, described and saved; nothing broken left in them. If something still is, leave the
  task `[~]` and say what.
- `PROGRESS.md` says plainly what was not checked: the Map pickers on screen (not in the user's picture list),
  and two real people playing on the map.

**Do NOT**
- Change speeds, jump, jail or round time, or the bots. 2v2's draws, the bot pacing on the cellar steps and the
  dormant route variety (PT14-8) are known and logged: report, do not fix.
- Touch `house.tres`, `build_house.gd`, or the house's budgets and looks.
- Add models, textures or dressing, or raise the grey map to LOOK.md.
- Rerun `map_compare.mjs`, `camera_probe` or seed sweeps: PT26-3 has those numbers.
- Write new test files, run all nine `mp_cases`, or run two network checks at once.
- Merge or commit to `claude/autobuild-v2`, or push.
