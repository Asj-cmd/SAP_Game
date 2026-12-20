# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-20 (playtest 21): top PROGRESS entry is PT20-6 (not a PT21 picture task): no frames
judged, no REDO. Briefed PT21-1, PT21-2, PT21-3. Earlier planner notes are in git history. -->

## PT21-2 — Furniture plan, room by room

**Approach**
1. Read PT21-1's `PROGRESS.md` entry for the model names and fitted boxes.
2. Theme map (`godot/art/theme/default_theme.tres`, `furniture_models`, about lines 719-757): point the ids
   at the new models: `console` -> `console_english`, `coat_stand` -> `coat_stand_sf`, `coat_rack` ->
   `hook_rack`, `doormat` -> `welcome_mat`. Add new ids rather than repointing shared ones where a room
   needs its own: `tv_stand`, `chest_sifonyer`, `chest_dakota`, `storage_cabinet`, `bookcase_a`,
   `bookcase_b`, `bookcase_c` (pack cases), `computer`, `display_shelves` (the old `bookcase` model, kept for
   the back hall only), `dining_chair`.
3. `godot/tools/build_house.gd` `_furnish` (lines 498-592), room by room, same boxes:
   - Kitchen: the kitchen_set pieces for `kitchen_counter/sink/stove/drawers` (pick with `--node` imports of
     `kitchen_set.glb` if it is one merged mesh: re-import its parts as `kitchen_set_<part>.glb`); units that
     would stretch over about 15 % get a kitchen-set-material box (matt door, stone top, steel handle) built
     in `furniture_dresser.gd`. Four `dining_chair` decor round the table (1740, 1180, 200x140), outside its box.
   - Back hall: `sideboard` box (line 527) -> `tv_stand` with `screen` (tv.glb) decor on top; line 528 stays
     the display shelves (`display_shelves` id); `coat_rack` -> hook rack (same 16.7 wall offset, re-check).
   - Laundry: `_run([shelf_open, wardrobe])` (line 547) -> `[shelf_open, storage_cabinet]`.
   - Landing A (line 552): `bookcase_a`.
   - Bedroom: the `_run([wardrobe, bookcase])` (line 560) becomes ONE `_piece(&"wardrobe", ...)` centred on
     that wall, blocker shrunk to the wardrobe's fitted width; line 565 `sideboard` -> `chest_sifonyer`,
     with mirror, book stack and plant over/on it.
   - Study: `_run([sideboard, desk])` (line 582) -> `[desk, desk]`; `computer` decor at the east desk
     (replacing `screen`), chair stays; `desk_lamp_arm_01` + papers at the west desk; `_run([bookcase,
     shelf_open])` (line 583) -> `[bookcase_b, bookcase_c]`.
   - Landing B (line 592): `chest_dakota` with a plant and the table lamp on top.
   - Safes: `furniture_dresser.gd` `_safe` (line 955) loads `antique_iron_safe.glb` fitted to the safe's box
     instead of the drawn block, plus a plaque (about 24 x 10 cm, family colour, with the PT19-7 colour-blind
     pattern) on its door.
   - Rugs: `rug/0`..`rug/5` (`_lay` calls, about lines 634-707): replace the Kenney/drawn rug with CC0
     rugs (a Poly Haven rug model, or a drawn rug using a CC0 fabric texture via `fetch_texture.mjs`).
     `rug/family` (line 765) stays exactly as it is.
   - Plants and pictures: at most two of one plant model per floor (monstera, `potted_plant_04`, clay pot
     with `shrub_sorrel_01`); no picture design twice on one floor (`_hang` `art/N` variants).
4. Wardrobe blocker: after shrinking it, re-bake `content/levels/house.tres` (as PT20-2 did) and run the
   routes gate (`verify.mjs --quick` covers symmetry; the full verify has routes and bots). If it fails
   because of that wall: restore that wall's run as it is now, put the exact numbers in `BLOCKED.md`, do the
   rest, say so at the top of `PROGRESS.md`.
5. `clip_audit.gd` `COPY_SETS` (line 324): add `dining_chair` (if not covered), `welcome_mat`'s id
   (`doormat`) and `desk`; then the props section of the clip audit (one run, under 10 min).
6. Update the "Still low-poly" list in `PROGRESS.md` and `godot/PLAYTEST.md` (should be empty of Kenney
   furniture). Grep `res://art/props/kenney/` in the theme to prove no furniture id still points there.
7. Shoot the picture set, judge, at most two redo rounds; then verify once and commit.

**Already decided**
- New theme ids as listed above (do not repoint `bookcase` globally; rename the old use to `display_shelves`).
- Kitchen: kitchen-set pieces where they fit within about 15 % stretch, else a kitchen-set-material box. REVIEW.
- Safe plaque: brass-edged plate in the family colour with the colour-blind pattern, centred on the safe
  door at about two-thirds height. REVIEW.
- Rugs: CC0 (Poly Haven) first; a drawn rug with a CC0 texture is fine. REVIEW.
- Dining chairs are decor (no blocker), at least 2 cm clear of the table's box and the PT20-1 swing areas.
- The flat TV in the back hall is the existing `screen` (tv.glb); the study screen becomes `computer`.

**Files likely touched**
- `godot/tools/build_house.gd`, `godot/content/levels/house.tres` (re-baked)
- `godot/art/theme/default_theme.tres`
- `godot/game/art/furniture_dresser.gd` (safe, plaque, kitchen-material box, rugs)
- `godot/tools/clip_audit.gd` (`COPY_SETS`)
- `godot/tests/match_level_test.gd` (about line 142 names `kitchen_set`; update counts there if placements
  change) and `autobuild/test_baseline.json` only if a count moves
