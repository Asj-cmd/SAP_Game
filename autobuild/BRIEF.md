# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 22): top PROGRESS entry is PT22-3 (a picture task). Judged its four
frames in autobuild/slice/pt22/PT22-3/: receipt_1280 (whole paper and both buttons on screen, airy rows,
blank line at each rule, the WINNER stamp alone in a wide band), receipt_1920 (same, larger, calm),
receipt_long (three raids, names cut with "…", stamp "WINNER · FEATHERSTONEHAUG FAMILY" on one line
in its box; the stamp's name is the stored name, which FamilyNames caps at MAX_TYPED when typed, so not
a missing "…"). Nothing wrong: no REDO. Briefed PT22-4, PT22-5, PT22-6. Earlier notes are in git history. -->

## PT22-4 — Same world in the menu and on the street

**Approach**
1. Read `ExteriorBuilder` around lines 755-880 (`STREET_CARS`, `ALL_CARS`, `SILVER_CAR`, `_car_paint`,
   the parked-car loop at ~853-880) and `MenuBackdrop._build_car` / `_paint_car` (`menu_backdrop.gd`
   ~195-222).
2. Cars: make ONE public way to draw a car in `ExteriorBuilder` (e.g. `static func car_node(paint_index,
   xform, theme)`) that uses `SILVER_CAR` with `car_paint.gdshader` and one const list of the four PT20-6
   paints (silver, deep blue, dark green, maroon). Every parked slot (including the "near" car at ~873
   that uses `STREET_CARS[2]`) and the menu's driving car go through it. The menu car picks
   `paints[_rng.randi() % 4]` from its fixed seed (614).
3. Delete `STREET_CARS` and `ALL_CARS` (and any other `kenney/car_*` path under `godot/game`). Leave the
   Kenney .glb files on disk. If the Sketchfab car's bounds differ from a slot's old car, keep each slot's
   centre and heading, fit by the model's own bounds (`ModelLod.bounds(SILVER_CAR)`), never stretch.
4. Exterior parity: the menu ALREADY builds the world through `main._build_geometry()`
   (`menu_flow.gd:328-360`, `game_main.gd:1325`), the same shell, `ExteriorBuilder`, dresser and
   `DOOR_SWINGER` as a match. So first MEASURE what differs: dump the node names and counts under
   `main._geometry` in the menu and at the start of a match (a temporary print or a debug flag), and diff.
   Likely suspects: the level's `SafeVariant` and `_team_size` the menu builds with (B, main._team_size),
   `PlayerSettings` small-props / LOD bias, things a match adds after `_build_geometry` (doors' light
   follow, patio/balcony/bins/mailbox if they are built outside it), and anything the menu's haze hides.
   Fix each difference so both run the same builders with the same inputs. Lights, sky, haze may differ
   only if listed in `PROGRESS.md`.
5. Tests (the PLAN asks for them, table-driven, in `match_level_test.gd`): (a) no `.gd` under
   `res://game` contains `res://art/props/kenney/car_` (read files with `DirAccess`/`FileAccess`);
   (b) the exterior part list (names and counts of `ExteriorBuilder.build(...)` output plus the doors
   and dresser parts that matter) is the same for the menu's inputs and a match's. Keep it headless
   and cheap (pass `level.surface`, see memory "suite timeout, house worlds"). Ratchet
   `autobuild/test_baseline.json` `match_level_test` to the new count.
6. Shoot the one capture set, judge, up to two redo rounds, verify once, commit.

**Already decided**
- All cars, parked and driving, are the Sketchfab silver-car model in one of the four PT20-6 paints;
  parked paints keep `_car_paint(street, slot)`'s current pick so the street doesn't reshuffle.
- The Kenney car files stay on disk, unused; record "unused" in `ASSETS.md`.
- One car function and one paint list, public on `ExteriorBuilder`; `MenuBackdrop` keeps no car logic
  beyond motion.
- Log in DECISIONS: the car unification (plain row) and any listed menu-vs-match difference you keep
  (e.g. lights/haze) as REVIEW.

