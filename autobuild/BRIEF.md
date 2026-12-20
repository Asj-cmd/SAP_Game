# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-19: top PROGRESS entry is PT19-12 (not a PT20 picture task): no frames judged, no REDO.
Briefed PT20-1, PT20-2, PT20-3. Earlier planner notes are in git history. PT20-3 done 2026-12-20: its
section removed. PT20-4 done 2026-12-20: its section removed. -->

<!-- Planner 2026-12-20: top PROGRESS entry PT20-3; judged receipt_1366.png and receipt_1366_long.png:
layout line for line, columns straight, long names cut with "…", stamp clear of text, buttons on screen.
No REDO. Briefed PT20-4, PT20-5, PT20-6 (short: written at the usage wrap-up). -->

## PT20-5 — Windows

**Approach**
1. Read `shell_builder.gd` (about lines 19-24: exterior openings drawn as open french doors on the inside wall) and `build_house.gd` (`SILL_GROUND`/`SILL_UPPER` about lines 64-65; window openings about 779-802 and 878).
2. List every exterior opening with `LevelDef.doorway_kinds`. The `window` ones (G2, G6, U4) are climbs. Find which openings the user saw as "plain holes" from outside (the ones with no frame drawn on the outside face).
3. Every window gets an outside frame and a sill at the opening's real bottom. Never draw a sill higher than the rules allow a climb.
4. Climb windows: keep the opening fully clear. Move the leaves to the outside wall, swung flat (PT20-1's rest strips count both faces, so no rule change is needed).
5. Glass only on openings that are not a route. If every window is a route, use frames, sills and open casements only, and say so in PROGRESS.
6. Both houses, mirrored.

**Already decided:** looks only. No change to collision, zones or routes. Frame and sill use the existing trim and brick materials, no new texture. Log as REVIEW: whether any glass went in.

**Files likely touched:** `godot/game/art/shell_builder.gd`, `godot/tools/build_house.gd`, maybe `godot/game/art/exterior_builder.gd`.

**Done means:** 301 blockers unchanged, zones unchanged, the routes gate passes, the bot match is identical. Clip audit `--only=props` and `--only=doors` both give 0. Full verify once at the end. **Pictures (one set, at most two redo rounds):** each kind of window (climb window, any non-climb window) from outside and from inside, in both houses from mirrored spots. Each must show a frame and a sill, no bare brick hole, the climb opening clear with its leaves flat on the outside wall, and glass only where there's no route. Save them in `autobuild/slice/pt20/PT20-5/`.

**Do NOT:** change opening sizes, collision or doorway kinds; add a climb; touch the sim.

## PT20-6 — Street leftovers

**Approach**
1. `exterior_builder.gd` about lines 553-620: replace `STREET_CARS` slots 0 and 1 (the Kenney sedan and van) with copies of `SILVER_CAR`, drawn like the near one (`_add_single`, with its mesh LODs).
2. Find why the car reads flat white (the `car_paint` gloss path, about lines 678-704 and 800-816). Give each colour one shared glossy, slightly metallic material: deep blue, dark green, silver, maroon.
3. Check the cost against `autobuild/render_budget.json`. If FPS at Low drops, use 2 copies and the lowest LOD for the far ones.
4. The green bin by the fence: probably `team_a/yard_bin` → `compost_bin` (`art_theme.gd` about line 404). Replace it with `BIN_MODEL` (`_wheelie_bin`, about line 895), tinted green. Keep its blocker unchanged.
5. Update the "Still low-poly" list in PROGRESS.md.
6. Last step of Playtest 20: clip audit in three runs (props / other sections / ending, each under 10 minutes), plus the FPS check on High and Low (`render_stats.mjs` or `godot/tools/perf_probe.gd`: busiest room and `ext_street_along`). Low must not fall below PT19-12's table. Fix what you can and list the rest in PROGRESS.

**Already decided:** car colours as above. One material per colour. Kenney car files may stay on disk unused. Log as REVIEW: the paint values and the copy count.

**Files likely touched:** `godot/game/art/exterior_builder.gd`, `godot/game/art/art_theme.gd`, maybe `godot/game/art/furniture_dresser.gd` (compost_bin), `autobuild/render_budget.json` (only if the gate's pinned numbers move), `PROGRESS.md`.

**Done means:** the street at Low is at or under 8.4 ms frame time, the rooms are not slower than PT19-12, and the render gate passes. Clip audit: props 0, doors 0, lineup 0; bodies/bundles no worse than 11/14. The bot match is identical. Full verify once at the end. **Pictures (one set, at most two redo rounds):** the street from PT19-2's camera spot (all car copies in their colours, no Kenney van or sedan), a close-up of the car paint (glossy highlights, not flat white), and a close-up of the green wheelie bin by the fence. Save them in `autobuild/slice/pt20/PT20-6/`.

**Do NOT:** decimate the car (cuts lose its tyres and glass); change street blockers; start a new perf project beyond the check.
