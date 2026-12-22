# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 22): top PROGRESS entry is PT21-10 (not a picture task), so no frames
judged and no REDO. Briefed PT22-1, PT22-2, PT22-3. Earlier planner notes are in git history. -->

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
