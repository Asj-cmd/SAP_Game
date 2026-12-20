# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-19: top PROGRESS entry is PT19-12 (not a PT20 picture task): no frames judged, no REDO.
Briefed PT20-1, PT20-2, PT20-3. Earlier planner notes are in git history. -->

## PT20-1 — Door swing areas

**Approach**
1. In `content/levels/level_def.gd`, next to `doorway_zone` / `doorway_clash` (lines 40-73), add
   `static func doorway_rest_zones(opening: AABB) -> Array[AABB]`. It returns, for each jamb and each
   face of the wall, the strip of wall the open leaf lies flat against: along the wall from the jamb
   outward by `leaf + DOORWAY_REST_MARGIN` (`leaf` = half the opening's width), out from the wall face
   by `DOORWAY_REST_DEPTH`, from the opening's base to base + `HEAD` (the opening's own height).
   That makes four boxes per opening.
2. The sweep (a): a leaf of 120 hinged at a jamb sweeps a quarter circle that lies inside the existing
   `doorway_zone` (full width x `DOORWAY_CLEAR` 125 each side). So (a) is already enforced. Add one
   `match_level_test` case that proves it (the swept corner point of each leaf is inside the zone),
   and say so in `PROGRESS.md`. Only (b), the rest strips, is new.
3. In `tools/build_house.gd` `_doorways_clear` (line 299), check `_furniture` and `_props` against the
   rest zones too. Use the same `doorway_clash` and the same flat-kind exemption (rugs and doormats pass).
   Print rest-zone clashes the way doorway clashes are printed. The build fails on any clash.
4. Run `build_house.gd` and read its clash list. Fix each clash by moving the piece. Known clash: the
   trophy shelf (`_hang(&"shelf/trophies"...)`, line 608, west wall at z 805, 170 wide, so 720-890).
   U4 spans z 410-650, so its rest strip runs to about 780. Move the shelf to the west wall between
   that strip and the study bookcase run (which starts at z 960). Centre about z 872, width 160-170,
   bottom and depth unchanged. Expected: the front-door planter pots at x 1395 / 1725
   (`_furnish`, lines 631-633) fall in the front door's outside rest strips. Move each one further out
   along the façade, mirrored about the door's centre. Fix anything else it lists the same way.
5. Rebake: `godot --headless --path godot --script res://tools/build_house.gd`, then the headless baker
   `tools/bake_blockout_headless.gd`. Blocker count (301) and zones (18) must not change. This is
   decor only: no blocker moves.
6. `tests/match_level_test.gd` `_test_doorway_zones` (line 237): add "no blocker / no prop in a rest
   strip" for both houses, plus "a planted box in a rest strip is seen". Raise the count in the test
   and in `autobuild/test_baseline.json`.
7. Clip audit (`tools/clip_audit.gd`, section `doors`, around lines 697-992): add a check of every
   level prop against every opening's rest strips, on every floor, both houses. Run it alone with
   `node autobuild/clip_audit.mjs --only=doors` (under 10 min). It must report 0 findings. Then run
   `--only=props` once, because the moved pieces may now touch something.
