# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PA-1 — Colour-blind option

**Approach**
1. List every place a family colour is built and kept: `grep family_colour|family_colours|family_roof_colours`
   (art_theme.gd, shell_builder.gd, exterior door paint, figure outfits / wristband in figure code,
   match_hud.gd, team_tell_overlay.gd `colours`, lobby_panel.gd stripe, family_name_box.gd swatch,
   main_menu.gd, results_panel.gd, greybox_main.gd).
2. Put the safe palette in the theme data: new `ArtTheme` fields `safe_family_colours`, `safe_family_outfits`
   (same role keys as the outfits), `safe_family_roof_colours`, filled in `art/theme/default_theme.tres`.
   One function `ArtTheme.palette_for(safe: bool)` (or a duplicated theme with the safe sets swapped in)
   is the single pick every consumer goes through.
3. `PlayerSettings.colour_palette` ("standard" | "safe"), saved in `user://settings.cfg`, a Settings row
   "Colours: Standard / Colour-blind safe". Per machine, never sent in `LobbyState`.
4. Pattern tell in the 2D UI for the SECOND family (`team_b`) in both palettes: diagonal hatch on its HUD
   cash bar, its house footprint on the map, its lobby stripe and name-box swatch, its results headings
   (a small hatched chip). The heads keep the member shapes.
5. Switching: the 2D UI (HUD, Tab map, lobby, name box, results) updates **live** (redraw from the current
   palette on change); the 3D world (outfits, roofs, door paint, wristband) applies **on the next match**
   (built once at level build). Say this under the Settings row hint and in PROGRESS.md.
6. A capture flag `--colour-palette=safe` (capture runs ignore the saved choice, like the team tell).
7. Table test of the palette pick (standard/safe -> the two family colours, their luminance ratio >= 2.0
   in safe, unknown value -> standard) in `tests/player_settings_test.gd`. Ratchet the baseline.
8. Frames (below), full verify once, commit.

**Already decided**
- Safe pair: **blue `#0072B2` for team_a, orange `#E69F00` for team_b** (Okabe-Ito; luminance ratio about
  2.4:1, distinct for protan/deutan). Outfit shades derived from them the way the standard outfits derive
  from green/orange-red; roofs a muted tile tint of the same two.
- Family names stay "Green Family" / "Orange Family" in both palettes (names are words, not colours, for
  now). REVIEW: say so in DECISIONS.md so the user can ask for "Blue Family" in safe mode.
- Default palette Standard. Log in DECISIONS.md (REVIEW): the pair, the hatch on team_b, live 2D / next-match 3D.

**Files likely touched**
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres` (exist)
- `godot/game/art/shell_builder.gd`, `godot/game/art/exterior_builder.gd`, `godot/game/art/figure_animator.gd`
  or wherever outfits are tinted (exist; check with grep)
- `godot/game/greybox/match_hud.gd`, `team_tell_overlay.gd`, `lobby_panel.gd`, `family_name_box.gd`,
  `main_menu.gd`, `results_panel.gd`, `greybox_main.gd`, `ui_theme.gd`, `player_settings.gd`,
  `settings_panel.gd` (exist)
- `godot/game/debug/frame_capture.gd` (exists, the flag)
- `godot/tests/player_settings_test.gd` (exists), `autobuild/test_baseline.json`
- `autobuild/frames/pa_1/shoot.mjs` (new)

**Done means**
- `player_settings_test` passes at its new count; Standard palette looks and numbers unchanged.
- Full `node autobuild/verify.mjs`, ONCE at the end: healthy (bot match identical to before, symmetry
  190/190, tick budget 3v3 at most 5 of 600, render counters inside their gates).
- **Capture set (one set, at the end):** `autobuild/frames/pa_1/`, 1600x900, 3v3, all with
  `--colour-palette=safe`. Views: (1) `lineup`: `node autobuild/family_teams.mjs` (or `--capture-figure`
  shots) at 9 m: both families side by side, blue vs orange outfits, each member still recognisable;
  (2) `hud_map`: mid-match with `--capture-hud --capture-map`: the cash bar in blue/orange with team_b
  hatched, the family strip heads in the safe colours, the big map with blue and orange houses, team_b's
  footprint hatched; (3) `results`: `--capture-screen=results`: receipt family headings and the stats cards
  in the safe colours, team_b chip hatched. No green or orange-red left anywhere in these shots.
  **One redo at most.** Describe what the frames actually show.

**Do NOT**
- Do not send the palette over the network or put it in the sim; no change to collision, zones or `content/` numbers.
- Do not rename families, redesign the HUD, or change the Standard palette.
- No new test files beyond the table cases, no sweeps, no extra capture sets.
