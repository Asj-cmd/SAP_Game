# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-19: top PROGRESS entry is PT19-6 (a picture task): its final frames were judged
(winners_wb_green, throne_close_green, throne_side_green, rain_close_green, rain_close_late_green).
Two REDO items, carried into PT19-7 (PT19-6 is ticked). Briefed PT19-7, PT19-8, PT19-9.
Earlier planner notes are in git history. -->

## PT19-7 — HUD bar symmetry

REDO (from PT19-6):
REDO: the son's flick does not read as flicking notes OFF the bundle. In `rain_close_green.png` and `rain_close_late_green.png` his flicking (right) hand hangs at his hip, a hand's width from the bundle, and the notes appear in the air at hip height beside him; in `winners_wb_green.png` both hands are under the bundle and the notes start well off to the side of his body. Fix in `build_figure_anims.gd` `make_rain` (solve on `_chain` / fresh, as PT19-5/6 learned) and `end_set.gd` `flyers`: each flick starts with the right fingertips ON the bundle's top face, pulls one note off, and swings out to his right at chest height; the note is spawned at the fingertips at the moment of release (read the measured fingers from `set_rain_hands`), not at a fixed offset. Notes must fall clear of his legs (one lies across his left shoe in `rain_close_green.png`).
REDO: the daughter's resting (left) hand sits at her waist/hip in `throne_close_green.png`, not on the crossed knee as PT19-6 claimed; put the palm on top of the crossed knee. Her top shoe sticks out sideways at an odd ankle twist: point it forward-down, in line with the shin.
Do these two first, re-run the ending clip audit (4v4 and 2v2 must stay 0 findings), and reshoot only `winners_wb_green`, `rain_close_green`, `rain_close_late_green`, `throne_close_green` into `autobuild/slice/pt19/PT19-6/` (overwrite), describing them in this task's PROGRESS entry. Then do PT19-7 below.

**Approach**
1. Read the PA-1 hatch path: `ArtTheme.HATCHED_TEAM` (`art_theme.gd` ~494), the bar (`match_hud.gd` 88, 251-252, 447-451), `UiTheme.draw_hatch` (`ui_theme.gd` ~642) and its `Swatch` use (~666-688, used by the receipt's family chips in `results_panel.gd` ~913 and the lobby stripe), `team_tell_overlay.gd` ~335.
2. Replace the "team_b is hatched" rule with one function, e.g. `ArtTheme.team_pattern(team) -> StringName` returning `&""` when the setting is off, else `&"stripes"` for team_a and `&"dots"` for team_b.
3. Add `UiTheme.draw_dots(canvas, rect, ink, spacing, radius)` beside `draw_hatch`, plus one `UiTheme.draw_pattern(canvas, rect, pattern, ...)` that dispatches; every former `HATCHED_TEAM` call site calls `draw_pattern(team_pattern(team))`.
4. Setting: add `colour_patterns: bool = false` to `player_settings.gd` next to `colour_palette` (same "video" section of the settings file, key `colour_patterns`), a `--colour-patterns=on|off` flag that wins like `--colour-palette=`, and a checkbox "Colour-blind patterns" in `settings_panel.gd` directly under the colour palette choice. Changing it redraws the bar, chips and lobby stripe at once (the palette switch already triggers a redraw in `ui_theme.gd` ~666; hook the same signal).
5. Remove `HATCHED_TEAM` once nothing uses it.
6. Extend `tests/player_settings_test.gd` (existing): default off, save/load round-trip, and `team_pattern` gives "" / stripes / dots. One table-driven case list, no new test file.
7. Log the DECISIONS row; shoot the pictures; full verify once; commit.

**Already decided**
- Default OFF: both bars plain, identical style (no hatch on either). ON: team_a stripes, team_b dots. Patterns are the existing hatch ink colour at the existing alpha, so the bar's look only gains a texture.
- It is a separate checkbox sitting next to the existing "Colours: standard / safe" palette choice, not merged into it (the palette changes world colours; patterns change UI only; each is one clear switch). Per-machine setting, not sent to the guest.
- The team-tell overlay's hatched footprint (`team_tell_overlay.gd` ~335) follows the same rule (off = none, on = the team's pattern).
- DECISIONS.md: one row "PT19-7 · the user replaced PA-1's always-hatch-team_b rule with an off-by-default Colour-blind patterns setting (stripes team_a, dots team_b) · REVIEW · undo: default the setting on".

