# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-19: top PROGRESS entry is PT19-6 (a picture task): its final frames were judged
(winners_wb_green, throne_close_green, throne_side_green, rain_close_green, rain_close_late_green).
Two REDO items, carried into PT19-7 (PT19-6 is ticked). Briefed PT19-7, PT19-8, PT19-9.
Earlier planner notes are in git history. -->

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
