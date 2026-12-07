# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT11-3 frames checked by the planner 2026-12-06: `lineup_1` has textured, mottled lawn on both sides
with soft mowing bands, the paving path across both yards and clean fence shadows; `zoom_lineup_table`
shows the same lawn grain under the green table with its shadow on it; `menu` and `end_winners` show
even textured lawn. No REDO.)

## PT11-4 — Ending animations

**Approach**
1. Run `node autobuild/run_tool.mjs build_figure_anims -- --list` once to see which clips
   `UAL1_Standard.glb` really has (in `autobuild/Incoming/x/Universal Animation Library[Standard]/Unreal-Godot/`).
   Only `Dance_Loop` is in use so far; expect no second dance and no crying clip in this pack.
2. Add new rows to `CLIPS` in `godot/tools/build_figure_anims.gd` and new arm poses in its
   `_arm_poses` (the `arms` keys `[[t, pose], ...]` already exist for this). Four winner clips, all different:
   - `dance`: dad's, as today (`Dance_Loop`).
   - `carry_dance`: the cash-overhead winner. Bundle held overhead, legs and pelvis bouncing from a
     loop that is NOT `Dance_Loop` (pick from `--list`: a jog or an idle-talk loop, for example). Use
     `"carry": true` so CarryIK (PT11-1) keeps the palms under the bundle; it solves while any `carry_*` clip plays.
   - `dance_seat`: the armchair winner. `Sitting_Idle_Loop` with `rest_fill` and keyed arms: alternate
     two-hand "raise the roof" pumps, about 2 per second.
   - `dance_tub`: the winner in the gold tub. A standing body with keyed arms swinging side to side
     overhead, plus a hip sway.