**Files likely touched**
`godot/game/art/art_theme.gd`, `godot/game/match/match_hud.gd`, `godot/game/match/ui_theme.gd`, `godot/game/match/team_tell_overlay.gd`, `godot/game/match/results_panel.gd` (only if the chip needs a call change), `godot/game/match/lobby_panel.gd` (if it draws the stripe itself), `godot/game/match/player_settings.gd`, `godot/game/match/settings_panel.gd`, `godot/content/words.cfg` (the checkbox label), `godot/tests/player_settings_test.gd`, `DECISIONS.md`; for the REDO `godot/tools/build_figure_anims.gd`, `godot/game/match/end_set.gd` (+ rebuilt anim library).

**Done means**
- `player_settings_test` passes with its new cases; verify's pinned counts ratcheted for the added checks.
- `grep HATCHED_TEAM godot/` finds nothing.
- Full `node autobuild/verify.mjs` once at the end, green (bot match and symmetry unchanged: no sim change).
- **Pictures (one capture set, at the end):** `--capture-screen=hud` with `--colour-patterns=off` and `=on`, and `--capture-screen=results` with `=on`, at 1600x900, plus `--capture-screen=settings` showing the checkbox. Must show: OFF, both bar ends the same solid style; ON, one end stripes and the other dots, both legible; the receipt chips patterned the same way; the checkbox labelled "Colour-blind patterns" under the colour choice. At most two redo rounds. Final pictures in `autobuild/slice/pt19/PT19-7/`, each described in PROGRESS.md.

**Do NOT**
- Change team colours, the palette, or any world material. No sim or net change. No new test file. No bot or balance work.
- Leave one team patterned with the setting off (that is the asymmetry the user is removing).

## PT19-8 — Receipt clean-up

