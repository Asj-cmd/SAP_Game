# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-18: top PROGRESS entry is PT18-6 (not a PT19 picture task), so no frames were
judged and there are no REDO items. Briefed PT19-1, PT19-2, PT19-3. Earlier planner notes are in git history. -->

## PT19-1 — Import the 20 new models

**Approach**
1. The 20 files are already copied and named in `autobuild/Incoming/sketchfab19/` (PLAN notes). Check all
   20 are there (they were at the planner's read). Downloads stays untouched. If one is missing, say which in
   `PROGRESS.md` and `BLOCKED.md` and import the rest.
2. Fetch the four Poly Haven slugs at 1k with `node autobuild/fetch_polyhaven.mjs` (shrub_03,
   shrub_sorrel_01, garden_hose_wall_mounted_01, planter_pot_clay) into `autobuild/Incoming/polyhaven/`.
3. Add one flag to `godot/tools/import_asset.gd`: `--node=<name>`, which keeps only the source nodes whose
   name (or path) contains `<name>`, so the interior doors pack can be split into one file per door (and one
   for a frame/casing if the pack has a separate one). Read the pack's node names first (a dry run prints them,
   or add the names to the `--dry` print).
4. Add a second flag: `--paint=u0,v0,u1,v1[,#rrggbb]` (repeatable, UV 0..1), applied to the written albedo
   (and flattened in the normal map): fills the rect with the given colour, or with the median of a thin ring
   around it when no colour is given. Find the badge, logo and plate areas of the car and the "US MAIL"
   lettering of the mailbox in their textures (open the albedo PNGs with Read), and paint them out. The flags
   land in `.source.json`, so `--again` reproduces it. If the text or badge is modelled geometry, not texture,
   drop those nodes with `--node` excluded instead (add `--skip-node=<name>`).
5. Import each piece with `node autobuild/import_asset.mjs <src> --out=res://art/props/sketchfab/<id>.glb
   --keep-textures [--atlas] [--max-tris=N] [--height=cm] [--yaw=deg]`, exactly as PT18-7 did. Ids below.
6. Make sure each `.glb.import` has LOD generation on and each texture `.import` is VRAM-compressed with
   mipmaps (new texture imports start uncompressed: memory note). Restore `godot/project.godot` after every
   headless `--import` (it adds the MCP autoloads).
7. Check each piece's size (printed after decimation) and look: glTF specular / clearcoat / texture-transform
   extensions may come in wrong (offset UVs, black or white). Fix with flags, not by hand.
8. Add one row per new piece to `match_level_test.gd`'s real-size table (within 10 % of a real product size,
   as PT18-7), raise `EXPECTED_CHECKS` and `autobuild/test_baseline.json`. One `ASSETS.md` row per file
   (CC BY 4.0, author, URL; Poly Haven CC0). Mark the car and mailbox rows "modified: badges / plates /
   lettering painted out" (PT19-11 uses it).
9. Shoot the picture set (below), judge, redo at most twice, then `--import`, verify, commit.

**Already decided**
- Folders: Sketchfab pieces in `godot/art/props/sketchfab/`, Poly Haven in `godot/art/props/polyhaven/`
  (PT18-7's rule). Ids: `door_interior_<a|b|c...>` (one per door in the pack; pick the plainest as
  `door_interior_a`, the one PT19-3 uses), `door_frame` if the pack has one, `doors_front_double`, `dryer`,
  `laundry_basket`, `nightstand`, `table_lamp_sf`, `floor_lamp`, `wall_mirror`, `monstera`, `microwave_sf`,
  `toaster_sf`, `wheelie_bin`, `mailbox`, `piggy_bank`, `coin_gold`, `coin_silver`, `coin_copper` (split with
  `--node`), `cardboard_boxes` (or split into `cardboard_box_<n>` if they are separate nodes), `folding_table`,
  `tree_maple`, `tree_lowpoly`, `car_silver`. The `_sf` suffix keeps the old Kenney ids free until PT19-2
  switches the theme over.
- Triangle limits (STYLE "Per asset"): every piece at most 6,000 at LOD 0, most at most 2,000. Car and both
  trees at most 6,000 (cut with `--max-tris`; the importer refuses levels that cut parts off, PT18-7). Piggy
  bank at most 6,000 (only in the ending). Coins and boxes at most 500 each. Doors at most 1,500 per leaf (32
  leaves go in the houses). If a piece cannot get under its limit without losing parts, do not import it and
  log REVIEW, as PT18-7 did.