8. Refresh the class cache (`--import`, then restore `project.godot`'s MCP lines per memory), and take
   the pictures (below).

**Already decided**
- `DOORWAY_REST_DEPTH = 20.0`: the leaf is 4 deep, the handles reach about 11, plus margin.
  `DOORWAY_REST_MARGIN = 10.0`. Log both as REVIEW.
- Both faces of the wall count for EVERY opening, doors and walk-through windows, interior and
  exterior. Doors open either way. The shell's window leaves rest inside today and PT20-5 moves the
  climb windows' leaves outside. Covering both faces means the rule needs no change when PT20-5 lands.
  This is how it "follows wherever a leaf rests". Log as REVIEW.
- Valances (curtains, bottom at `HEAD` + 4) sit above the strip and are not clashes.
- The rule lives in `LevelDef` (data and static helpers; the sim never reads it), like PT19-3's zone.

**Files likely touched**
`godot/content/levels/level_def.gd`, `godot/tools/build_house.gd`, `godot/game/blockout/house.tscn`
(regenerated), `godot/content/levels/house.tres` (rebaked), `godot/tests/match_level_test.gd`,
`godot/tools/clip_audit.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`,
new `autobuild/slice/pt20/PT20-1/`.

**Done means**
- `build_house.gd` prints 0 pieces in a clear zone and 0 in a rest strip. 301 blockers and 18 zones
  are unchanged.
- `match_level_test` passes at its new count, pinned in `test_baseline.json`.
- `clip_audit --only=doors` shows 0 findings, including the new rest-strip lines. `--only=props` shows 0.
- The full `node autobuild/verify.mjs` runs ONCE at the end, just before the commit, and is healthy.
  The bot match must be identical (no collision moved).
- **Pictures (one set, at the end):**
  - `room_a_up_study` and `room_b_up_study` (`views.json`): the same mirrored spot in both houses,
    looking at the west wall with U4's open leaves. Each must show the trophy shelf whole on a clear
    stretch of wall, with no leaf, frame or shelf overlapping it, and the leaves flat against bare wall.
  - Every other room where something moved, in both houses: at least the front of the house with the
    planter pots beside the front door (an exterior view such as `approach_from_south`).
  - At most two redo rounds. Save the final pictures in `autobuild/slice/pt20/PT20-1/` and list every
    path in `PROGRESS.md` with what each shows.

**Do NOT**
- Move or resize any blocker, zone or doorway.
- Change `door_swinger.gd` or `shell_builder.gd`; moving the window leaves is PT20-5.
- Widen `DOORWAY_CLEAR`.
- Write a new test file.
- Start the patio, windows or copy rule (PT20-4, PT20-5, PT20-2).
- Do bot-balance work or run the full clip audit (PT20-6 runs that).

## PT20-2 — No copy-pasted furniture

**Approach**
1. Add the audit rule first, in `tools/clip_audit.gd` (section `props`). Two pieces in one room may not
   be the same model if their footprints (xz boxes) are less than 100 cm apart. Allowed sets are
   exempt. Run `node autobuild/clip_audit.mjs --only=props` to get the list before changing anything.
2. "Same model" means the same resolved model: the path in `art/theme/default_theme.tres`
   `furniture_models` when there is one, otherwise the full id with its variant. So `plant_small`,
   `potted_plant` and `plant_small_2` (all monstera) count as one. `art/0` and `art/1` count as two.
3. "One room": use the level's room boxes if `clip_audit.gd` or `LevelDef` already has them.
   Otherwise use same house, same storey and same quadrant, split at the internal walls `MID_LOW` /
   `MID_HIGH` in house-local space.
4. Change the drawn pieces in `tools/build_house.gd` `_furnish` (lines 395-485). Each blocker box and
   its height stay exactly as they are: only the model ids inside each `_run` change.
   - Laundry `_run([shelf_open, shelf_open])` (line 443) becomes `[shelf_open, wardrobe]`: steel
     shelving and a tall utility cupboard.
   - Master bedroom wardrobes (line 455) become `[wardrobe, bookcase]`: a wardrobe and a tall display
     shelf, both `TALL`. Keep `UNIT_GAP`.
   - Master bedroom dressers (line 458) become one `_piece(&"dresser", ...)` over the same rect: a long
     chest of drawers. Keep the books, plant and mirror over it; move the books if they now sit oddly.
   - Study desks (line 473) become `[dresser, desk]`: a drawer pedestal west, the desk east. The screen
     and chair (x 645) stay on the desk, and the lamp (x 360) sits on the pedestal.
   - Study bookcases (line 474, the "cube shelves") become `[bookcase, shelf_open]`.
   - Kitchen: the island's `[kitchen_drawers, kitchen_drawers]` and the counters stay. They are a
     fitted kitchen set.
5. Check `_decor`, `_hang`, `_dress_rooms` and the gardens against the new rule. Fix each finding by
   moving or swapping a dressing piece. Rerun `--only=props` until it shows 0 copy findings and
   0 other findings.
6. Rebake (`build_house.gd`, then `bake_blockout_headless.gd`). 301 blockers and 18 zones must not change.
7. Take the pictures (below). If a swapped pair looks wrong in the picture (a model badly stretched in
   its box), use the redo round to swap it for another catalogue piece. Fetch a new CC0 Poly Haven
   piece (`fetch_polyhaven.mjs`, `import_asset.mjs`, logged in `ASSETS.md` / `CREDITS.md`) only if no
   catalogue piece fits.

**Already decided**
- The allowed sets are listed once, as a const in `clip_audit.gd` (`COPY_SETS`):
  - the fitted kitchen units (`kitchen_counter`, `kitchen_sink`, `kitchen_stove`, `kitchen_drawers`);
  - dining chairs;
  - a matching pair of `nightstand` (and their `table_lamp`) either side of a bed;
  - `washer` + `dryer`.

  Log the fitted kitchen as a deliberate set in `DECISIONS.md` as REVIEW (the plan asks for it).
- The pairings above. Log them as REVIEW, as they reverse PT18-8's "two desks / two cabinets" picks
  because the user asked.
- Rugs and doormats count like everything else. Two of the same rug within 1 m would look pasted too.

**Files likely touched**
`godot/tools/build_house.gd`, `godot/tools/clip_audit.gd`, `godot/game/blockout/house.tscn`,
`godot/content/levels/house.tres`, `DECISIONS.md`, `PROGRESS.md`, new `autobuild/slice/pt20/PT20-2/`.
`autobuild/clip_audit.mjs` changes only if its output filter needs the new line kind.

**Done means**
- `clip_audit --only=props` shows 0 findings, the copy rule included. Print how many pairs it checked
  and how many it exempted as sets.
- 301 blockers and 18 zones unchanged. `match_level_test` passes at its count (the PT20-1 count).
- The full `verify.mjs` runs ONCE at the end and is healthy. The bot match must be identical.
- **Pictures (one set, at the end):** PT18-8's room views from `views.json`, in both houses (a_ and b_,
  same mirrored spot):
  - `room_*_gf_jail`: one steel shelf plus the cupboard, not two steel units;
  - `room_*_up_bedroom`: the wardrobe plus the display shelf, and one long chest;
  - `room_*_up_study`: pedestal plus desk, bookcase plus steel shelf;
  - any other room where the rule moved something.

  Each picture must show no two identical units side by side, and no visibly stretched model. At most
  two redo rounds. Save the final pictures in `autobuild/slice/pt20/PT20-2/` and list every path in
  `PROGRESS.md`.

