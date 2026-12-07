# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT12-1 — Ending captions overlap

**Approach**
1. The cause is in `EndSequence._show_captions` (`godot/game/greybox/end_sequence.gd` ~l.321). The
   winners' view is already right: loss caption over shot 0, win caption over shot 1. The losers' view
   shows `_small` (the win line) from 0 s and `_title` (the loss line) from `LOSER_CAPTION_AT` at the same
   time, over both shots.
2. Make both views follow the same rule. Shot 0 (the losers' squalor set) shows the loss line in the
   loser's colour. Shot 1 (the winners' luxury set) shows the win line in the winner's colour. Both use
   the single `_title` label in the same place. Drop `_small` and `LOSER_CAPTION_AT`, and update the
   header comment (l.10-13).
3. Put the rule in a pure static function that `_show_captions` calls, for example
   `static func scene_at(at: float) -> Dictionary` returning `{shot, caption: &"loss" | &"win"}`, plus a
   static that maps a shot to the family shown (shot 0 = loser, shot 1 = winner, as in
   `greybox_main.gd` ~l.1945 `families = [lost, won]`). `won_view` stays a parameter of `begin()` (the
   jingle and the call sites use it), but it no longer changes the captions.
4. Close vs easy: replace the raid-win margin at `greybox_main.gd` ~l.1963 with the feud's bundle
   margin. That is the winner's TOTAL minus the loser's TOTAL, the same number the receipt prints
   (`banked` per raid in `MatchTally.raids()`, summed as `ResultsPanel.bill_lines` does ~l.309).
   Factor that sum into ONE static, for example `MatchTally.total_banked(raids, team) -> int`, and have
   both the receipt and the end sequence call it. If the tally has no raids, fall back to the raid-win
   margin.
5. Add `close_bundles_at_most = 4` under `[margins]` in `godot/content/end_captions.cfg` and parse it in
   `parse_captions`, keeping `close_at_most` readable for old files. A margin of 4 or less, or a negative
   one (the winner banked fewer in total), counts as close.
6. Add the table test to the existing `godot/tests/match_status_test.gd`, next to the `pick_captions`
   cases (~l.584). Ratchet the suite's baseline.

**Already decided**
- One caption per scene, same position (the `_title` label, top band, tilted word art as now), the same
  on the winner's and the loser's machine. The players' names line (`_players`) stays as it is, under
  shot 1 only.
