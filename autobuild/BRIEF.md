# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT7-4 — Lineup timing

**Approach**
1. Read `godot/game/greybox/family_lineup.gd` (`WIDE_UNTIL` 1.5 / `OWN_UNTIL` 3.75 at ~36, the shot choice at ~162, `label()` ~311 with the `_lines` title pool, `TITLES_PATH`, `TITLE_SIZE`) and `godot/game/greybox/greybox_main.gd` around 1523-1790 (`_lineup_seconds`, `WARM_CHASE_AT`, rows built with titles, `into_shot` gestures at ~1686, `_lineup_player`).
2. Add `@export var lineup_wide_seconds: float = 2.0` to `godot/content/modes/game_mode_def.gd`, next to `first_pre_round_seconds`.
3. In the four mode files `godot/content/modes/house_{1v1,2v2,3v3,4v4}.tres`: `first_pre_round_seconds` 6.0 -> 7.0, `lineup_wide_seconds = 2.0`.
4. Raid 1 shots become two: 0 to `lineup_wide_seconds` the wide shot of both families; from there to the end of the countdown the viewer's own family close. Delete the third shot (the other family close) and its gesture timing (`into_shot[other]`). Replace the `WIDE_UNTIL` / `OWN_UNTIL` consts with values read from the mode (`world.mode`).
5. Remove the per-member title lines from the display: stop filling and showing the `_lines` pool, so each member shows only "<Role> - <name>" (the row's family name above stays). Keep the gestures of the own family.
6. Later raids (3 s countdown, own family at its spawns) keep working as they do; just no titles there either.
7. Check the feed stays hidden (`feedback.show_lines(not results and not lineup)`) and the marker triangles stay hidden during the lineup; do not change those paths.
8. Loading and warming: keep `_warmup` and `WARM_CHASE_AT` (0.6 s) running during the lineup as now; with the longer own-family shot nothing else is needed.
9. `scoring_flow_test` sets `first_pre_round_seconds` per case, so it should not need changes; if a case hard-codes 6.0 for the shipped modes, update it to 7.0. `greybox_level_test` steps by the countdown's length (PT6-9), so it follows.
10. HOW_TO_PLAY.md / PLAYTEST.md: update any "6 s lineup" wording and the titles if they are described.

**Already decided**
- Raid 1 countdown is 7.0 s = 2.0 s both families + 5.0 s own family (the user's numbers). This changes a sim number (the countdown) on purpose: bot_match regulation grows by 1 s and its timings shift by 1 s. Log in DECISIONS.md: "PT7-4 · raid 1 lineup 2 s wide + 5 s own family (`lineup_wide_seconds`, `first_pre_round_seconds` 7.0 in all four modes); the other-family close shot and the lineup titles removed · user's playtest 7 · set the numbers back in the .tres files". Not REVIEW (the user set the numbers).
- The titles are hidden, not deleted: `lineup_titles.cfg`, its picker, the `title_seed` and the family_names_test cases stay (the end sequence uses `title_seed` too, and the picker tests keep their pins). Say in PROGRESS.md that the titles are unused.
- Gestures stay for the own family. The other family has no gestures now (it is only in the wide shot).

**Files likely touched**
- `godot/game/greybox/family_lineup.gd`
- `godot/game/greybox/greybox_main.gd`
- `godot/content/modes/game_mode_def.gd`
- `godot/content/modes/house_1v1.tres`, `house_2v2.tres`, `house_3v3.tres`, `house_4v4.tres`
- `godot/tests/scoring_flow_test.gd` (only if it hard-codes 6.0 for a shipped mode)
- `HOW_TO_PLAY.md`, `PLAYTEST.md` (wording), `DECISIONS.md`, `PROGRESS.md`

**Done means**
- Every suite at its pin (no suite should shrink; ratchet only if you add a case).
- The full `node autobuild/verify.mjs`, run ONCE at the end just before committing: symmetry 190/190; bot match within its stall budgets and deterministic (numbers may move by about 1 s from PT7-2's 216 s / 255 s because raid 1 starts 1 s later; say what they became); tick budget 1v1 and 3v3 at most 5 of 600; net_smoke agrees.
- **Frames: one set at the end, at most one redo**, 1600x900, solo 3v3, `--capture-lineup=1.0,3.5,6.5 --lineup-path=...` into `autobuild/frames/pt7_4/`:
  - `lineup_1` (1.0 s): the wide shot with both families either side of the fence, each family name over its row, "RAID 1" headline; no titles, no event feed, no marker triangles.
  - `lineup_2` (3.5 s) and `lineup_3` (6.5 s): the viewer's own family close in both (the other family never close); each member labelled only "<Role> - <name>", no second title line; no feed, no markers.
  - Describe in PROGRESS.md what each frame actually shows. One redo at most.

**Do NOT**
- Do not change later raids' 3 s countdown, the lineup camera positions, the staging distances or the gestures.
- Do not delete `lineup_titles.cfg` or its tests, and do not change `LobbyState` or the wire format.
- No bot work, no sweeps, no new test files.

## PT7-5 — Member icons and end sequence quality

**Approach**
1. (a) Icons. Read `godot/game/greybox/match_hud.gd` `_strip_icon` (~421) and `strip_icon_at`; the icon shape now comes from `TeamTellOverlay.pointer(member, ...)`. Look at the existing turnaround sheets in `autobuild/slice/` (made by `autobuild/turnaround.mjs`) to see each member's real hair silhouette: dad, mom (the PT6-12 bob with blond streaks), and the children (`elder_boy`, `elder_girl`, `younger_boy`, `younger_girl`; kid swap must still pick the right one).
2. Draw each head in code as a small front-view silhouette: a blank egg (head) in the family colour plus that member's hair shape as one polygon in a dark tone, a thin charcoal edge, the cream edge for your own. Keep it a const table of points per member id in `match_hud.gd` (no new `class_name`: avoids the `--import` step).
3. Keep the states on top exactly as now: carrying = banknote badge over the head; jailed = faded with the seconds under it.
4. Raise `STRIP_RADIUS` from 7 to about 11 (22 px heads) and re-check `strip_icon_at` spacing and the dark plate behind the strip, so 4 icons per family do not crowd the cash bar or the names.
5. If, in the frame, the heads are still not readable as four different people, remove the icons (keep only the states as a plain dot row) and say so in PROGRESS.md, as the task allows.
6. (b) End sequence. Read `godot/game/greybox/end_set.gd` (`SQUALOR_ROLES`, `LUXURY_ROLES`, `dress_role` ~134, `_squalor` ~201, `_luxury` ~266), `greybox_main.gd` ~1792-2070 (the cast, `_end_attach*`, the clip table with `shiver`) and `godot/game/greybox/end_sequence.gd` (caption sizes `TITLE_SIZE` 50, `SMALL_SIZE` 30, `PLAYERS_SIZE` 24; `_show_captions`).
7. Cast: no head-in-a-box. The losers' dad sits on an upturned cardboard box, visible from the knees up. Add a `sit` clip to `godot/tools/build_figure_anims.gd` from a UAL sitting idle clip (list the clip names in the UAL zip in `autobuild/Incoming/` first); the old `sit` tipped legs-up in PT6-11, so check the root/hips rotation and use `no_lift` if needed. If two attempts still tip it over, use `crouch_idle` sat on the box instead and say so. Mom and slot 3 shiver, slot 2 sips (cup on hand_r) as now; the winners dance / hold cash overhead / lounge / tub as now, all as the real animated figures in their outfits.
8. Props: replace the crudest primitive props with Kenney **Furniture Kit** pieces, which is already fetched (`autobuild/Incoming/kenney/furniture-kit/`, the pack the house uses): open/closed cardboard boxes, a trash can for the bin fire, lounge chairs for the loungers, a bathtub for the tub, plants if useful. Import through `godot/tools/import_asset.gd` into `godot/art/props/kenney/` with a `.source.json` each, like the existing ones; the theme materials apply. Keep primitives only for what the pack lacks (pool, shopping cart, noodle cups, fire cones, smoke, FOR SALE sign), and tidy their proportions.
9. Captions: smaller (about title 34, small 22, players 18) and placed in a top band (inside the top ~20% of the screen) with the players' line on the bottom edge, so neither covers the figures. Losers' view keeps the two stacked lines, both inside that band.
10. Log each new asset in `ASSETS.md` (and `CREDITS.md` if the pack is not already credited).

**Already decided**
- Head icons are drawn in code from a point table per member id; no new texture, no new `class_name`. Size about 22 px. Log in DECISIONS.md as REVIEW: "PT7-5 · family strip shows small front-view heads with each member's hair silhouette in the family colour, replacing the map shapes · REVIEW".
- The map pointers (`TeamTellOverlay.pointer`) on the Tab map keep their shapes; only the HUD strip changes.
- Props from Kenney Furniture Kit only (one pack beats two, DECISIONS P3-1); no Quaternius props unless the kit has no fitting piece. Textures dropped, theme materials, as for every import.
- D2 still holds: blank faces, no confetti or particles; the bin fire and cash rain stay as they are (allowed only here).
- Sequence length (10 s), shot timing, camera paths, caption groups and the caption files stay as they are; only size and placement change.
- Log in DECISIONS.md: "PT7-5 · end sequence uses the animated figures (losers' dad sits on a box, `sit` clip re-baked) and Kenney Furniture Kit props; captions smaller, in a top band · REVIEW".

**Files likely touched**
- `godot/game/greybox/match_hud.gd`
- `godot/game/greybox/end_set.gd`
- `godot/game/greybox/end_sequence.gd`
- `godot/game/greybox/greybox_main.gd` (end cast, clip table)
- `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.res` (re-baked, if `sit` is added)
- `godot/art/props/kenney/*.glb` + `*.source.json` (new)
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`

**Done means**
- Every suite at its pin (this is presentation only; no suite should change).
- The full `node autobuild/verify.mjs`, run ONCE at the end just before committing: symmetry 190/190; bot match identical to the run before (presentation only); tick budget 1v1 and 3v3 at most 5 of 600; net_smoke agrees; render draws for approach / railing / kitchen within a few of 436 / 387 / 329 (the end props are built only during the sequence).
- **Frames: one set at the end, at most one redo**, 1600x900, 4v4 solo (so all four roles show), into `autobuild/frames/pt7_5/` (copy `autobuild/frames/pt6_11/shoot.mjs`):
  - `strip.png`: play, with `--capture-stage=jail:team_a:1,carry:team_b:0`: both family strips as heads; dad, mom and the two children each tell apart by hair; the jailed one faded with seconds; the carrier with the banknote badge; your own with the cream edge; nothing overlaps the bar or names.
  - `end_squalor.png` (`--capture-screen=end --capture-end-view=win --capture-end-at=1.5`): the losers as real figures: dad sitting on a box (seen from the knees up, not tipped over), mom and slot 3 shivering, slot 2 with a cup; Kenney boxes and trash-can fire; caption small, in the top band, not over any figure.
  - `end_luxury.png` (`--capture-end-at=7.0`): dancing dad, mom with cash overhead, a figure on a Kenney lounge chair, the tub figure; cash rain; small caption on top, players' line on the bottom edge.
  - `end_squalor_lose.png` (`--capture-end-view=lose --capture-end-at=3.0`): both stacked captions inside the top band, the scene clear.
  - Describe in PROGRESS.md what each frame actually shows. One redo at most.

**Do NOT**
- Do not change the sim, collision, zones, LevelDef or anything in `content/` tuning; the end sets stay built at start and freed at stop.
- Do not add particles, lights, confetti or faces; do not change the sequence's length or camera paths.
- Do not fetch new packs if the Furniture Kit covers it; never use anything with an unclear licence.
- Do not restyle the fonts or word art (PT7-6).
- No bot work, no sweeps, no new test files.