- Textures: own textures kept (`--keep-textures`), at most 1024 px; more than 2 materials -> `--atlas`.
  The laundry basket (12 textures) is atlased.
- Real-world scale: real product sizes (dryer about 85 tall, wheelie bin about 105 tall, mailbox post about
  120 tall, interior door leaf about 200 x 80, nightstand about 55 tall, floor lamp about 160, maple tree
  about 900-1200 tall, car about 450 long). Facing baked so the front is +z.
- No collision in any file. Collision is a box in `build_house.gd` (PT18-7 rule); PT19-2 and PT19-3 place
  them.
- potted_plant_01 / 02: stay not imported (PT18-7, already REVIEW). The monstera replaces them; nothing to do
  but say so in `PROGRESS.md`.
- Mailbox: plain metal (no surname; a family surname would need a name per house). Log REVIEW.
- Car: plates blank (plain light grey, no text), badges painted in the body colour. Log REVIEW.
- Log in `DECISIONS.md`: the `--node` / `--paint` flags; the ids; the triangle cuts (REVIEW for any piece
  that loses visible detail); the mailbox and car changes (REVIEW).

**Files likely touched**
- `godot/tools/import_asset.gd`, `autobuild/import_asset.mjs` (only if the flags need passing through)
- `godot/art/props/sketchfab/*` (new files), `godot/art/props/polyhaven/*` (new files)
- `godot/tests/match_level_test.gd`, `autobuild/test_baseline.json`
- `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`
- `godot/.godot/global_script_class_cache.cfg` only via `--import` (no new `class_name` expected)

**Done means**
- All 20 Sketchfab models and the 4 Poly Haven ones imported (or the ones left out named in `PROGRESS.md`
  with the reason, REVIEW), each with `.source.json`, LODs on, textures compressed with mipmaps, under its
  triangle limit, within 10 % of real size.
- `match_level_test` passes with its new count; `autobuild/test_baseline.json` raised to match.
- Full `node autobuild/verify.mjs` run ONCE at the end, healthy (nothing is placed yet, so bot match and the
  render gate are unchanged).
- **Pictures (one set, at the end):** (1) one sheet of every new model standing on a plain floor beside a
  1.8 m figure (the dad via `--capture-figure`; check `godot/tools/prop_probe.gd` first; otherwise a scratch
  tool or `--capture-at` on a scratch scene; `godot/tools/compose_sheet.gd` to put the cells together). Each
  cell must show the whole model, the right way up, the right size next to the dad, with its own textures
  (no black, white or stretched textures). (2) A close-up of the car from the front and from the back: no
  badge, no logo, plates blank. (3) A close-up of the mailbox: no "US MAIL" text. At most two redo rounds.
  Final pictures in `autobuild/slice/pt19/PT19-1/`, every path listed in `PROGRESS.md` with what it actually
  showed.

**Do NOT**
- Place anything in the houses, the street or the ending (that is PT19-2 and PT19-3).
- Move, rename or delete the originals in `C:\Users\Jampa\Downloads`.
- Add collision to any `.glb`, or change `build_house.gd`, the level or the sim.
- Commit anything from `autobuild/Incoming/` (gitignored).
- Write a new test file; frames other than the set above; sweeps.
- Use Blender or any tool that is not already on the machine; nothing paid, nothing behind a login.

## PT19-2 — Use the new models and replace the low-poly leftovers

**Approach**
1. Read PT19-1's `PROGRESS.md` entry for the ids it actually made and any pieces it left out.
2. Inside: swap the theme's `furniture_models` entries in `godot/art/theme/default_theme.tres` (line ~707):
   `table_lamp` -> `sketchfab/table_lamp_sf.glb`, `microwave` -> `microwave_sf`, `toaster` -> `toaster_sf`,
   `plant_small` / `plant_small_2` and the Kenney floor plants -> `monstera` (scaled down for the counter ones,
   or leave the counter ones and use the monstera on floors only if it reads too big on a counter), `dryer` ->
   `sketchfab/dryer.glb`. The same ids keep the same boxes, so both houses change together.
