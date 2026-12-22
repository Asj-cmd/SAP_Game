# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 22): top PROGRESS entry is PT21-10 (not a picture task), so no frames
judged and no REDO. Briefed PT22-1, PT22-2, PT22-3. Earlier planner notes are in git history. -->

## PT22-1 — Real shoes

**Approach**
1. The two files are already copied: `autobuild/Incoming/sketchfab22/ankle_boots.glb` and `house_slippers.glb`
   (git-ignored). Open each one's node tree first: is it one shoe or a pair, and which way do the toes point?
2. Import each: `node autobuild/import_asset.mjs autobuild/Incoming/sketchfab22/<file> --out=res://art/props/sketchfab/<name>.glb`
   (1 unit = 1 cm, real size, textures at most 1024, a `ModelLod` cap). Then run a headless `--import` (node spawnSync)
   and restore `project.godot` afterwards (see the memory note on MCP autoloads). Restore the licence in `<name>.source.json` if the importer wipes it.
3. Add two keys to the furniture map in `art/theme/default_theme.tres` (next to `&"doormat"` at about line 731):
   `&"shoes/boots"` and `&"shoes/slippers"`, each pointing at its glb.
4. In `tools/build_house.gd`, replace the two `_lay(&"shoes", ...)` lines (about 770 Front Hall, 805 Back Hall)
   with the imported pair, placed at real size (not stretched into the old 60x28 box), beside the mat
   (the mats are the `_decor(&"doormat", ...)` lines at about 616/627). If the source is one shoe, place a left and a mirrored right.
5. Check the placement keeps out of the doorway zones and the door swing and rest areas. The level's
   `DOORWAY_FLAT_KINDS` don't cover shoes, so keep them clear of the doorway the same way the boxes were.
6. Re-bake the house (`house.tscn` and `content/levels/house.tres`, as earlier furniture tasks did) and check
   the resting contact (PT19-4): the soles sit on the floor, with no float and no sinking.
7. Write each model's triangle count, texture sizes and fitted box in `PROGRESS.md`. Log both files in `ASSETS.md` as CC-BY 4.0,
   "(credit: PT22-9)". Leave `_shoes` in `furniture_dresser.gd` in place, unused (nothing is deleted).

**Already decided**
- One pair per door (a left and a right side by side, toes facing the same way, about 2-4 cm apart, toes
  pointing into the room, away from the door). Boots at the front door, slippers at the back door. Log as REVIEW
  (the user said "the four box shoes", so we are going from two pairs to one; easy to add a second pair).
- The pair sits on the mat's latch side, in the spot the old boxes used, moved only as far as it must go to
  clear the swing and doorway zones.
- No collision: the shoes are dressing, as the boxes were. Collision, zones and blocker count are unchanged.
- The same placement code for both houses (House B mirrors through the usual build). No per-house numbers.

**Files likely touched**
- `godot/tools/build_house.gd` (lines ~770, ~805)
- `godot/art/theme/default_theme.tres` (furniture map ~730)
- `godot/art/props/sketchfab/ankle_boots.glb`, `house_slippers.glb` + textures, `.source.json` (new)
- `godot/content/levels/house.tres`, `godot/.../house.tscn` (re-bake)
- `ASSETS.md`, `PROGRESS.md`, `DECISIONS.md`
- maybe `godot/game/art/furniture_dresser.gd` (only if imported props need a resting rule like the doormat's at ~1028)

**Done means**
- `node autobuild/clip_audit.mjs --only=props` ends with 0 findings (about 8 min). Doors section: 0.
- Blocker and zone counts are unchanged, `match_level_test` is at its count, and symmetry is 191/191.
- The full `node autobuild/verify.mjs` runs ONCE, at the end, just before committing. If the 3v3 tick budget is the
  only fail and the bot match is identical, rerun `perf_probe` once (machine load).
- **Pictures, ONE capture set at the end:** the front hall and the back hall in House A and House B from
  the same (mirrored) spots, plus a close-up of the boots and one of the slippers. Each must show a real pair
  resting flat on the floor beside the mat, the same size as real shoes next to the doors (not tiny, not oversized),
  out of the door's path, and no box shoes left. At most two redo rounds. Save the final pictures in
  `autobuild/slice/pt22/PT22-1/` and list every path in `PROGRESS.md` with what each actually shows.

**Do NOT**
- Don't stretch the model to the old `_lay` box, and don't add collision or a blocker.
- Don't move the mats, doors, coat rack or anything else in the halls.
- Don't decimate far under the source (memory note: it deletes parts), and don't commit `autobuild/Incoming/`.
- No bot-balance work and no new test files. Don't edit CREDITS.md (that is PT22-9's job).