- `ASSETS.md` (any new rug/texture), `PROGRESS.md`, `DECISIONS.md`, `godot/PLAYTEST.md`, maybe `BLOCKED.md`

**Done means**
- No furniture id in `default_theme.tres` points at `res://art/props/kenney/` (rugs included, except the
  family vault rugs, which stay as drawn).
- Clip audit props section: 0 lines, copies only in the allowed sets.
- Symmetry 190/190; routes gate and bot match pass in the full verify (run once, at the end).
- Capture set (ONE, at the end): every room in both houses at PT18-8's camera spots (mirrored for B), plus a
  close-up of the computer screen (must read "THE VAULT" and a spreadsheet) and of each safe's plaque (A and
  B colours visibly different, the pattern visible). Each room frame must show the named pieces in their
  places, nothing floating, sunk or poking through a wall, no Kenney blocks. Open each with Read, describe
  what it shows in `PROGRESS.md`. At most two redo rounds. Final pictures in `autobuild/slice/pt21/PT21-2/`,
  every path listed in `PROGRESS.md`.

**Do NOT**
- Change any blocker other than the bedroom wardrobe's. No new zones, no tuning.
- Touch the two family vault rugs.
- Use the spare filing cabinet. Use the same pack bookcase twice in the study.
- Bot-balance work, sweeps, new test files. Doors and windows are PT21-3, not here.

## PT21-3 — Real doors everywhere, nothing on the outside

**Approach**
1. `godot/game/art/shell_builder.gd` `_dress_opening` (lines 491-498): stop calling `_leaves` (the green
   casements against the outside wall). Keep the sill and the casing. Delete `_leaves` if nothing else uses it.
2. `godot/game/art/door_swinger.gd`: kinds `window` (line 118, now skipped) and `outer` become a static
   sliding glass door; `interior` keeps swinging; `front` unchanged.
3. Sliding door placement: the frame centred on the opening, on the INSIDE face of the wall, its width =
   opening + one panel width each side; the two panels slid fully aside, one over the wall on each side
   of the opening, so the walkable gap is the opening's full width. Scale the model's height to the
   opening's head. Which face is inside: the room side (reuse `_outside_sign`, line 165).
4. If a panel's place on the inside face clashes with a blocker (a corner, stair, furniture box), put both
   panels on the other side (stacked, 1 cm apart); if both sides clash, drop the panels and keep only the
   frame, and list that opening in `PROGRESS.md`.
5. Interior doors open into one room only: per doorway pick the swing side (see below), set
   `door.allowed` to that side only, and make the open leaf rest flat against the inside wall of that room.
   Keep the PT20-1 swing and rest areas clear on that side (the clip audit's doors section).
6. Use `ModelLod.reduced` for the sliding door with a triangle cap like `LEAF_TRIS` (start about 400 per
   door; there are many openings), and `OUTSIDE_RANGE` for visibility.
7. Check the guest builds the same doors: `door_swinger` is built from the level on both machines; confirm
   no host-only path (`grep` its caller in `game/`).
8. Run the clip audit's doors section once (under 10 min), shoot the set, judge, at most two redo rounds,
   verify once, commit.

**Already decided**
- The sliding door is static (no animation, no collision, no sim state): presentation only. REVIEW.
- Swing side for an interior door: the side that is not a hall or landing; if both sides are rooms, the side
  whose swing and rest areas are clear; if both are clear, the larger room. REVIEW.
- Back and side doors (`outer`) and all climb-through (`window`) openings get the same sliding door; the
  front door keeps `doors_front_double.glb` unchanged.
- Nothing is drawn on the outside face of any wall except the casing and the sill nose that are there now.
- Glass uses the theme's `glass` material if the model's glass looks opaque or black on this GPU.

**Files likely touched**
- `godot/game/art/shell_builder.gd`
- `godot/game/art/door_swinger.gd`
- `godot/tools/clip_audit.gd` only if its door checks assume two-way swings
- `godot/art/props/sketchfab/sliding_glass_door*.glb` (from PT21-1; re-import only if the panels are merged)
- `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `door_swinger` prints no "cannot swing either way" line; every interior door reports one-way.
- Clip audit doors section 0 lines.
- The full verify once at the end: healthy; routes gate, symmetry 190/190, network ok (collision unchanged,
  so the bot match should be identical to PT21-2's).
- Capture set (ONE, at the end), both houses at mirrored spots: from inside and from outside, a
  climb-through opening, the back door, the side door, the front door, and an interior door open; plus one
  from the street showing no panel on any outside wall. Each must show: sliding panels over the inside wall
  with the full gap clear, nothing green standing against an outside wall, the interior door resting on the
  room side against the wall. Open each with Read and describe it in `PROGRESS.md`. At most two redo
  rounds. Final pictures in `autobuild/slice/pt21/PT21-3/`, every path listed in `PROGRESS.md`.

**Do NOT**
- Change any blocker, doorway box, zone or route. Panels carry no collision.
- Narrow any opening or let a frame or panel cross the walkable gap.
- Animate the sliding doors or add a door sim state.
- Touch furniture (PT21-2), the balcony (PT21-4), light leaks (PT21-6).
- Bot work, sweeps, new test files.