**Files likely touched**
- `godot/game/art/exterior_builder.gd`
- `godot/game/match/menu_backdrop.gd`
- `godot/game/match/menu_flow.gd`, `godot/game/match/game_main.gd` (only if the parity diff finds a cause there)
- `godot/tests/match_level_test.gd`, `autobuild/test_baseline.json`
- `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `match_level_test` passes at its new pinned count, with the two new checks; grep finds no
  `kenney/car_` under `godot/game`.
- `PROGRESS.md` lists every remaining menu-vs-match difference (or "none") and the parity diff counts.
- Full `node autobuild/verify.mjs` once at the end, just before commit; render counters for approach /
  railing / kitchen B within budget (railing has only ~2.4k triangles of headroom at 277,576 / 280,000:
  the silver car may cost more than a Kenney car, so check that number).
- **Capture (one set, 1600x900, High, `--capture-clean`):** (1) the menu view of the back garden and a
  match view from the SAME camera spot; (2) the menu view of the street and a match view from the same
  spot; (3) one close shot of a car in each of the four paints (parked cars, or the menu car with four
  seeds). Each pair must show the same hedges, shrubs, doors, patio, balcony, bins, mailbox; every car
  must be the Sketchfab car, no Kenney sedan/van/SUV/hatchback anywhere. Describe each frame in
  `PROGRESS.md`. At most two redo rounds. Final pictures in `autobuild/slice/pt22/PT22-4/`.

**Do NOT**
- Delete the Kenney files, change car collision (cars are drawn only) or the street layout.
- Write a second "menu exterior" builder; the point is one code path.
- Touch the sim, bots, zones or `content/` numbers; no sweeps, no new test files.

## PT22-5 — Hedges and shrubs, take two

**Approach**
1. Read PT21-5's entries in `PROGRESS.md` (lines ~128-158) and `ExteriorBuilder._hedge` (~1197-1400:
   `HEDGE_PROFILE`, `HEDGE_STEP` 160, bulges, `HEDGE_FOOT/SIDE/UPPER`, the fringe cards from
   `hedge_fringe.gdshader`), the fence shrubs (`FENCE_SHRUBS`, ~243-300, merged per `SHRUB_CHUNK`).
2. Shoot the "before" set FIRST from the PT21-5 spots (shooter `autobuild/logs/shoot_pt21_5.mjs`,
   spots in PROGRESS line ~155; B = (7280-x, y, 3720-z)) plus a menu-view shot of the back garden.
3. Hedge outline: a bumpier top: stronger, shorter-wavelength top bulge (lumps every ~60-120 cm, ±20-25
   cm) and rounded, uneven ends/corners (taper the last section points rather than a flat end cap).
   Do it with the profile and noise, not by cutting `HEDGE_STEP` finer (triangles are the limit, see below).
4. Leaves breaking the outline: alpha-cut leaf cards (2 triangles each, the existing fringe shader or the
   shrub/tree leaf texture), along the top AND the vertical edges/ends, on street and garden hedges,
   facing mostly outward, in the hedge's own green (PT21-5's lesson: pale or evenly spaced tufts read as
   pom-poms, so vary size, spacing and tilt by the fixed seed).
5. Value range: darken the foot and the inside clearly (foot ~0.45 of the top), a lighter sunlit top
   (~1.0-1.05), a dark soil/stem strip at the base (raise `HEDGE_STRIP_ALPHA` or add a dark base band in
   vertex colour), and a low-frequency hue/value wobble along the length that is visible (±8 %).
6. Fence shrubs: per-plant scale 0.6-1.4, random yaw, some tilt (±8°), mix shrub_03 and sorrel, spacing
   jitter, so no two neighbours look alike.
7. Measure `render_stats` (counters) for approach / railing / kitchen B and Low FPS on the street views;
   on Low, fewer or no cards.
8. Shoot the "after" set from the same spots, judge, up to two redo rounds, verify once, commit.

**Already decided**
- Fixed seed (as now), both houses mirror-identical, collision/`HEDGE_HEIGHT` 380/`HEDGE_DEPTH` 160 unchanged;
  bulges never push a side inward into walkable space (keep PT21-5's outward-only sides).
- Card cap: ~600 total on High (twice PT21-5's 300), 0 on Low. Judge from the chase camera at normal
  distance, not close-ups.
- Triangle budget is the hard limit: `cam_railing_backed` is at 277,576 of 280,000. If the hedges need
  more, pay for it inside the hedge (coarser straight sides, fewer section points, cards instead of
  geometry), never by raising the budget.
- Log in DECISIONS as REVIEW: the new hedge look (update PT21-5's rows), the card counts per preset, the
  shrub variation.

**Files likely touched**
- `godot/game/art/exterior_builder.gd`
- `godot/game/art/hedge_fringe.gdshader` (check it exists; Grep `hedge_fringe`)
- `godot/tools/make_foliage.gd` (only if the leaf texture needs another variant)
- `DECISIONS.md`, `PROGRESS.md`

**Done means**
- Draw calls and triangles for approach / railing / kitchen B written in `PROGRESS.md` before and after;
  railing ≤ 280,000; Low ms on the street views not worse than PT21-10's numbers (PROGRESS ~line 56).
- Full `node autobuild/verify.mjs` once at the end, just before commit (symmetry 191/191 must hold:
  art must not change it).
- **Capture (one "before" set at the start, one "after" set at the end, same spots, 1600x900, High,
  clean):** `hedge_close`, `hedge_garden`, `street_far`, `street_corner`, `shrubs`, `shrubs_wide` in A
  and B, plus the menu view of the back garden and a match chase view of the back garden. The after set
  must show: a visibly lumpy, rounded top line against the sky; leaves breaking the top and side
  outlines; a clearly dark foot and dark soil strip, a lighter top; colour changing along the length;
  shrubs of different sizes and turns, no identical blobs. Describe each in `PROGRESS.md`. At most two
  redo rounds. Final pictures in `autobuild/slice/pt22/PT22-5/` (before in `before/`).

**Do NOT**
- Change hedge collision, the fence, the zones or the lot bounds; no bot or sim work.
- Halve `HEDGE_STEP` again (PT21-5 measured ~37k triangles for that and broke the budget).
- Use particles, a new shader model, or textures over 1024; copy a specific game's hedge look.

## PT22-6 — Doors fit their frames

**Approach**
1. Read `ShellBuilder`'s casing code (`shell_builder.gd` ~436-500: `casing_width`, `casing_depth` from
   the theme; the jambs are drawn OUTSIDE the opening, `o0 - width .. o0`), and `door_swinger.gd`
   (`FLOOR_GAP` 1.5, `HEAD_GAP` 1.0, `EDGE_GAP` 1.0, `MEET_OVERLAP` 2.0, `MEET_OFFSET` 0.6,
   `FRONT_JAMB_X` 93.2 / `FRONT_JAMB_FACE` 92.8, `_door` at ~213), and the sliding frame models.
2. Measure before changing: in the audit tool, for every doorway (interior, front, outer, sliding),
   closed, both houses, both sides: the gaps leaf-to-casing at each jamb, at the head, at the floor, at a
   meeting edge, and casing-to-wall-opening (including any see-through reveal where the casing depth or
   leaf thickness is less than the wall). Write the table in `PROGRESS.md`.
3. Fix by construction: casing inner edge = wall opening edge exactly; leaf = casing inner size minus
   at most 0.5 cm per side (e.g. `HEAD_GAP`/`EDGE_GAP` 0.4); meeting edges of double doors ≤ 0.5; the
   floor gap may stay 1.5 only if the floor gap is excluded by the task's "leaf, frame and wall" (it is a
   leaf-to-floor gap; keep it, say so). Fix any reveal by making the casing/lining cover the wall's full
   depth. The front door model's jamb cut must line up with the casing too.
4. Check the leaf still swings without clipping the casing or floor (PT20-1's swing/rest areas; the
   doors section of the clip audit must stay at 0).
5. Add the check `gaps` to `godot/tools/clip_audit.gd` (as a section next to `doors`, ~818-910) and to
   `autobuild/clip_audit.mjs`'s `toolSections`; run `--only=doors,gaps` (one run, under 10 min).
6. Shoot the one capture set, judge, up to two redo rounds, verify once, commit.

**Already decided**
- Tolerance 0.5 cm, measured closed, from both sides, every doorway, both houses; the floor gap
  (leaf-to-floor) is not part of the rule.
- Fix in the drawn geometry only: wall openings, blockers, zones and doorway sizes in the level are
  NOT changed (no rebuild/rebake of `house.tres`); the casing and leaf adapt to the opening.
- New audit section name: `gaps` (`--only=gaps`), report lines `GAP <door> <where> <cm>`, ends at
  `total=0`.
- Log in DECISIONS: the new gap constants (plain row).

**Files likely touched**
- `godot/game/art/door_swinger.gd`
- `godot/game/art/shell_builder.gd`, `godot/art/theme/default_theme.tres` (`casing_width`/`casing_depth`,
  only if needed)
- `godot/tools/clip_audit.gd`, `autobuild/clip_audit.mjs`
- `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `PROGRESS.md` has the before table and the after numbers; `node autobuild/clip_audit.mjs
  --only=doors,gaps` ends `total=0`.
- Full `node autobuild/verify.mjs` once at the end, just before commit; every suite at its count,
  symmetry 191/191.
- **Capture (one set, 1600x900, High, clean):** each kind of door (interior single, interior double if
  any, front, outer/back, sliding frame) shut, from both sides, in both houses, plus close-ups at a jamb,
  the head and a meeting edge. Each must show the leaf meeting its frame with no visible light or wall
  showing through, and the frame sitting tight to the wall opening. Describe each in `PROGRESS.md`. At
  most two redo rounds. Final pictures in `autobuild/slice/pt22/PT22-6/`.

**Do NOT**
- Change the level's openings, blockers, zones or `content/` (no rebake); doors stay drawn-only, no
  collision.
- Replace the sliding doors or add hinged outside doors (that is PT22-7).
- Add a new test file; the check lives in the clip audit.