**Do NOT**
- Change any blocker box, its height, a zone or a route.
- Merge the kitchen into one model.
- Add a test file. The rule is an audit rule; no `match_level_test` change is needed.
- Move pieces into PT20-1's rest strips. `build_house.gd`'s check will fail the build: obey it.
- Copy another game's room layouts.

## PT20-3 — Receipt: the simple layout, styled like a real till receipt

**Approach**
1. Font: download Courier Prime Regular and Bold (OFL) from `google/fonts`, `ofl/courierprime`, raw
   GitHub, no login. Put them in `godot/art/ui/fonts/` with `CourierPrime-OFL.txt`. Import them, add
   the .txt to `export_presets.cfg` include filters like the other OFL files, and log the font in
   `ASSETS.md`, `CREDITS.md` and `godot/content/credits.md` (keep those two byte-identical).
   Add `UiTheme.mono_font()` / `mono_bold()` in `game/match/ui_theme.gd`.
2. Rewrite the receipt in `game/match/results_panel.gd` to the user's layout exactly (PLAN.md
   PT20-3, lines 1677-1706). The data side is `static func bill_rows` (line 497): keep its inputs and
   change the rows it emits. The drawing side is `_build` / `_add_row` (lines 851-990): one
   monospaced line per row, labels left, numbers right.
3. Make the receipt a fixed character grid. Choose the column count from `CARD_WIDTH` (540) and the
   font size so that 38 characters fit inside the paper margins, and pad with spaces in a pure static
   function (e.g. `receipt_line(left, right, width)`). Do not use HBox columns: the receipt is built
   as lines of text.
4. Rows:
   - shop header;
   - `NEIGHBOURHOOD BRANCH`;
   - the date/time and `No.` line;
   - `SERVED BY: <local player>` and `TILL 02` (till = 1 + receipt number % 9, zero-padded; the
     same on both machines);
   - one `RAID n` line per raid (family, score in column order, m:ss from ticks);
   - `FEUD TIME`;
   - the `=` rule and the team header with the two small colour squares (PT19-7 patterns honoured);
   - `BUSTS MADE`, `RESCUES`, `TIME IN JAIL`, a rule, `TOTAL BUNDLES`, a `=` rule;
   - a gap with the red tilted WINNER stamp over it;
   - `MVP .... NAME` with dot leaders, and its counts line;
   - `BUTTERFINGERS .... NAME` and its why line (left out when nobody dropped, as now);
   - a rule, the sign-off joke (wrapped and centred), `NO REFUNDS · NO RETURNS · NO MERCY`,
     `THANK YOU FOR FEUDING`, and the barcode (`_barcode`, keep).