## PT22-2 — Stamp sync, like the newspaper

**Approach**
1. Read the newspaper's stamp first: `game/match/front_page.gd`. `STAMP_DROP` 0.12 (~line 51), `STAMP_FROM` 1.6.
   `_animate` (~493-506) sets the scale to `lerpf(STAMP_FROM, 1.0, u*u)` and the alpha to `clampf(u*3, 0, 1)`, and cues `&"page_stamp"` on the frame where u reaches 1.
2. In `game/match/results_panel.gd` make the receipt's stamp the same: `STAMP_SECONDS` 0.2 -> 0.12, the same
   u*u scale curve from 1.6, and the alpha `clampf(u*3, 0, 1)`. Drop the `STAMP_AIR_ALPHA` 0.45 cap
   (leave the const if tests read it, otherwise remove its use). The work is in `state_at` (~781), the row
   alpha (~848), `cue_time` (~756) and `cues_between` (~767).
3. The sound: the `&"stamp"` cue now plays the newspaper's entry. Either emit `&"page_stamp"` from the receipt
   or point the `&"stamp"` entry in `game/audio/game_audio.gd` (~125) at `page_stamp`'s file and dB. Do the first
   (one sound entry, as the task says). Leave the `stamp_thunk` file and entry in place, unused.
4. Keep PT21-8's rule: the sound, the first ink and the shake start on the same frame, the first frame at or after the landing.
5. Prepare it: when `show_for` (~928) opens the panel, build the stamp node (`UiTheme.stamp`, ~1046) at
   once and draw it one frame at alpha 0 (not hidden: `visible=false` skips the glyph rasterising), and make
   `GameAudio` load `page_stamp`'s stream then (its loader logs `load <file>` through `FrameLog` at ~570-578).
6. Measure: run a real match to its results screen on the GT 730M, windowed, and log every frame's delta from 0.5 s
   before to 0.5 s after the landing (`game/debug/frame_log.gd` / a small `--stamp-frame-log` flag, or `render_stats.mjs`).
   Write the numbers in `PROGRESS.md`. If any frame is over 40 ms, find the cause (glyphs, shader compile,
   stream load, end-of-match work on the same frame) and fix it, then measure once more.

**Already decided**
- The numbers: drop 0.12 s, from 1.6x, scale curve u*u, alpha min(1, 3u). Sound: `page_stamp` at -2 dB, the same
  entry as the newspaper. The shake (3 px, 0.12 s) stays. Log one DECISIONS row (not REVIEW: the user named the target).
- Space past the landing still plays no stamp sound. The till bells are unchanged.
- The measurement uses a real match end (bots, short `--team-size`), not `--capture-screen=results`'s frozen state.

