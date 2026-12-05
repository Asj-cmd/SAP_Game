# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT9-6 — Real cars and street

**Approach**
1. Today the only car is the menu backdrop's box car (`game/greybox/menu_backdrop.gd` `_build_car` / `_car_box`). Match streets have none. `ExteriorBuilder._street(f)` (`game/art/exterior_builder.gd`) builds the pavement / kerb / road / far pavement for both streets (`streets[0]`, `streets[1]`, so it is mirrored through `Frame.at(along, up, outward)`).
2. Fetch the CC0 packs with `node autobuild/fetch_kenney.mjs car-kit` and `node autobuild/fetch_kenney.mjs city-kit-suburban`. If the suburban kit has no street furniture, use `city-kit-roads` for lamps and signs. The tool refuses non-CC0 and writes the sha256 to `SOURCE.txt`.
3. Import with `node autobuild/import_asset.mjs <glb> --out=res://art/props/kenney/<name>.glb --units=m --pivot=base --role=prop`, as in the PT7-5 rows of `ASSETS.md`:
   - 3 or 4 cars: a sedan, a hatchback, an SUV, a van (no police car, taxi, race car or ambulance);
   - 4 to 5 street props: a street lamp, a mailbox, a wheelie bin, a fire hydrant, a low street sign.
   Map Kenney's materials to theme names (car paint, glass, tyre, chrome). Kenney's texture colours are dropped, as for the furniture.
4. Menu: the driving car becomes one of the imported cars, picked at random with a random theme paint colour, on the same lanes and timing. Delete the box car.
5. Match streets, in `_street(f)` or a small new builder it calls, so both streets get the same layout:
   - 2 parked cars along the far kerb, nose to tail with a gap, not opposite the main gate;
   - 1 more car parked on the near side, well clear of the gate path;
   - by each street's railings: 2 lamps, 1 mailbox, 2 bins and 1 hydrant on the pavement, outside the lot.
   Put them on the outdoor render layer (`OUTDOOR_LAYER`, as the yard finishes are), with no shadows if that helps the budget.
6. Merge to save draws. The approach view has only about 20 draw calls spare (the gate is 445, last measured 424). Merge all street props of one material into one mesh per street (as `ExteriorBuilder` merges its groups), or use one `MultiMeshInstance3D` per model. Target: at most +10 draw calls in `approach_from_south`.
7. Log every model in `ASSETS.md` (pack, URL, CC0 proof, sha256, flags) and the packs in `CREDITS.md`.

**Already decided**
- Cars are parked and static in matches. Only the menu car drives.
- Car paint: muted, realistic colours from the theme (`car_colours` in `ArtTheme` / `default_theme.tres`, seeded per slot, so the same on every machine and in both streets): silver, dark grey, navy, a dull red, white, beige. Log as REVIEW.
- The chosen car models and the street prop set: log as REVIEW (D2: the street is the realistic side; nothing toy-like or cartoon-coloured).
- If a pack can't be fetched, write in `BLOCKED.md` the exact page (`https://kenney.nl/assets/car-kit` or the other slug) and the folder for the zip (`autobuild/Incoming/kenney/<slug>/`, then `--zip=`). Carry on with whatever fetched; if the cars failed, keep the box car.

**Files likely touched**
- `godot/game/greybox/menu_backdrop.gd`
- `godot/game/art/exterior_builder.gd` (or new `godot/game/art/street_dresser.gd`)
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`
- new `godot/art/props/kenney/car_*.glb`, `street_*.glb` (+ `.source.json`, `.import`)
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`; maybe `BLOCKED.md`
- A new `class_name` needs a headless `--import` and its `.uid` committed.

**Done means**
- The full `node autobuild/verify.mjs`, ONCE at the end, just before the commit:
  - every suite at its pin; symmetry 190/190;
  - bot match numbers IDENTICAL to PT9-4's (3v3 team_b 217 s / 21 s stalls; 1v1 team_b 256 s / 5 s), which proves the art touched no sim;
  - net_smoke agrees;
  - the render gate passes (`approach_from_south` ≤ 445 draws and ≤ 257000 triangles, `cam_railing_backed` ≤ 436).
- ONE capture set at the end, at most one redo, 1600x900:
  - (a) the menu title screen at a moment the car is in view (or a menu frame with the car forced visible);
  - (b) `approach_from_south` (views.json);
  - (c) a chase view from the front railings looking along the street, e.g. `cam_railing_backed`;
  - (d) the same from the other house's street.
  Each must show real car shapes (wheels, windows, bodywork, not boxes) in muted colours, parked by the kerb, and lamps / bins / mailbox on the pavement outside the railings. Nothing floats, sinks into the road or stands inside the lot. Describe what each shows in `PROGRESS.md`.

**Do NOT**
- Don't give the cars or props collision, nav or zones. Don't move the railings, the lot or the street geometry. The `house.tres` bake is untouched.
- No moving traffic in matches. No paid or non-CC0 assets. Don't copy any real game's street or car designs.
- Don't add props inside the yards or the house.
- No sweeps, probes or render_stats runs beyond the gate in verify.
- No new test files (presentation is not tested).
