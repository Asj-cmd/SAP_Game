# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->

## PT15-6 — Transitions

**Approach**
1. One fade overlay owned by `GameMain`: a CanvasLayer above every UI layer with a full-screen black
   ColorRect, `mouse_filter = MOUSE_FILTER_IGNORE`, no focus. Script `game/match/screen_fade.gd`
   (`extends CanvasLayer`, NO class_name; preload it), with a pure static `alpha_at(elapsed) -> float`.
2. A screen change switches the screen AT ONCE; the overlay jumps to 0.85 and fades to 0 over 0.25 s on
   top of the new, already live screen (a fade-in, never a fade-out-then-switch). So input and the match's
   start tick never wait.
3. Call `cover()` where screens change: `MainMenu` card switches (title / setup / multi / join / settings
   / howto / credits), `MenuFlow._launch` / `_return_to_menu` / lobby open, lineup start, match start,
   end sequence start (`end_flow.gd`), results shown (`results_panel.show_for`).
4. Pause and settings: `UiTheme.open_layer` already fades + rises on open; add `UiTheme.close_layer`:
   the game gets input and unpauses immediately, the layer's content fades out over 0.15 s with its
   mouse_filter set to IGNORE, then hides. Use it in `pause_menu.gd` and the settings page.
5. Hover sound: in `GameAudio` (where buttons' `pressed` connect to `play_ui`, ~line 149) also connect
   `mouse_entered` and `focus_entered` (pad / keyboard focus only, not the focus a click gives) to a new
   `play_ui_hover`, on its own player so it never cuts a click.
6. Focus highlight: a `focus` StyleBox on the theme's buttons in `ui_theme.gd`: a plain 3 px outline in
   the ink/accent colour already used, corner radius as the button; plus the hover scale on
   `focus_entered` / `focus_exited` like the mouse.
7. Table test, `layout_check` default screens, verify once, commit.

**Already decided**
- Fade: 0.25 s, from 0.85 black, ease-out; pause/settings close 0.15 s; open as today. REVIEW (timings).
- Hover sound: the existing `ui_click.ogg` at pitch 1.5, -20 dB, Effects bus as the click (no new asset,
  no download). Not repeated within 0.06 s. REVIEW.
- No fades inside the match (round to round, jail, countdown) and none between a raid and the next.
- Log in DECISIONS: the fade-in-only rule (why: never delays input) and the REVIEW rows above.

**Files likely touched**
`godot/game/match/screen_fade.gd` (new), `godot/game/match/game_main.gd`, `godot/game/match/menu_flow.gd`,
`godot/game/match/main_menu.gd`, `godot/game/match/lobby_panel.gd`, `godot/game/match/pause_menu.gd`,
`godot/game/match/settings_panel.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/results_panel.gd`,
`godot/game/match/ui_theme.gd`, `godot/game/audio/game_audio.gd`, `godot/tests/player_settings_test.gd`,
`autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `player_settings_test` table: `alpha_at` at 0 / 0.125 / 0.25 / 0.4 s (0.85 -> 0, never above 0.85);
  the overlay's mouse_filter is IGNORE and it never takes focus; a `cover()` during a fade restarts it;
  the match start tick / clock does not read the fade (state the start tick with and without a cover).
- `node autobuild/layout_check.mjs` (default screens): 0 off-screen / overlap.
- New script passes `--check-only`. Full `node autobuild/verify.mjs` ONCE at the end: healthy, bot match
  identical, tick budget within gate.
- No frames.

**Do NOT**
- Delay any screen switch, `start` press or the match countdown until a fade ends; pause the tree for it.
- Add a class_name (needs an import step), an autoload, shaders, or particle/confetti effects (D2).
- Fade in-match HUD events or the end sequence's own scenes.
- Download sounds, sweeps, new test files, frames.