**Files likely touched**
- `godot/game/match/results_panel.gd`
- `godot/game/audio/game_audio.gd` (preload / entry use)
- `godot/tests/match_status_test.gd` (`_test_stamp_sync`, new numbers at 30 and 60 FPS) + `autobuild/test_baseline.json` if the count changes
- maybe `godot/game/debug/frame_log.gd` or a debug flag for the frame log
- `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `match_status_test` passes with the stamp-sync checks updated to 0.12 s and the new alpha: at 30 and
  60 FPS there is exactly one stamp sound, on the same frame as the first ink, the first shake and full alpha.
  Its count is pinned in the test and in `test_baseline.json`.
- The frame log around the landing is in `PROGRESS.md`, with no frame over 40 ms (or the cause found and fixed, with before and after numbers).
- The full `node autobuild/verify.mjs` runs ONCE, at the end, just before committing.
- No frames, sheets, sweeps or probes for this task.

**Do NOT**
- Don't touch the receipt's layout, spacing or sizes (that's PT22-3, next).
- Don't change the newspaper. Don't delete `stamp_thunk.ogg`.
- Don't add a new test file. Don't chase sound tone, and don't go looking for other sounds.
- No captures. No bot or sim work.

## PT22-3 — Receipt, more room

**Approach**
1. Read `game/match/results_panel.gd`: `CARD_WIDTH` 540, `PAPER_MARGIN` 30, `ITEM_SIZE` 20 / `ITEM_SIZE_SMALL` 17,
   `SHOP_SIZE` 32, `STAMP_SIZE` 26, `STAMP_GAP` 82, the row builder (~289) and the layout in `show_for` (~928-1060).
2. Line spacing about 1.5x: raise each printed row's vertical separation (the VBox separation and/or the Labels'
   `line_spacing`) to about 1.5 times its current pitch.
3. A blank line between sections: add one blank spacer of one line's height at each rule and double rule. The
   sections are header / raids+feud / table / total / stamp / notes / footer. No new words.
4. Wider side margins: `PAPER_MARGIN` 30 -> 44. Slightly larger type: `ITEM_SIZE` 20 -> 22 (SMALL 17 -> 19),
   `SHOP_SIZE` 32 -> 34. Keep `RECEIPT_COLUMNS` 38 and widen `CARD_WIDTH` only as far as the larger type needs.
5. More space around the stamp: `STAMP_GAP` 82 -> about 120, centred on the gap after TOTAL.
6. Fit: at 1280x720 the paper and the buttons must be fully on screen. If they don't fit, apply ONE scale to the whole
   receipt (paper, type, stamp, teeth) so they fit. Don't cut a line or shrink the type alone. Write the scale it ended at.
7. Check 1280x720, 1366x768, 1600x900, 1920x1080, 2560x1440 and the Retina 2x scale with `node autobuild/layout_check.mjs`,
   using the longest case (a long family name, three raids).

**Already decided**
- Height grows and width stays (or only as wide as the type needs). Black ink, red stamp over the gap after TOTAL, the
  two squares, the OFL monospace, "…" for long names, the same lines and wording, the buttons unchanged (PT20-3 and PT21-7 rules).
- The numbers above are the starting point. The worker may adjust them by eye within ±10 %. Log the final
  numbers and the fit scale as one REVIEW row (a look the user will judge).
- The timings (paper, line gaps, stamp) are unchanged. PT22-2's stamp timing stays.

**Files likely touched**
- `godot/game/match/results_panel.gd`
- maybe `godot/ui/ui_theme.gd` or wherever `UiTheme.stamp` lives (only if the stamp's padding lives there)
- `godot/tests/match_status_test.gd` only if expected rows change (they shouldn't: the blank spacers are layout, not rows, unless the row list is tested)
- `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `match_status_test` is at its count (the receipt's text unchanged line for line).
- `layout_check.mjs` reports no clipping at every size listed above.
- The full `node autobuild/verify.mjs` runs ONCE, at the end, just before committing.
- **Pictures, ONE capture set at the end** (`--capture-screen=results`, as in `autobuild/logs/shoot_pt21_7.mjs`,
  finished state): the receipt at 1280x720, 1366x768 and 1920x1080, and once with a long family name
  (`--capture-family-name`) and three raids (`--capture-raids`). Each must show the whole paper and both buttons
  on screen, clearly airier spacing than PT21-7's pictures in `autobuild/slice/pt21/PT21-7/` (blank lines between the
  sections, wider margins), the stamp with clear room around it, and the long name cut with "…". At most two
  redo rounds. Save the final pictures in `autobuild/slice/pt22/PT22-3/` and list every path in `PROGRESS.md` with what each actually shows.

**Do NOT**
- Don't change any wording or the line order, and don't add or remove rows of content.
- Don't change the stamp's timing or sound (PT22-2), and don't change the buttons.
- Don't shrink the type to make it fit (scale the whole receipt instead).
- No new test files, and no menus or other screens.
