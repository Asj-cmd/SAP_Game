# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT11-3 frames checked by the planner 2026-12-06: `lineup_1` has textured, mottled lawn on both sides
with soft mowing bands, the paving path across both yards and clean fence shadows; `zoom_lineup_table`
shows the same lawn grain under the green table with its shadow on it; `menu` and `end_winners` show
even textured lawn. No REDO.)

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
