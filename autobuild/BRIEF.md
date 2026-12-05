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
