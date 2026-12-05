# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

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

## PT9-1 — Skin tone

**Approach**
1. Why the figures look white: the figure material (`figure` in `godot/art/theme/default_theme.tres`, albedo (0.74, 0.71, 0.66), vertex colour on) multiplies the baked vertex paint. The bare parts (head, neck, hands) are painted white (`ArtTheme.OUTFIT_REGIONS[&"bare"]`), so they show the plain putty albedo. Until PT8-2, the warm sun, the peach sky fill and the beige ambient tinted that putty toward skin. PT8-1 also turned the rim off and raised the specular. Under neutral daylight it reads as pale grey-white.
2. Do NOT warm the shared `figure` albedo. `ArtTheme` (`art_theme.gd` ~556) divides every outfit colour by that albedo and clamps each channel at 1.0, so a warm, low-blue albedo would clip the blue and mint outfits.
3. Instead, add one theme export, `figure_skin: Color`, beside the figure exports, with a matching field in `default_theme.tres`. In the outfit recolour (`art_theme.gd` ~545-560, where `asked` / `wear` are built), add `asked[&"bare"] = figure_skin` when `figure_skin.a > 0`. The bare region is then recoloured like the others (divided by the albedo, so it shows as asked). Head, neck and hands all follow.
4. Check that the match bodies, the lineup and end-sequence stand-ins and the menu-backdrop figures all go through that recolour (`_figure_instance` / `_cast_lineup_figure` / `_cast_end_figure` in `greybox_main.gd`, and `menu_backdrop.gd`). Route any path that skips it through it.
5. Starting value: `figure_skin = Color(0.80, 0.68, 0.57)`. That is a warm putty leaning toward skin, not a realistic flesh tone and not orange.
6. Shoot the lineup once and compare the bare head and hands with `autobuild/slice/turnaround_dad.png` and `turnaround_mom.png`. Nudge the value at most once. In `PROGRESS.md`, say which turnaround frame you matched and give the final value.
7. Keep PT8-1's crisp material: rim off, roughness 0.55, specular 0.5, no outline.

**Already decided**
- The tint is a theme colour on the bare region only. It is not a lighting change and not a change to the shared albedo. Log it in `DECISIONS.md` as **REVIEW**: "figure_skin warm putty on bare parts; undo: alpha 0".
- Every member in both families gets the same skin (D2: blank, identical bodies; the outfits are the tell).
- Hair, accessories, apron and outfit colours stay as they are.

**Files likely touched**
- `godot/game/art/art_theme.gd`
- `godot/art/theme/default_theme.tres`
- `godot/game/greybox/greybox_main.gd` and `godot/game/greybox/menu_backdrop.gd`, only if a figure path skips the recolour
- `STYLE.md` §2.3: one line on the skin tint
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- Every suite at its pin. No new tests: this is presentation.
- The full `node autobuild/verify.mjs` ONCE at the end, before the commit. The render budgets hold (no new draws).
- **Frames: ONE set at the end, at most one redo.** Use `node autobuild/family_teams.mjs` (both families in daylight at 9 m / 20 m / 40 m), as PT8-1 did, into `autobuild/frames/pt9_1/`.
  - The 9 m view, plus a 2x crop: heads and hands are warm putty / skin, clearly not white or grey, and distinct from mom's pale apron and the white house trim. The outfit colours match `autobuild/frames/pt8_1/crop_9m.png`. No dark outline anywhere.
  - The 20 m view: the figures still read warm, not chalky.
  - Open each frame with Read and describe what you actually see, side by side with the turnaround frame you matched.

**Do NOT**
- Do not touch the lights, ambient or tonemap: PT8-2 settled neutral daylight.
- Do not change the shared `figure` albedo, re-bake the figures, or edit the `figure_bake.mjs` PAINT.
- Do not bring back the rim light or the outline.
- No team-coloured skin.
- No new test files.

## PT9-2 — Bodies and walls