**Approach**
1. Raid times first. The raid list is built in `game/match/match_tally.gd` (`_raid_result`, ~330; appended at ~239 when the phase enters ROUND_END). Record the tick at which each raid's PLAYING phase began (watch the phase change into PLAYING in the same `step` the ROUND_END check sits in) and add `&"ticks": world.tick - start_tick` to the raid dictionary. Ticks, never wall clock; the tally reads the confirmed world, so host and guest get the same number with no net change.
2. `bill_rows` (`results_panel.gd` ~463): raid label becomes "Raid 1 · Donga Family · 7-1 · 3:12" (`bill_raid` words gain the score and m:ss). The score moves INTO the label for raid rows, so the raid lines no longer need the two value columns.
3. Under the shop/date meta add one line "Feud time 9:41" (sum of raid ticks, m:ss) — words key `bill_feud_time`.
4. Order: header+date (+feud time) · raid lines · ONE small two-column table: Busts, Rescues, Time in jail, Total bundles (TOTAL becomes the table's last row, no separate rule/TOTAL block) · the stamp · at most two award lines: MVP and Butterfingers.
5. Awards: only the MVP line and the Butterfingers line. `record_dropped` becomes "Butterfingers · %s · dropped %d bundles when busted" (`content/words.cfg` 230); the flavour line under it stays a joke. `pick_record` keeps choosing but only the `dropped` kind is shown; if nobody dropped any, no second award line. Fastest getaway / Longest in jail are no longer printed (their words stay in the cfg).
6. Fewer rules: one rule after the header block and one after the raid lines at most; no new boxes or lines; width (`CARD_WIDTH` 540) unchanged; keep the spacing generous (drop rows rather than squeeze).
7. Update the bill_rows cases in `tests/match_status_test.gd` (~932, ~1133 build raid dicts; add `&"ticks"`) for the new row order, the raid label, the feud time, and the dropped label; update `capture_posing.gd` ~256 fake raids with ticks.
8. Pictures; full verify once; commit.

**Already decided**
- Time format m:ss (the table's existing `clock` printing). A drawn raid reads "Raid 2 · Draw · 4-4 · 3:00".
- Score in the raid line is "winner-loser" in the bill's column order (`order`), the same order as the table columns.
- Names follow PT18-1's one naming rule (whatever `names` already passes in, e.g. "Mom (bot)").
- No sim change: the start tick is kept in MatchTally (presentation tally), not SimWorld. If the tally turns out to miss the PLAYING edge on a guest that joins late, fall back to `mode.round_seconds` minus `phase_ticks_remaining` at ROUND_END and log that in DECISIONS (not REVIEW).
- Log in DECISIONS (REVIEW): the receipt now shows only MVP and Butterfingers awards.

**Files likely touched**
`godot/game/match/results_panel.gd`, `godot/game/match/match_tally.gd`, `godot/content/words.cfg`, `godot/tests/match_status_test.gd`, `godot/game/debug/capture_posing.gd`, `DECISIONS.md`.

**Done means**
- match_status suite passes with the updated bill cases; pinned count ratcheted if it changed.
- The receipt fits without scrolling or clipping at 1366x768 (check with `autobuild/layout_check.mjs` or the capture at that size).
- Full `node autobuild/verify.mjs` once at the end, green; bot match identical (no sim change).
- **Pictures (one capture set, at the end):** `--capture-screen=results` at 1366x768 and 1600x900 (4v4, a 3-raid feud with a draw if `capture_posing` gives one) and the same at 1600x900 after the stamp and awards have printed. Must show: header + date + feud time; raid lines each with family, score and m:ss; one 2-column table of four rows ending in Total bundles; the stamp; MVP and Butterfingers lines only; nothing cut off at 1366x768; visibly less crowded than `autobuild/slice/pt19/` earlier receipts. At most two redo rounds. Final pictures in `autobuild/slice/pt19/PT19-8/`, each described in PROGRESS.md.

**Do NOT**
- Add boxes, borders, icons or extra rules; widen the card; change the print timeline (STEP_* timings) beyond what the fewer rows need.
- Touch `sim/` or the snapshot codec. No new test file. No changes to the newspaper or the ending scene.

## PT19-9 — Sound dies after switching windows

**Approach**
1. Reproduce before fixing. Add a debug flag (in `game/debug/`, e.g. `--audio-focus-cycle=10`) that, in the running exe, cycles: `DisplayServer.window_set_mode(MINIMIZED)` then restore, and focus out/in (send `NOTIFICATION_APPLICATION_FOCUS_OUT/IN` and `NOTIFICATION_WM_WINDOW_FOCUS_OUT/IN` through the tree), 10 times, about 1.5 s apart. After each cycle it plays one UI sfx and logs per cycle: music `playing`, `stream_paused`, `volume_db`, Master/Music/SFX bus mute and volume, `AudioServer.output_device`, `AudioServer.get_output_device_list()`, `Engine.max_fps`, `OS.low_processor_usage_mode`, and Master's `get_bus_peak_volume_left_db` half a second after the sfx (> -60 dB = heard). Run it through `node autobuild/run_game.mjs --exe=...` (memory: run the exe).
2. If the synthetic cycle does not reproduce it, try a real alt-tab from node (spawn `powershell -c (New-Object -ComObject WScript.Shell).AppActivate('<other window title>')`, no Add-Type) and check the device list before/after. The likeliest real causes, in order: the WASAPI output device being dropped/re-enumerated (Godot then needs `AudioServer.output_device = "Default"` re-set), a muted bus re-applied from stale settings, or a paused stream that `music_step` cannot see because `_process` stopped while unfocused.
3. Fix: a `_notification` in `game/audio/game_audio.gd` for FOCUS_IN, WM_WINDOW_FOCUS_IN and APPLICATION_RESUMED that runs a recovery: re-apply the volume/mute settings (`PlayerSettings.current()` volume apply, `player_settings.gd` ~399), re-set the output device if it is not in the device list or the stream stopped, unpause the music if the screen wants it, and let `music_step` carry on. Write the decision part as a pure static step (e.g. `focus_recovery(state: Dictionary) -> Dictionary` of actions) beside `music_step`.
4. Add cases for the pure step to `tests/music_rule_test.gd` (existing; table-driven).
5. Run the 10-cycle flag on the exe after the fix; log the per-cycle result table in PROGRESS.md (10 of 10 heard, music playing each time, plus minimise/restore).
6. Full verify once; commit.

**Already decided**
- Audio always resumes on focus; the game does NOT mute or pause audio when unfocused (no "mute in background" option in this task).
- The recovery is idempotent and cheap; it runs on every focus-in, not only when something looks wrong.
- The debug flag stays (documented in `frame_capture.gd`-style header comment of its file) so a later session can rerun the 10-switch check. Log in DECISIONS (not REVIEW).

**Files likely touched**
`godot/game/audio/game_audio.gd`, `godot/game/match/player_settings.gd` (only to expose a re-apply), `godot/tests/music_rule_test.gd`, a debug file under `godot/game/debug/` (new, or a branch in an existing debug flag handler), `PROGRESS.md`, `DECISIONS.md`.

**Done means**
- `music_rule_test` passes with the new recovery cases; pinned count ratcheted.
- The 10-cycle focus/minimise log in PROGRESS.md shows sound heard (peak > -60 dB) and music playing on all 10 cycles, run on the exported exe.
- Full `node autobuild/verify.mjs` once at the end, green.
- No pictures (sound task).

**Do NOT**
- Touch `sim/`, `net/` or the ambience mix levels. No new test file. No captures, sweeps or frame sheets.
- Change `Engine.max_fps` / low-processor mode unless the log proves they cause the silence.
- Spend more than two fix attempts if it cannot be reproduced: then log what was tried in BLOCKED.md (the user's own alt-tab is the real check) and ship the defensive recovery with its test.