3. New decor in `godot/tools/build_house.gd` `_furnish()` / `_dress_rooms()` (house-local, so both houses
   get it mirrored): a table lamp on the front hall console (already there: just the new model); nightstands
   and a table lamp on each; the wall mirror; the floor lamp (see "Already decided" for where).
4. Outside, in `godot/game/art/exterior_builder.gd`: `_tree` (line ~938) places the new tree models instead of
   the leaf-card crowns: maple and low-poly tree mixed, scale 0.85-1.15 and any turn, picked from a seeded
   hash of the tree's position (not a random call), so both houses and every machine draw the same. Swap
   `STREET_CARS` (line ~551) for one parked `car_silver` (the other street cars can stay Kenney only if there is
   no other model; say so in the "Still low-poly" list). Wheelie bins (two per house, beside the house by the
   side path) and the mailbox model in `_mailbox` (line ~856). Shrubs (shrub_03, shrub_sorrel_01) along the
   front of each house and planter_pot_clay pots by the front door; the hose reel on the house wall by the back
   door.
5. The yard sale in `godot/game/match/end_set.gd` (line ~296, PT17-5): the folding table instead of the
   current table, cardboard boxes around it, and the microwave, toaster and floor lamp on and beside it with
   their price tags. The "DAD - OFFERS" sign stays. Update `autobuild/ENDING_STORYBOARD.md`.
6. Rebake the house (`godot --headless --path godot --script res://tools/build_house.gd`, as PT18-8 did) and
   run `match_level_test`. Run `node autobuild/clip_audit.mjs --only=props` and fix new findings.
7. Check the render gate views on the new trees and car before verify (`node autobuild/render_stats.mjs`,
   windowed). If over, cut with LOD bias or `--max-tris` first; raise the gate only as PT18-8 did, with
   measured frame times, REVIEW.
8. Write the "Still low-poly" list (every remaining Kenney / blocky item: name and room or place) in
   `PROGRESS.md` and in `godot/PLAYTEST.md`.

**Already decided**
- No new blockers and no blocker moved. Every new piece is decor (`_decor` / `_hang`, presentation only) or
  replaces a model inside an existing box through the theme. Vaults, jail, climbable props, hiding spots and
  paths stay exactly as they are (bot match numbers should be identical: art only).
- There is no bathroom and no living room in the house (PT18-8). Do not add rooms. The wall mirror hangs
  over the master bedroom's chest of drawers (on the wall above it, mirror centre about 170 up, flush on the
  wall face), and a second one in the front hall over the console instead of the picture there. The floor lamp
  stands in the back hall in the corner by the sideboard, flush in the corner. All REVIEW, and say in
  `PROGRESS.md` that a bathroom and living room do not exist.
- Nightstands: decor, flush against the north wall, touching the bed's box on each side (west side ending at
  x 1440, east side starting at x 1680, house-local), real size (about 50 wide, 40 deep, 55 tall), a table lamp
  on each. They do not block (paths stay); log REVIEW that a body can stand in them.
- The mirror's glass is a plain light-grey, slightly metallic material (no real reflection probe: the
  Compatibility renderer and the budget).
- Trees: one model per tree slot that already exists (no new tree positions); the seeded pick is a hash of
  the slot position in house-local space, so House B's trees mirror House A's.