- Close/easy rule: feud bundle margin (sum of each raid's `banked`) of 4 or less = close win / close
  loss; more = easy win / big loss. The number lives in the caption file. Log in `DECISIONS.md` as
  **REVIEW** ("replaces the raid-margin rule, CLOSE_AT_MOST, of PT6-11").
- No new network field: the tally is already the same on every machine (PT10-8).

**Files likely touched**
- `godot/game/greybox/end_sequence.gd`
- `godot/game/greybox/greybox_main.gd` (~l.1961-1973 only)
- `godot/game/greybox/match_tally.gd`
- `godot/game/greybox/results_panel.gd` (call the shared sum only)
- `godot/content/end_captions.cfg` (`[margins]` only)
- `godot/tests/match_status_test.gd`
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- A table in `match_status_test` covers both winners (team_a, team_b) × both viewers (a winner, a
  loser). At sample times in each shot (0.5, 3.9, 4.1, 9.5 s) it checks:
  - shot 0 shows the loser's family and the loss caption; shot 1 shows the winner's family and the win
    caption;
  - exactly one caption is visible at every sample;
  - the result is identical for both viewers.
- Margin cases, each picking the expected group: 0, 4, 5 and negative bundle margins, a missing
  `close_bundles_at_most` in the file, and an empty tally (falls back to the raid margin).
- `node autobuild/verify.mjs` (full, once, at the end, just before committing) is green with the new
  `match_status_test` count ratcheted.

**Do NOT**
- No frames or captures (this task is tests and numbers only).
- Do not touch the end sets, props, clips or camera: that is PT12-2.
- Do not rewrite the caption lines or the receipt layout (PT12-3).
- Do not add a new test file or a lobby/network field.
- No bot or sim work.

## PT12-2 — Ending quality

**Approach**
1. Start from `EndSet` (`godot/game/greybox/end_set.gd`: `_squalor` ~l.349, `_luxury` ~l.436, roles
   l.39-62) and the clip rows in `godot/tools/build_figure_anims.gd` (~l.96-125: `dance`, `sit`,
   `dance_seat`, `cry`, `slump` and the `arms: {cycle}` rows). Keep PT12-1's caption rule untouched.
2. Clips first. Run `node autobuild/run_tool.mjs build_figure_anims -- --list` to print every clip in
   the Quaternius Universal Animation Library (`UAL1_Standard.glb`, already on the figures' rig).
3. Map every role to a REAL library clip played as authored. For winners that means `Dance_Loop` plus
   the library's other dance, cheer or idle-talk loops if present, so no two winners match; the seated
   ones use `Sitting_*` loops. For losers: the closest library clips for sitting, slumping and crying.
4. Delete the `arms: {cycle: ...}` code-driven arm waving rows. Allowed: one STATIC held arm pose, for
   example hands on the face for the crier or a noodle cup held in one hand. It is layered on a real
   clip and never cycled by code.
5. Props: fewer and better. Use the Kenney Furniture Kit pieces already in `godot/art/props/kenney/`
   (`sofa`, `lounge_chair`, `cardboard_box`, `cardboard_box_open`, `tv_vintage`, `bear`, `bathtub`,
   `potted_plant`). Before building anything in code, check the Kenney/Quaternius zips already fetched
   under `autobuild/Incoming/` (and `kenney/` there) for a pool, a sun lounger or a bin.
6. SQUALOR becomes: the sofa, the old armchair, two boxes, the TV on a box, the bear, a bin with the
   small fire, the noodle cups and the SOLD sign. Remove the shopping cart, the floor lamp and the extra
   clutter.
7. LUXURY becomes: the pool, two loungers, the gold tub, two potted plants, two cash piles and the rain.
   Remove the third pile.
8. If no CC0 pool model exists in the local packs, build the pool as ONE clean mesh rather than five
   boxes: chamfered stone coping, lighter tiled inner walls, water 6-8 cm under the coping in the
   existing `water` material. The bin is the street's own wheelie-bin mesh (built in ExteriorBuilder,
   PT9-6) if no pack bin exists.
9. Camera: one shot per scene, each a slow straight push-in (eased, no arc, no side drift). Shot 1's
   `LUXURY_ARC` arc becomes a push-in like shot 0. Frame each so the whole family and the key props fit
   at 1600x900, with the caption band clear above their heads.
10. Clipping: add a pure static to `EndSet` that returns each prop's footprint box in the set frame. A
    table in `match_status_test` checks that every figure spot (`SQUALOR_SPOTS` / `LUXURY_SPOTS`, at the
    drawn radius) lies outside every prop it does not sit on. It also checks that every cash pile, rim
    stack and rain landing point lies outside the pool and its coping (`rain_lands_clear` exists), and
    that no bundle bottom is below the surface it rests on.
11. Log the props and clips in `ASSETS.md` and `CREDITS.md` (Kenney Furniture Kit and Quaternius UAL are
    already in CREDITS; add rows for any newly used file).

**Already decided**
- PT10-11's layout stays: losers on the pavement at the kerb outside their own railings, SOLD board in
  their lawn; winners on their back lawn by the pool. The Space-only skip after 3 s stays
  (`EndSequence.skips`).
- Clip use: only clips from the library already on the rig (UAL Standard). Do NOT retarget the
  "Animated low poly men/women" zips (different rig). If no crying clip exists, the crier sits in the
  library's sitting idle with a static hands-on-face hold and a forward head bow (static lean, no
  sine). Log the role → clip table in `DECISIONS.md` as **REVIEW**.