**Approach**
1. **(a) Head through the door header.** The sim body is a sphere (`actor_radius` 20, `content/tuning/tuning_def.gd`). The jump is capped only at takeoff: `MovementSystem._jump_speed_under_ceiling` (`sim/systems/movement_system.gd` ~556) sweeps straight up from the takeoff point. So a body that jumps beside a doorway and drifts under the header in mid-air has no ceiling above its takeoff point, and nothing stops its 180-tall drawn head from entering the header.
2. **Sim fix for (a).** While an actor is NOT grounded, a horizontal move is also illegal if the HEAD would be inside a blocker.
   - Head point: the feet (`position.y - _radius_for(...)`) plus `_drawn_height(world, actor)` (exists, ~224) minus one radius.
   - Test it with `world.collision.contains(head_point, radius)` (`content/collision/world_collision_def.gd` line 42).
   - Put the check where the horizontal sweep asks whether a point may be reached (`_apply_displacement` / `_can_traverse`), so the bisection stops the body at the header face like a wall.
   - Grounded actors skip the check. Headers are ≥ 210 > 180 (§12), and grounded movement keeps its tick cost.
3. **(b) Drawn bodies through walls.** The drawn figure is wider than the 20-radius sphere. Do NOT change `actor_radius`: that moves crawl gaps, nav, the baked level and every bot number. Nudge the DRAWN body only, in `GreyBoxMain._render` (`game/greybox/greybox_main.gd` ~2364, where `placed` is computed; actors only, not carriables).
   - Write a pure static function, e.g. `wall_nudge(collision, centre, sim_radius, drawn_radius, chest_y) -> Vector3`.
   - Probe the four axis directions at chest height: +x, −x, +z, −z. The houses are axis-aligned and mirrored by a half turn, so four directions are exact.
   - In each direction, bisect for how far a point at `drawn_radius` reaches into a blocker, and push the opposite way by that depth.
   - Cap the total push at `drawn_radius - sim_radius`.
   - Smooth the push per frame with a short lerp so it never pops.
   - Skip the nudge for drawn-only stand-ins (lineup and end sequence).
4. Add `figure_wall_clearance` (drawn half-width, start at 30) to `ArtTheme` and `default_theme.tres`. It is a presentation number, not tuning.
5. **Tests**, table-driven, extending existing suites:
   - `movement_system_test.gd`, in a fixture with a doorway header box:
     - a standing jump under the header never puts the head inside it (the existing cap);
     - a running jump from beside the doorway into it: the head is never inside the header on any tick, and the body passes through the door once it has landed;
     - a grounded walk through the doorway behaves as before.
   - `match_status_test.gd`, the `wall_nudge` cases: open floor gives zero; a wall on each of the four sides pushes the body away, capped; a corner pushes on both axes.
6. Then run the full verify. If the bot_match numbers move (a falling bot can now be held back by its head), report it. Do not tune the bots.

**Already decided**
- (a) is a sim rule: head clearance on airborne horizontal moves, at the stance's drawn height. Deterministic, no new tuning numbers, no snapshot format change. Log it in `DECISIONS.md` as a bug fix, no REVIEW.
- (b) is presentation only. `actor_radius` stays 20. Log it in `DECISIONS.md`: "drawn body nudged off walls by up to clearance − radius; sim untouched; undo: clearance = 20".
- Prefer a static function on an existing class. If `wall_nudge` needs a new `class_name` file, run the headless `--import` (memory note) and commit its `.uid`.

**Files likely touched**
- `godot/sim/systems/movement_system.gd`
- `godot/game/greybox/greybox_main.gd`
- `godot/game/art/art_theme.gd`
- `godot/art/theme/default_theme.tres`
- `godot/tests/movement_system_test.gd` (pin 143)
- `godot/tests/match_status_test.gd` (pin 176; PT9-3 also edits it)
- `autobuild/test_baseline.json`
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- The new cases pass, and each pin is raised by exactly the added checks. Every other suite stays at its pin.
- The full `node autobuild/verify.mjs` ONCE at the end:
  - symmetry 190/190;
  - net_smoke 0 mismatched ticks;
  - tick budget ≤ 5 over at 1v1 and 3v3;
  - bot_match stalls within the gate budgets.
- If the 3v3 tick budget fails once while the sim numbers are identical, rerun once (memory: load vs regression).
- No frames.

