# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT8-2 — Daylight back

REDO (from PT8-1):
REDO: the green dad and green mom were never seen at 20 m or 40 m. In `far_far20m` / `crop_20m` / `crop_40m` they stand behind the back stairs and only their heads show. Move the `--far` row in `autobuild/family_teams.mjs` clear of the back stairs (staging only, do not change the figures). Add ONE 20 m far shot of all twelve to this task's capture set, under the restored daylight. Check that both green adults show whole, with no outline and no halo.

**Approach**
1. Measure before changing. The menu light lives in `WorldBackdrop.menu_mood` (`world_backdrop.gd` ~166-184): a low warm sun (`MENU_SUN_*`) and a warm ambient (`MENU_AMBIENT_*`). It is switched by `GreyBoxMain._set_menu_haze` -> `menu_haze` -> `menu_mood`, called from `_show_menu_backdrop(on)`. `_start` calls it with false and `_return_to_menu` with true. The lighting is built once in `_ready` (`_build_lighting`). The sun is reached through the static `WorldBackdrop._sun`.
2. Reproduce through the REAL path, not the capture path: menu -> Start a raid -> match, and also host -> lobby -> match, and match -> menu -> match. Print the live sun colour, rotation and energy, the ambient colour and energy, and the fog begin in the match (one temporary print, removed before commit). Compare them with the theme values (`default_theme.tres`: sun_colour (1, 0.95, 0.86), energy 0.38, ambient (0.8, 0.76, 0.7) at 0.75, sky_fill (1, 0.9, 0.78)).
3. If any path leaves menu values in a match, fix it at the root. Make one function `WorldBackdrop.apply_mood(mood)` (MENU or MATCH) that sets EVERY field the menu changes: sun rotation, colour and energy, ambient colour and energy, fog begin. Call it on every transition: menu open, lobby, start, rematch, return to menu, and the guest rejoin path. Do not rely on scattered calls. Also check that `_sun` cannot point at a stale or freed light.
4. If every path already restores the theme values exactly, the warmth the user sees is the theme's own warm-neutral daylight. Compare a fresh match frame with the pre-PT6-14 frames in `autobuild/frames/pt6_13/` (same kind of views). Then neutralise the theme's daylight in `default_theme.tres`: sun_colour (1, 0.98, 0.95), sky_fill_colour (0.95, 0.96, 1.0), ambient_colour (0.76, 0.76, 0.76). Energies stay. Log it as REVIEW.
5. Keep the warm grade and vignette on the menu backdrop only. The vignette is a TextureRect in `main_menu.gd` (`_vignette()`): check that it is hidden or freed whenever the menu closes.
6. Add a table test in an existing suite (`match_status_test.gd` or `player_settings_test.gd`): build `WorldBackdrop.environment(...)`, then step through menu -> match -> menu -> match -> results -> menu. After each match step, every lit value must equal the theme's. Bump the suite's pin in `autobuild/test_baseline.json`.

**Already decided**
- Matches, the lineup, the end sequence and the results all use the match (theme) light. Only the title screen, its setup / join cards and the lobby use the menu mood.
- One mood switch function covers all fields. No per-screen tweaks.
- Theme numbers are changed only in case 4 above. If you change them, log them in `DECISIONS.md` as REVIEW, superseding the warm part of the P1-4 lighting row. The user asked for neutral daylight.
- Do not touch interior lamps, shadows, tonemap or the quality presets.

**Files likely touched**
- `godot/game/greybox/world_backdrop.gd`
- `godot/game/greybox/greybox_main.gd` (`_show_menu_backdrop`, `_set_menu_haze`, `_start`, `_return_to_menu`, rematch / lobby paths)
- `godot/game/greybox/main_menu.gd` (vignette visibility)
- `godot/art/theme/default_theme.tres` (only in case 4)
- `godot/tests/match_status_test.gd` or `godot/tests/player_settings_test.gd`
- `autobuild/test_baseline.json`
- `autobuild/family_teams.mjs` (REDO)
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- The new table case passes, and the suite pin is raised by exactly the checks you added.
- Say in `PROGRESS.md` which of cases 3 and 4 it was, with the measured values before and after.
- Full `node autobuild/verify.mjs` ONCE at the end, just before the commit. Render numbers must stay inside the budgets: approach ~424 draws, kitchen ~326 draws and ≤ 9 ms.
- **Frames: one set at the end, at most one redo.** Save to `autobuild/frames/pt8_2/`.
  - (1) a match chase view in house A's yard, and (2) the same in house B's yard, both reached through the menu -> Start a raid path. Each must show a neutral, white-ish sun, a green (not olive) lawn, grey-white sky haze and neutral wall bricks. Compare against `pt6_13/`.
  - (3) the main menu, which must still show the warm low sun, the vignette and the families on the lawns.
  - (4) a match again after returning to the menu, which must look like (1).
  - (5) the REDO 20 m far shot of all twelve figures.
  - Open each one with Read and write what it shows.