5. Every new word goes in `content/words.cfg`, under the existing receipt keys (lines 205-250).
   Rename or retire the PT19-8 keys that are no longer used.
6. Long family names are cut with "…" by the grid function to their column's width. Keep PT18-1's
   naming rule upstream of it.
7. Paper: off-white with faint grain (a small noise texture or shader on the card's StyleBox; ink
   pure black-ish, not grey). Keep `_torn_edge` top and bottom and `_dashed` for `-` rules. Make `=`
   rules from the same function with a double line.
8. Add table-driven checks to `tests/match_status_test.gd`, where `bill_rows` and `receipt_picks`
   are already tested. Cover: the line padding (left/right fit, exact width); "…" truncation of a long
   family name; a third raid adds exactly one line; the till comes from the match seed; SERVED BY
   takes the given local name. Raise the count in the test and in `test_baseline.json`. Update any
   existing PT19-8 cases that pinned the old layout.
9. Run `node autobuild/layout_check.mjs --screens=results` (its six sizes). It must show 0 off-screen
   or overlap problems. Then take the pictures.

**Already decided**
- Font: Courier Prime (OFL). The receipt only, not the menus or HUD. Log as REVIEW.
- Ink is #1A1A1A-ish black. Paper is off-white #F4F1E8-ish with 2-3 % grain. The stamp stays red,
  tilted about -8°, `STAMP_WIDTH` unchanged, over the gap after TOTAL BUNDLES. Log as REVIEW.
- Till number = `1 + number % 9`, shown `TILL 0n`. It comes from `receipt_picks`, so both machines
  agree. Log it.
- SERVED BY is the local player's display name in capitals, cut with "…" to fit. Bots never see the
  receipt.
- Date and time are this machine's clock at the match end (as now), formatted `19 DEC 2026  21:09`.
- Same card width, same buttons, same printing timeline (rows appear in order as now), same sounds.
- For the long-name capture: add a debug-only `--capture-family-name=<name>` next to the existing
  `--capture-results-at` in `game/debug/capture_posing.gd`. The capture already prints sample raids;
  trim them to 3 for the three-raid shot, or add `--capture-raids=3`.

**Files likely touched**
`godot/game/match/results_panel.gd`, `godot/game/match/ui_theme.gd`, `godot/content/words.cfg`,
`godot/game/debug/capture_posing.gd`, `godot/tests/match_status_test.gd`,
`autobuild/test_baseline.json`, `godot/export_presets.cfg`, `ASSETS.md`, `CREDITS.md`,
`godot/content/credits.md`, new `godot/art/ui/fonts/CourierPrime-Regular.ttf`,
`CourierPrime-Bold.ttf` and `CourierPrime-OFL.txt` (plus their `.import`), `DECISIONS.md`,
`PROGRESS.md`, new `autobuild/slice/pt20/PT20-3/`.

**Done means**
- `match_status_test` passes at its new count, pinned in `test_baseline.json`. `--check-only` is clean
  on the changed scripts.
- `layout_check --screens=results` shows 0 problems at every size.
- `credits.md` is byte-identical to `CREDITS.md`, and the font is in `ASSETS.md`.
- The full `verify.mjs` runs ONCE at the end and is healthy.
- **Pictures (one set, at the end)**, via `--capture-screen=results` at `--resolution=1366x768` and
  `1920x1080`, plus one at 1366x768 with a long family name (30+ characters), three raids and
  `--colour-patterns=on`. Each must show:
  - the user's layout line for line;
  - numbers right-aligned in straight columns;
  - monospaced black ink on grainy off-white paper;
  - only the stamp and the two squares in colour;
  - torn edges at top and bottom;
  - the long name cut with "…" and the columns unbroken;
  - the buttons as before;
  - nothing clipped at 1366x768.

  At most two redo rounds. Save the final pictures in `autobuild/slice/pt20/PT20-3/` and list every
  path in `PROGRESS.md`.

**Do NOT**
- Change the sim, the tally, the MVP/Butterfingers picks, the raid-time source (ticks) or the
  sign-off pool.
- Restyle the end sequence's newspaper or any other screen.
- Use a non-OFL or login-gated font.
- Add a new test file (the checks go in `match_status_test.gd`).
- Run sweeps or the bot match beyond the one verify.