**Do NOT**
- Do not change `actor_radius`, `actor_height`, `crouch_gap`, the house geometry or the bake.
- Do not refuse jumps outright under low ceilings (the code comment says why).
- No head check on grounded movement.
- No bot tuning, sweeps or frames.

## PT9-3 — Receipt stats

**Approach**
1. Start from PT8-3's partial work (commit 132e1fd). These already exist but were NEVER RUN:
   - `ResultsPanel.bill_lines` (`game/greybox/results_panel.gd` ~256) and `BILL_ITEMS`;
   - the bill card in `show_for`;
   - the `bill_*` keys in `content/words.cfg`;
   - `_test_bill_lines` in `tests/match_status_test.gd` (~544).
   First run `node autobuild/run_test.mjs match_status` once to see where it stands.
2. Replace the four line items. Per family, in feud order:
   - **Raids won**: `world.round_wins_for(team)` (`sim/core/sim_world.gd` 373; part of the confirmed world, so it is the same on every machine).
   - **Busts made**: the sum of MatchTally `caught` over the OTHER family's members. With two families this is exactly the seizures this family made, so MatchTally needs no captor credit.
   - **Times busted**: the sum of `caught` over the family's own members.
   - **Rescues**: the sum of `rescues` over its members.
3. Remove the TOTAL row (`ROW_TOTAL` and its words). Keep the header, the name as typed via `FamilyNames.name_of`, and the final "WINNER: <family>" row ("WINNER: NOBODY (DRAW)" on a draw).
4. Keep it pure by passing the raids per team in, e.g. `bill_lines(order, members, stats, raids: Dictionary, won)`. `show_for` fills `raids` from the world. The rows are no longer a plain per-member sum, so compute each one explicitly; `BILL_ITEMS` can stay as the list of {words key, fallback}.
5. `words.cfg`: `bill_raids = Raids won`, `bill_busts_made = Busts made`, `bill_busted = Times busted`, `bill_rescues = Rescues`, with the same fallbacks in code. Delete `bill_stolen`, `bill_stashed`, `bill_busts` and `bill_total` after a grep shows nothing else reads them.
6. Card: keep the paper, the zigzag edges (`_torn_edge`), the dashed rule and the barcode. Each family block is its header plus 4 rows. It must fit at 1600x900 without crowding; it has fewer rows than PT8-3's card.
7. Rewrite `_test_bill_lines` for the new rows. Cases:
   - mixed-case typed names kept as typed, and the default names;
   - busts made equals the other family's caught;
   - raids from the dict, with a missing team counted as 0;
   - sums over 1 / 3 / 4 members, and zero stats;
   - no TOTAL row;
   - draw vs win line.
   Set the pin to the real count.
8. Leave `awards.cfg`, `receipt_lines.cfg`, `MatchTally.pick_awards` and their tests in place, unused by the card, and say so in `PROGRESS.md`. Replace the "UNFINISHED (PT8-3)" note at the top of `PROGRESS.md` with this task's entry.

**Already decided**
- The stats are as defined in step 2. Labels in order: "Raids won", "Busts made", "Times busted", "Rescues". Plain integers.
- Nothing else goes on the card: no awards, roles, player lines, jokes or TOTAL.
- One `DECISIONS.md` log line: "bill stats = raids won / busts made / times busted / rescues; busts made = other family's caught". No REVIEW.

**Files likely touched**
- `godot/game/greybox/results_panel.gd`
- `godot/content/words.cfg`
- `godot/tests/match_status_test.gd`
- `autobuild/test_baseline.json`
- `HOW_TO_PLAY.md`, if it describes the bill
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`
- Not `godot/game/greybox/match_tally.gd`'s counting rules.

**Done means**
- The bill cases pass, the `match_status_test` pin is set to the actual count, and every other suite stays at its pin.
- A grep finds no `bill_total`, `bill_stolen` or `bill_stashed` left in the code or in `words.cfg`.
- The full `node autobuild/verify.mjs` ONCE at the end, before the commit.
- No frames.

**Do NOT**
- Do not touch the sim, the snapshot or MatchTally's counting rules.
- Do not delete content files or the award tests.
- No stamp or font work (that is PT7-6).
- No end-sequence changes.
- No new test files.