**Do NOT**
- Do not restyle the menu, the clouds or the car.
- Do not add post-processing or a colour grade to matches.
- Do not change the figure material (PT8-1 is done).
- No bot, sim or collision work, and no sweeps.
- Do not run verify at the start.

## PT8-3 — Bill-style receipt

**Approach**
1. `ResultsPanel` (`results_panel.gd`) builds the receipt today in `show_for` / `_add_family` / `_player_line`, using `MatchTally` stats (`took`, `stashed`, `busted`, `freed`, `metres`) and awards. Keep the paper, the torn edges (`_torn_edge`), the dashed rule and the barcode.
2. Write ONE pure static function, `ResultsPanel.bill_lines(world, family order, stats) -> Array` of {label, value} rows (or similar), so the test needs no UI. Per family, in feud order:
   - a header: the family display name via `FamilyNames.name_of`, exactly as typed;
   - four line items, each label left and number right, summed over that family's members: "Bundles stolen" (took), "Bundles stashed" (stashed), "Busts" (busted: times this family's members were caught), "Rescues" (freed);
   - a dashed rule, then "TOTAL: N BUNDLES", where N is the same banked total PT7-3 printed (the family's score).
3. At the bottom: one line "WINNER: <family display name>". On a draw: "WINNER: NOBODY (DRAW)".
4. Remove from the card: awards, role names, player lines, "PRESENT", the closing line and the draw joke line. Leave `content/receipt_lines.cfg`, `content/awards.cfg`, `MatchTally.pick_awards` and their tests in place, unused by the card, and say so in `PROGRESS.md`. Their test pins stay.
5. Put the new words in `words.cfg` (receipt section) with fallbacks in code: `bill_stolen`, `bill_stashed`, `bill_busts`, `bill_rescues`, `bill_total = TOTAL: %d BUNDLES`, `bill_winner = WINNER: %s`, `bill_draw = WINNER: NOBODY (DRAW)`. Remove `receipt_draw_line` only if nothing else reads it.
6. Lay out in a monospace-looking way: a label on the left, the number right-aligned in a fixed column. Body font Inter, rows 18 px, family header in the display font at 22-24 px. The card must fit at 1600x900 with 4v4 (two headers, 8 item rows, 2 totals, the winner line). That is far fewer rows than PT7-3's player lines, so it will fit.
7. Add a table test in `match_status_test.gd` for `bill_lines`: mixed-case typed names kept as typed, default names, sums across 1 / 3 / 4 members, zero stats, draw vs win line. Bump the pin.

**Already decided**
- Line order and labels as in step 2. "Busts" counts the family's own members caught, because MatchTally's `busted` is per victim.
- Numbers are plain integers, with no "x" and no currency sign.
- Rematch / menu buttons under the card stay as they are.
- No REVIEW entry needed beyond one DECISIONS log line: "bill replaces receipt layout; awards / closing lines unused, files kept".

**Files likely touched**
- `godot/game/greybox/results_panel.gd`
- `godot/content/words.cfg`
- `godot/tests/match_status_test.gd`
- `autobuild/test_baseline.json`
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`
- `godot/game/greybox/match_tally.gd` only if a family-sum helper belongs there (do not change what it counts).

**Done means**
- The bill table test passes, and the `match_status_test` pin is raised by exactly the added checks. Every other suite keeps its pin.
- Full `node autobuild/verify.mjs` ONCE at the end, before the commit.
- **Frames: one set at the end, at most one redo**, in `autobuild/frames/pt8_3/`, at 1600x900, shot the way PT7-3 shot the results (see its PROGRESS entry): (1) a 4v4 win, (2) a 1v1 or 2v2 result. Each must show the paper with the zigzag edges and barcode, two family blocks with four numbered lines and a TOTAL line each, and "WINNER: <name>" at the bottom, with nothing clipped or overlapping and no award, role, PRESENT or joke text. Open each with Read and describe it.

**Do NOT**
- Do not change what MatchTally counts, and do not touch the sim.
- Do not delete content files or the award tests.
- Do not restyle fonts or add a stamp: the stamped headline is PT7-6's.
- Do not touch the end sequence.
- No new test files: extend `match_status_test.gd`.

## PT7-6 — Fonts and word art

**Approach**
1. Fetch three OFL display fonts from the google/fonts GitHub repo with `node autobuild/fetch_url.mjs`, each with its OFL.txt, into `godot/art/ui/fonts/`:
   - Lilita One: `ofl/lilitaone/LilitaOne-Regular.ttf`
   - Bowlby One: `ofl/bowlbyone/BowlbyOne-Regular.ttf`
   - Titan One: `ofl/titanone/TitanOne-Regular.ttf`, the third candidate
   Import them headless (`--import`, see memory) and commit the `.import` files.
2. Render the comparison sheet with a throwaway windowed scene that lays out Labels and saves the viewport to `autobuild/slice/fonts_compare.png`, then quits. Run it windowed, because headless renders nothing. One row per font; columns: the logo "CASH GRAB", "RAID 1", the win headline ("PATEL FAMILY WIN THE FEUD"), and one end caption from `end_captions.cfg`. Delete the scratch scene afterwards, or keep it under `godot/tools/` if it is clean. A tool script error hangs (memory), so keep it tiny.
3. Open the sheet and pick. Expected pick: **Lilita One**. It is round, friendly and readable, and it keeps lowercase captions legible. Bowlby One is heavy and wide, so it overflows the win headline at 1600 px. Pick Bowlby or Titan only if the sheet clearly shows them better, and say why.
4. Set `UiTheme.DISPLAY_FONT_PATH` to the pick. Everything using `display_font()` / TitleLabel / HeadingLabel / HudBigLabel follows. Grep for any direct `Anton` load (`match_hud.gd` mentions it) and route it through `UiTheme`. Keep the Anton files (unused, noted) and Inter for body, menus and settings.
5. Word art goes in `UiTheme` as one helper, e.g. `UiTheme.word_art(label, tilt_deg, outline_px, shadow_px)`. It sets a thick outline (outline_size 10-14, charcoal (0.13, 0.12, 0.11)), a hard drop shadow (shadow offset 5-6 px, no blur, shadow colour charcoal at 0.9) and a slight tilt (-3°). Apply it ONLY to: the logo, the raid countdown "RAID N", the win headline, and the end captions (the big one only, without tilt: captions keep their top band).
6. Stamped receipt headline: the results card title in red-brown ink (0.62, 0.16, 0.12) with a 3 px border box, rotated -4°, alpha 0.9 (a rubber stamp). If PT8-3 has landed, this is the bill's title.
7. Logo redo (`main_menu.gd` `_title_label` and around ~411-445): a banknote wordmark. "CASH GRAB" in the pick font, in cream letters (0.95, 0.92, 0.82). The letters are filled with fine diagonal engraving lines in banknote green (0.16, 0.38, 0.25), spaced 3 px, using a small CanvasItem shader on the logo Label that keys on the glyph fill, not the outline. A thick dark-green outline (0.08, 0.22, 0.14) and a hard charcoal shadow. The logo sits on a cream bill-shaped plate: a rounded rect with a thin double green border and a faint guilloche or rosette pattern drawn in code. Tilt -3° (`TITLE_TILT_DEG`). No "$" and no copied currency art.
8. Log the fonts in `ASSETS.md` and `CREDITS.md` (name, author, OFL, URL, licence file path).

**Already decided**
- Candidates: Lilita One, Bowlby One, Titan One (all OFL). Expected pick: Lilita One. Log the pick in `DECISIONS.md` as **REVIEW**, with the sheet path, so the user can overrule it by changing `DISPLAY_FONT_PATH`.
- The logo look is the one in step 7, logged as REVIEW.
- Word art only on the four big titles plus the stamp. HUD numbers, buttons, cards and settings keep their current treatment, only in the new display font.

**Files likely touched**
- `godot/art/ui/fonts/` (new font files + OFL texts + `.import`)
- `godot/game/greybox/ui_theme.gd`
- `godot/game/greybox/main_menu.gd`
- `godot/game/greybox/match_hud.gd`
- `godot/game/greybox/match_status.gd` (countdown / headline, if styled there)
- `godot/game/greybox/end_sequence.gd`
- `godot/game/greybox/results_panel.gd`
- the logo shader (new, e.g. `godot/game/greybox/banknote_letters.gdshader`)
- `autobuild/slice/fonts_compare.png` (new)
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- Every suite at its pin (no new tests needed; this is presentation). Full `node autobuild/verify.mjs` ONCE at the end, before the commit.
- **Frames: the comparison sheet, plus ONE set of screens at the end, at most one redo**, in `autobuild/frames/pt7_6/`:
  - (1) the title screen: the banknote logo is readable and engraved-looking, not plain green letters with an outline;
  - (2) the raid countdown "RAID 1": outline, shadow and tilt, not clipped;
  - (3) the win headline: fits on one line at 1600x900;
  - (4) one end-sequence caption: readable, staying in its top band;
  - (5) the results card: stamped headline readable.
  - Open each with Read and describe it.

**Do NOT**
- No paid or non-OFL fonts (Luckiest Guy is Apache, so skip it), and no fonts from other games' logos.
- Do not change the menu flow or buttons: that is PT8-4.
- Do not change the bill's lines: that is PT8-3.
- Do not change the HUD layout and do not resize the cash bar.
- No word art on body text or settings.
- Do not delete Anton.
- No new test files.