3. Two or three loser clips:
   - `cry` (slot 3, on a box): the sit body, both hands to the face (new pose `hands_face`), with a
     fast small shoulder shake. Keyed arm poses about 0.12 s apart, or a per-frame clavicle wobble in
     `_animate_end_cast`.
   - `slump` (slots 0 and 1): the sit body, arms hanging between the knees, a slow breathing dip.
   - `poke_noodles` (slot 2, today's `sip`): a looping keyed jab of one hand down at the cup, which
     replaces the one-shot `interact`.
4. Rebuild the library, then run a headless `--import` (memories: a rebake needs the import before
   frames are shot).
5. In `godot/game/greybox/end_set.gd`, set `SQUALOR_ROLES` / `LUXURY_ROLES` and `clip_for` to the new
   clips. Roles stay per slot.
6. In `godot/game/greybox/greybox_main.gd` `_cast_end_figure`, the seat fitting checks
   `clip == &"sit"`. Seated roles (box, armchair, lounge) must still measure with the `sit` clip, then
   play their own clip: test "this role sits", not the clip name.
7. Hip sway or bob for the standing dancers can be procedural on the holder in `_animate_end_cast`, as
   `&"box"` and `&"shiver"` already do. Presentation only.
8. Log the new clips and their sources (UAL1 clip names + "keyed arm poses, made here") in `ASSETS.md`.

**Already decided**
- Four winner clips, one per slot: `dance`, `carry_dance`, `dance_seat`, `dance_tub`. The props stay
  where they are (armchair, tub, cash pile). Nobody stands still.
- The younger child in the losers' slot 3 cries. The others slump, and the slot-2 member pokes the
  noodles. The fire and the props stay.
- The clips are made from UAL1 clips plus keyed arm poses in the tool. Nothing is downloaded. If
  `--list` shows a usable second dance, use it for `carry_dance` or `dance_tub` instead of keyed arms.
- **REVIEW** in `DECISIONS.md`: D2 says "no expressive acting". The end sequence is the exception
  (dances, crying), like PT6-11's cash rain. Add this as an amendment line on D2.
- Never played in a match. The match clips stay as they are.

**Files likely touched**
- `godot/tools/build_figure_anims.gd`
- `godot/art/characters/figure_anims.res` (rebuilt)
- `godot/art/characters/figure_anims.json` (if the tool writes it)
- `godot/game/greybox/end_set.gd`
- `godot/game/greybox/greybox_main.gd` (`_cast_end_figure`, `_animate_end_cast`)
- `godot/tests/match_status_test.gd`
- `ASSETS.md`, `DECISIONS.md`

**Done means**
- A new case in `match_status_test`:
  - for every role in `SQUALOR_ROLES` and `LUXURY_ROLES`, `EndSet.clip_for(role)` exists in the
    shipped `figure_anims.res`, loops, and is not still (some bone track has two keys that differ);
  - the four luxury clips are pairwise different names;
  - exactly one squalor role maps to `cry`.
- Ratchet the pinned count.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: every suite at its pin,
  symmetry 190/190, bot match / net unchanged (nothing here touches the sim).
- **Frames, one set at the end** (after `--import`), through
  `--capture-screen=end` (`--capture-end-view=win`):
  - losers at `--capture-end-at=1.5` and `=3.0`: one figure with both hands at the face, others slumped
    or reaching to the cup;
  - winners at `--capture-end-at=6.0` and `=8.0`: four visibly different poses, which change between
    the two times (nobody in the same pose twice), the bundle on the cash winner's palms, nobody
    standing with arms at the sides.
- Open each frame with Read and write in `PROGRESS.md` what it shows. At most one redo.

**Do NOT**
- Don't download packs, and don't use paid or unclear-licence clips.
- Don't change match clips, the sim, collision, camera paths or the caption code.
- Don't add faces or expressions on the head (D2: faces stay blank).
- No sweeps, no new test files, no anim contact sheets beyond the one frame set.
- Don't rework the props or the set layout (PT10-11 did that).

## PT11-5 — Ending captions

**Approach**
1. Rewrite `godot/content/end_captions.cfg`: four groups, exactly 15 lines each. Keep every line the
   user gave in PLAN.md PT11-5, word for word. Write the rest at the same level and cut weaker ones of
   your own. Change the comment at the top to say the placeholder is `{family}`.
2. Placeholder: `EndSequence.pick_captions` (`godot/game/greybox/end_sequence.gd` ~l.282) replaces
   `{family}` and also the old `{name}`, so an older edited file still works.
   - `{family}` fills with the display name as today ("Green Family" → "The Green Family renamed the dog...").
   - Lines with no placeholder (e.g. "Mom now answers the phone...") are fine.
3. Replace `BUILT_IN` in `end_sequence.gd` with 3 lines per group taken from the new file, so the
   fallback matches the new tone.
4. Update `HOW_TO_PLAY.md` where it explains the caption file (`{name}` → `{family}`).
5. Table test in `godot/tests/match_status_test.gd`, next to the existing caption cases (~l.537):
   - the shipped file has 15 lines per group;
   - every line filled with a long name (e.g. "Featherstonehaugh Family") has no `{` left;
   - every filled line fits the caption box at 1600x900. The box is 1600 − 2×`CAPTION_SIDE` = 1280 px
     wide. Measure with the `UiTheme.HUD_BIG` font at `TITLE_SIZE` 40: the one-line width must be at
     most 2 × 1280 × 0.9, so it wraps to at most 2 lines. Use `Font.get_string_size`. If font metrics
     are zero headless, fall back to a cap of 95 characters and say so in PROGRESS.md.
   - Update the existing caption cases that expect `{name}` or the old line counts.

**Already decided**
- Placeholder `{family}`, with `{name}` still accepted.
- 15 per group. `close_at_most = 1` unchanged.
- The worldwide rule:
  - no "HOA", no "two-ply", no named currency, no first names (drop "Gary"), no brands, shows,
    sports or holidays tied to one country;
  - "pavement", not "sidewalk", as in the user's lines;
  - no swearing.
- Style: the newly rich showing off, petty neighbour rivalry, family dynamics. Deadpan, one or two
  short sentences, under ~90 characters with the name filled.
- Not REVIEW: the user wrote the standard. Log one line in the DECISIONS log (placeholder change).

**Files likely touched**
- `godot/content/end_captions.cfg`
- `godot/game/greybox/end_sequence.gd`
- `godot/tests/match_status_test.gd`
- `HOW_TO_PLAY.md`, `DECISIONS.md`

**Done means**
- The caption test passes with 15 / 15 / 15 / 15 and no line over the width. Ratchet the pinned count.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing.
- **Frames, one set at the end: the end card with three captions**, through `--capture-screen=end`:
  - `--capture-end-view=win --capture-end-at=1.5`: the losers' caption over the kerb shot;
  - `--capture-end-view=win --capture-end-at=7`: the winners' caption;
  - `--capture-end-view=lose --capture-end-at=7`: the small winners' line over the big losers' line.
- Each frame must show a new line (not one of the old ones), the family name filled, at most 2 lines,
  not covering the figures' heads, and nothing cut off at the edges.
- Open each frame with Read and write in `PROGRESS.md` what it shows. At most one redo.

**Do NOT**
- Don't change caption size, position, tilt or font (PT7-5 / PT8-4 settled them). Only shorten a line
  if one doesn't fit.
- Don't change the receipt's `receipt_lines.cfg` or the lineup titles.
- No local slang, real people or brands.
- Don't touch the end-sequence animations (PT11-4) or the sim.

## PT11-6 — Receipt order

**Approach**
1. In `godot/game/greybox/match_tally.gd` `_raid_result`, also record each family's banked count at
   the raid's end: `&"banked": {team_id: world.score_for(team_id)}`. `raids()` already returns these dicts.
2. In `godot/game/greybox/results_panel.gd`, remove the rubber stamp title and the winner-colour band
   from the top (`_ready`: `UiTheme.stamp(_title, ...)`, `_band`). The shop header goes there instead:
   **CASH GRAB** in the display font, plain ink, then one small line with the date and time and the
   raid count ("06 Dec 2026 · 18:42 · 3 raids"). A dashed rule under it.
3. Extend `bill_lines` (keep it a pure function) to return, in this order:
   - a shop-header row;
   - per family: the header, the 4 items, MVP;
   - a rule, then the raid rows;
   - a rule, then one `ROW_TOTAL` per family ("TOTAL", "N bundles"), bold;
   - one `ROW_WINNER` ("WINNER: <family>", in the winner's colour, bold) as the last row.
   - The barcode stays under the paper column, after the winner row.
4. Pass the date/time text and the winner into `bill_lines` as arguments, so the test is
   deterministic. `show_for` builds the text with `Time.get_datetime_dict_from_system()`.
5. `TOTAL` = the sum over every ended raid in `raid_list` of that family's `banked`, drawn raids
   included. Old entries without `banked` count 0.
6. Words go in `godot/content/words.cfg`, with fallbacks in code: `receipt_shop` = "CASH GRAB",
   `receipt_meta` = "%s · %d raids" (and `receipt_meta_one` for 1 raid), `bill_total` = "TOTAL",
   `bill_total_value` = "%d bundles", `bill_winner` = "WINNER: %s".
7. `title_for` and the stamp helper can stay in UiTheme, unused by the receipt. Update the class
   comment at the top of `results_panel.gd`.
8. Check the card still fits at 1600x900 for 4v4 with 3 raids: count the rows × `ROW_SIZE` + spacing.
   If it doesn't fit, tighten the row separation from 4 to 2 before anything else.

**Already decided**
- No stamp anywhere on the receipt. The winner shows once, at the bottom, which replaces PT10-8's
  stamp-only choice. Log in DECISIONS as REVIEW.
- Date and time come from each machine's own clock, to the minute ("06 Dec 2026 · 18:42"). This is
  the only text that may differ between machines; every number is the same. Decide and log.
- The raid count is the number of raids played (`raid_list.size()`, drawn replays included).
- TOTAL is bundles banked across the feud as defined above. It is a plain number; the PT9-3 worry
  ("the same 7 move back and forth") is answered by "banked at each raid's end".
- The family name is capitalised per word, as in PT10-8.

**Files likely touched**
- `godot/game/greybox/results_panel.gd`
- `godot/game/greybox/match_tally.gd`
- `godot/content/words.cfg`
- `godot/tests/match_status_test.gd` (`_test_bill_lines` ~l.636)
- `HOW_TO_PLAY.md` (if it describes the receipt), `DECISIONS.md`

**Done means**
- A table test of the row-kind order: shop header first, then per family header → 4 items → MVP,
  then rule → raids, then rule → TOTAL × families, then WINNER last.
- The TOTAL values in the test: two families, three raids with known `banked` counts, plus an old
  entry without `banked`.
- The test checks that the WINNER row names the winner and that no row is a stamp or title row.
- Update the existing `_test_bill_lines` expectations and ratchet the pinned count.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: net smoke still agrees
  (the tally change is presentation-side).
- **No frames.**

**Do NOT**
- Don't change how busts, rescues or MVP are counted (PT9-3 / PT10-8).
- Don't add awards, jokes or the closing line back.
- Don't send the date over the network or add a lobby message for it.
- Don't touch the sim; `MatchTally` only reads the confirmed world.
- No frames, sheets or captures for this task.