- The car keeps its own silver texture (no repaint through `car_mesh`'s colour).
- Low preset: add the new small decor (table lamps, nightstand lamps, toaster, microwave, mirrors, shrubs,
  pots, hose reel) to `FurnitureDresser.SMALL_DECOR` (PT18-9's rule). Nightstands and trees stay on Low.
- Log in `DECISIONS.md`: where the mirror and floor lamp went (REVIEW), the nightstands not blocking (REVIEW),
  the tree mix rule, any render gate change (REVIEW).

**Files likely touched**
- `godot/art/theme/default_theme.tres`
- `godot/tools/build_house.gd`, then the rebaked `godot/content/levels/house.tres` and the baked house scene
  (as PT18-8)
- `godot/game/art/exterior_builder.gd`, `godot/game/art/furniture_dresser.gd`
- `godot/game/match/end_set.gd`, `autobuild/ENDING_STORYBOARD.md`
- `godot/tests/match_level_test.gd` (only if the rug / prop counts it pins change), `autobuild/test_baseline.json`
- `autobuild/render_budget.json` (only if the gate must move, REVIEW)
- `godot/PLAYTEST.md`, `PROGRESS.md`, `DECISIONS.md`, `PLAN.md`

**Done means**
- `match_level_test` passes (same blocker count, 301, and zones, 18); symmetry 190/190; bot match identical to
  the last run (3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s), since nothing in the sim moved.
- `clip_audit --only=props` no new findings against the PT18-2 leftovers; `--only=ending --sizes=4,2` 0 / 0.
- Render gate passes (approach 465 / 300k, railing 280k, kitchen B 218k), or is raised with measured
  frame times, REVIEW.
- The "Still low-poly" list is in `PROGRESS.md` and `godot/PLAYTEST.md`.
- Full `node autobuild/verify.mjs` ONCE at the end, healthy.
- **Pictures (one set, at the end), `--quality=high`, windowed, clean, 1600x900, PT18-8's camera spots (the
  `room_a_*` / `room_b_*` pairs in `autobuild/views.json`, B the mirror of A):** one per changed room in each
  house: front hall (new lamp, mirror), back hall (floor lamp), kitchen (toaster, microwave, monstera),
  laundry (dryer), master bedroom (nightstands with lamps, mirror over the chest), study (table lamp), landing
  B (monstera); plus the street (the trees, the silver car, bins, mailbox), each garden (shrubs, pots, hose
  reel; same spot both houses) and the yard-sale shot. Each must show the new model in place, standing on its
  floor or top, at the right size, nothing through anything, House B the mirror of House A. At most two redo
  rounds. Final pictures in `autobuild/slice/pt19/PT19-2/`, every path in `PROGRESS.md` with what it
  actually showed.

**Do NOT**
- Add, move or resize any blocker box or zone; add rooms; touch collision or the sim.
- Move furniture out of doorways (that is PT19-3) or fix floating / overlapping pieces (that is PT19-4),
  unless a piece you placed is the problem.
- Put doors in the openings (PT19-3).
- Use `randf()` / unseeded randomness for the trees or anything else drawn.
- Bot-balance work, sweeps, new test files.

## PT19-3 — Doors and doorways

**Approach**
1. Record the doorways. In `godot/tools/build_house.gd`, every `_at(..., DOOR)` opening (the four ring
   doorways per floor, `_ring` line ~763, and the outer doors G1 front, G4 side, G5 back, U5 to the back
   stair, lines ~661-743) is also appended to a new list: one AABB per opening (the gap's width, the wall's
   thickness, floor to `HEAD`), plus its kind (interior / front / outer). Write them to a new
   `@export var doorways: Array[AABB]` on `LevelDef` (`godot/content/levels/level_def.gd`) and the kinds to a
   parallel `doorway_kinds: Array[StringName]`. Data only: the sim never reads them. Windows (`WINDOW`
   openings: U4, G2, G6) are not doorways and get no door.
2. The clear zone. Each doorway's zone is the opening's full width, 125 cm deep on both sides of the wall,
   floor to `HEAD`. In `_piece` / `_run` / `_decor` / `_hang` (and the PT6-13 dressing), refuse any blocker or
   prop whose box enters a zone: `push_error` with the piece and the doorway, so a bake fails loudly. Wall
   pieces hung above `HEAD` (valances, pictures over the opening) are allowed.
3. Fix every room in both houses: move each piece that a zone refuses (the front hall console, and whatever
   else the check finds) to a free wall, keeping PT6's rule (flush to a wall or at least 120 clear of it) and
   keeping the cash markers, the stair approaches, the safes and the pen's middle clear. Rebake.
4. Test: add rows to `godot/tests/match_level_test.gd`: for both houses, no blocker in `level.furniture` and no
   prop in `level.props` enters any doorway's zone (one row per house, or per doorway, table-driven). Raise
   `EXPECTED_CHECKS` and `autobuild/test_baseline.json`.
5. Clip audit: add the same zone check to `godot/tools/clip_audit.gd`'s props section (`_check_props`, line
   ~207: a `_prop_doorways` beside `_prop_floating`), so `--only=props` reports it.