- Winners: four different library clips (D2's PT11-4 amendment: everyone dances, each its own way).
  If the library has fewer than four dances, a seated winner may use a seated loop and the tub winner
  the library's idle/cheer loop played in the tub.
- Pool: a CC0 model if one is already local, else one code-built mesh as in step 8. Log as **REVIEW**.
- Camera: push-in only, eased, `FOV` 50 unchanged unless framing needs it. Log the distances as plain
  decisions.
- Budgets: stay inside the P1-1 budgets in `STYLE.md` (the full verify gates the views it knows; the
  end sets are merged into one mesh per material, as now).

**Files likely touched**
- `godot/game/greybox/end_set.gd`
- `godot/game/greybox/end_sequence.gd` (camera consts and `_place_camera` only)
- `godot/game/greybox/greybox_main.gd` (`_cast_end_figure` / `_animate_end_cast`, only if roles or clips
  change)
- `godot/tools/build_figure_anims.gd`
- `godot/art/characters/figure_anims.res` (re-baked)
- `godot/tests/match_status_test.gd`
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- The `match_status_test` clip and footprint tables pass, with the count ratcheted:
  - every member of both sets has a moving clip;
  - the four winners' clips differ, and none uses an `arms: cycle` row;
  - no figure spot is inside a prop it does not sit on;
  - no bundle is in the pool or its coping.
- `node autobuild/verify.mjs` (full, once, at the end, just before committing) is green.
- **Frames, ONE set at the end** (after the re-bake, run a headless `--import` first; see memory
  "rebake needs --import"), through
  `godot --path godot -- --capture-screen=end --capture-end-view=win|lose --capture-end-at=<s>`:
  1. `--capture-end-at=2.0`, view `lose`: the losers' kerb scene. It must show the whole family in
     frame on real furniture (sofa, armchair, boxes), the SOLD sign readable, no figure inside a prop,
     and only the loss caption.
  2. `--capture-end-at=3.8`, view `win`: the same scene later in the push-in. It must show the camera
     closer, and no caption overlapping heads.
  3. `--capture-end-at=7.0`, view `win`: the winners by the pool. It must show four different poses,
     a clean pool edge with no bundle sunk into it or in the water, the loungers and tub as real
     models, and only the win caption.
  4. `--capture-end-at=7.0`, view `lose`: the same scene from a loser's machine, to prove that only one
     caption shows.
- Open each frame with Read and write what you actually see in `PROGRESS.md`. **At most one redo** of
  the views that look wrong; anything still wrong after it is written as left in `PROGRESS.md`.

**Do NOT**
- No code-driven arm cycles, no IK-animated waving.
- No sweeps, contact sheets, anim sheets, turnarounds or lineups.
- Do not change the caption rule or the caption file (PT12-1), and do not touch the results screen
  (PT12-3).
- Do not change the figures' meshes, hair or the carry pose (CarryIK), or collision, zones, the sim or
  content numbers.
- Do not copy another game's ending.
- Nothing paid or non-CC0. Do not fetch from sites that need a login.

## PT12-3 — Results screen as a printing bill

**Approach**
1. `ResultsPanel` (`godot/game/greybox/results_panel.gd`) today is one centred paper column, built by
   the pure `bill_lines()` (~l.271) with row kinds shop / header / item / mvp / rule / raid / total /
   winner. `show_for` (~l.371) is called from `greybox_main.gd` with the world, `_tally` and the lineup
   seed.
2. Split the screen in two:
   - **Right: the receipt.** CASH GRAB shop header and the date line (`meta_text`), a rule, one row per
     raid ("Raid 1 · <family>" with the winner's banked bundles at that raid's end on the right; a drawn
     raid "Raid 2 · Drawn" with "3–3"), a rule, one bold TOTAL row per family, then the red WINNER stamp
     (`UiTheme.stamp`, still in the code) at an angle over the bottom of the paper. Keep the paper,
     zigzag edges and barcode.
   - **Left: one stats card per family.** Family header in its colour, then busts made, times busted,
     rescues and MVP: the existing bill items and the `mvp_note` row, moved off the receipt.
3. Make the rows two pure statics: `receipt_rows(...)` and `stat_cards(...)`. They replace
   `bill_lines` for this screen.
4. Animation as a pure timeline. Add `static func print_steps(raid_count: int, family_count: int)
   -> Array[Dictionary]` (each `{at, kind, index}`) and `static func state_at(t, steps) -> Dictionary`
   (rows visible, each number's shown value, stamp shown, cards alpha). The panel's `_process` only
   applies `state_at(elapsed)`.
5. Order of the steps:
   - the paper slides up from below (0.5 s);
   - each raid row prints in turn (0.6 s apart), its number counting 0 → value over 0.4 s, with a
     ka-ching on each;
   - each TOTAL row counts up (0.8 s each);
   - a 0.3 s pause, then the stamp thumps down (scale 1.6 → 1.0 over 0.2 s, about -12°) with the stamp
     sound;
   - the stat cards fade in over 0.4 s.
6. Space (a fresh press, not an echo) jumps to the finished state at any time before the end. Do not
   give the buttons focus until the timeline is finished, so the first Space can never press "Another
   raid". After the finish, Space does nothing new; the buttons and Enter keep their current behaviour.
7. Sounds through `GameAudio`'s placeless sound path (`game/audio/game_audio.gd`, "a sound with no
   place", ~l.189).
8. Words: new keys in `godot/content/words.cfg`, each with a fallback in code (as PT11-6 did).
   Update the results section of `HOW_TO_PLAY.md`.

**Already decided**
- The stamp comes back: it replaces PT11-6's "WINNER: <family>" last row. The winner shows once, as
  the stamp. "DRAWN" stamp if a feud ever ends level. Log in `DECISIONS.md` as **REVIEW** (replaces
  PT11-6's no-stamp choice).
- The raid row's number is the raid winner's banked bundles at that raid's end (`banked[winner]` from
  `MatchTally.raids()`); TOTAL is the summed `banked`, as now (use PT12-1's shared
  `MatchTally.total_banked` if it exists by then).
- The date line keeps PT11-6's rule (each machine's own clock, never sent). The raids-won and MVP
  numbers come from the tally as now, so they are the same on every machine.
- Layout at 1600x900: receipt column 520 px wide, its centre about 62 % across the screen; stat cards
  360 px wide, stacked, centred about 26 % across; buttons under the receipt as now.
- Timings: constants in `results_panel.gd` (presentation, not content data).
- Sounds: first try one CC0 cash-register / till sound from OpenGameArt or a Kenney audio pack (no
  login). If that fails after two attempts, use the shipped Kenney `art/audio/sfx/cash_2.ogg` at pitch
  1.3 for the ka-ching. The stamp is `art/audio/sfx/seize_thump.ogg`. Log in `ASSETS.md` and
  `CREDITS.md`, and the choice in `DECISIONS.md`.
- Unused leftovers (`closing_line`, `receipt_lines.cfg`, `title_for`) stay in place. Note them in
  `PROGRESS.md`.

**Files likely touched**
- `godot/game/greybox/results_panel.gd`
- `godot/game/greybox/ui_theme.gd` (stamp, only if needed)
- `godot/game/audio/game_audio.gd`
- `godot/game/greybox/greybox_main.gd` (only the Space / focus handling and capture hooks)
- `godot/game/greybox/match_tally.gd` (only if the shared sum is missing)
- `godot/content/words.cfg`
- `godot/art/audio/sfx/` (new sound, if fetched)
- `godot/tests/match_status_test.gd`
- `HOW_TO_PLAY.md`, `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- A table in `match_status_test` (count ratcheted) covers:
  - receipt row order for 2 and 3 raids and for a drawn raid: shop, date, raids, TOTALs, then the
    stamp, and no stats on the receipt;
  - card contents per family (4 rows);
  - the `print_steps` order and strictly rising times;
  - `state_at` at 0, mid-raid-row (number between 0 and its value), just before and after the stamp,
    and the end;
  - the skip: after Space, `state_at` equals the finished state, with every number at its value, the
    stamp shown and the cards' alpha at 1.
- `node autobuild/verify.mjs` (full, once, at the end, just before committing) is green.
- **Frames, ONE set at the end**, through `godot --path godot -- --capture-screen=results` (add a
  `--capture-results-at=<s>` like `--capture-end-at` if the pose cannot hold mid-print):
  1. The finished screen at 1600x900. It must show:
     - the receipt on the right with the header, the raid rows, the TOTALs and the angled red stamp;
     - the two stat cards on the left, fully visible;
     - nothing overlapping or cut off, and the buttons visible.
  2. One mid-print frame, during the second raid row. It must show the paper up, the first raid row
     done, the second partly counted, and no TOTAL, stamp or cards yet.
- Open both with Read and write what you see in `PROGRESS.md`. **At most one redo.**

**Do NOT**
- Do not touch the end sequence (PT12-1 / PT12-2).
- Do not add awards, jokes or extra sentences to the receipt.
- Do not send anything new over the network.
- No new test file.
- No sweeps, and no frames beyond the two above.
- Do not change the sim or `MatchTally`'s counting rules.
- No paid or login-only sound sites.