6. The doors: new `godot/game/art/door_swinger.gd` (presentation, under `game/art`, like the rest). For each
   doorway: a frame (casing) from the doors pack if PT19-1 imported one, else three thin plain boxes in the
   theme's trim wood; and two leaves, one hinged at each jamb, each fitted to half the opening (120 x 240:
   openings are 240 wide, `DOOR` = 240, `HEAD` = 240). Interior and outer doors use `door_interior_a`; the
   front door G1 uses `doors_front_double` fitted to the whole opening (its two leaves split by `--node` in
   PT19-1, or opened as two halves).
7. Swing: each frame, read the drawn body positions (the same ones `game/art` already draws from; never sim
   state). If any body is within 150 cm of the opening's centre, the leaves open 90 degrees toward the side
   away from the nearest body; with nobody in range they close. Ease with a critically damped spring (about
   0.35 s to open, 0.6 s to close). A leaf never moves into a body: if a body is inside the quarter circle
   the leaf would sweep next, the leaf holds where it is. Pure presentation: no physics body, no collision
   shape, not in the camera's collision mask.
8. Register the door node in the match scene where the furniture and exterior are built, on host and guest
   alike (both draw from their own drawn bodies, so no network traffic).
9. Check the frame time on the render gate views (32 leaves plus frames per house pair).

**Already decided**
- Zone depth 125 cm (not 100): the user's 1.0 m is the minimum, and a 120 cm leaf swinging 90 degrees reaches
  120 cm into the room, so the zone covers the sweep. Log REVIEW.
- Every 240 opening gets two leaves (a double door), not one stretched leaf: one 240-wide leaf would sweep
  240 cm into a room. The interior leaf is fitted per-axis to 120 x 240 (wider and taller than a real door:
  the openings are sized for play). Log REVIEW.
- Escape windows, the stair openings and the street gates get no doors.
- Doors are presentation only (DECISIONS rule: presentation never writes to the sim). No `class_name`
  needed; if you add one, run `--import` before the commit.
- Moving a blocker out of a zone changes bot routes: the bot match numbers WILL move. That is expected for
  this task; the gate's stall budgets (3v3 400 s) still apply. Symmetry must stay 190/190.
- Log in `DECISIONS.md`: `LevelDef.doorways` (data only), zone depth (REVIEW), double leaves (REVIEW), each
  moved piece and where it went (REVIEW), the swing rule.

**Files likely touched**
- `godot/tools/build_house.gd`, `godot/content/levels/level_def.gd`, the rebaked
  `godot/content/levels/house.tres` and house scene
- `godot/game/art/door_swinger.gd` (new), the match scene / builder that adds `FurnitureDresser` and
  `ExteriorBuilder` (find where they are instanced)
- `godot/tools/clip_audit.gd`, `godot/tests/match_level_test.gd`, `autobuild/test_baseline.json`
- `godot/art/theme/default_theme.tres` (door model ids, if the doors go through the theme)
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- `match_level_test` passes with the new rows: no blocker and no prop inside any doorway zone, both houses.
- `node autobuild/clip_audit.mjs --only=props` reports zero doorway findings.
- Symmetry 190/190; bot match within the gate's budgets; tick budget at 3v3 at most 5 of 600 (doors cost no
  sim time); network all ok.
- Render gate passes (approach 465 / 300k, railing 280k, kitchen B 218k) with the doors in.
- Full `node autobuild/verify.mjs` ONCE at the end, healthy.
- **Pictures (one set, at the end), `--quality=high`, windowed, clean, 1600x900, the `room_a_*` / `room_b_*`
  spots in `autobuild/views.json` (B the mirror of A):** one per room in each house showing its doorways with
  their frames and closed doors and nothing standing in the zone in front of them; one door mid-swing (a body
  walking through, e.g. `--capture-follow` on a bot near a doorway, or a stand-in body placed in range); the
  front double doors from the front path. Each must show: leaves inside their frames, no leaf through a wall,
  body or furniture, the swing away from the body. At most two redo rounds. Final pictures in
  `autobuild/slice/pt19/PT19-3/`, every path in `PROGRESS.md` with what it actually showed.

**Do NOT**
- Give doors any collision, occlusion of the camera's spring arm, or any effect on movement, bots or seizing.
- Send door state over the network.
- Change wall openings, their sizes or the house layout (`HOUSE_LAYOUT.md` is the spec).
- Fix floating or overlapping pieces outside doorways (PT19-4).
- Bot-balance work, seed sweeps, new test files.
