# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT13-1 — Errors in the log

**Approach**
1. Read `_draw_marks` (`godot/game/greybox/team_tell_overlay.gd` ~245-267) and where `marks_hidden` is set
   (`greybox_main.gd` ~2701: `_lineup.active or _end.running`). The flag exists, yet the error shows up
   during the lineup and the end sequence. Find why: the flag may be set after the overlay has already
   drawn that frame, may not cover the first or last frame of a cut-away, or the error may come from
   another `draw_colored_polygon` (the edge arrows ~221). Write the cause in `PROGRESS.md`.
2. Move the triangle maths into one pure static helper, for example
   `TeamTellOverlay.mark_points(at: Vector2, distance: float, viewport: Vector2, size: float) -> PackedVector2Array`.
   It returns an empty array when the mark must be skipped. `_draw_marks` draws nothing for an empty
   result, and the rim uses the same guard. Put the same kind of guard in front of the arrow polygon
   (~221) if it can also degenerate.
3. `_draw_marks` also returns at once when `marks_hidden` is true. Set the flag before the overlay's
   `queue_redraw` in the same frame, so no cut-away frame ever draws a mark.
4. Leak: run one solo game with `--verbose` (through `node autobuild/run_game.mjs`), quit from the
   menu, and read the "leaked" lines to see which classes they are. Free them where they are made.
   Typical causes: nodes made with `.new()` and never added to the tree (the end-sequence camera, pool
   players, stand-ins), or static vars holding Objects. Clear static caches on quit if that is the cause.
   List what the 20 were in `PROGRESS.md`.
5. Extend `godot/tests/match_status_test.gd` (it already tests `TeamTellOverlay`) with a table of
   `mark_points` cases. Ratchet `autobuild/test_baseline.json` (`match_status_test` 774 -> new count).
6. Log check, two runs, reading only the console output (no frames saved, no screenshots): a solo run
   through a lineup, and a run that reaches the end sequence (`--start-raid=3`, or the existing forced end
   path). grep the output for "triangulation failed" and "leaked". Each run once after the fix; if one
   fails, that is fix attempt 1 of 2.

**Already decided**
- Skip a mark when: any coordinate is NaN or infinite; the camera is closer than `MARK_MIN_DISTANCE`
  = 100 (1 m, sim units cm) to the mark's top point; the projected point lies outside the viewport grown
  by `MARK_OFFSCREEN_MARGIN` = 64 px; or the triangle's area is under 1 px². Constants live in
  team_tell_overlay.gd beside `MARK_SIZE`. Log in DECISIONS.md (plain, not REVIEW).
- Marks stay hidden during the lineup and the whole end sequence (already the rule, PT6-2). Nothing about
  when marks show during play changes.
- No new test file. Overlay maths is tested only through the pure helper.

**Files likely touched**
`godot/game/greybox/team_tell_overlay.gd`, `godot/game/greybox/greybox_main.gd`, possibly
`godot/game/greybox/end_sequence.gd` / `end_set.gd` / `family_lineup.gd` / `godot/game/audio/game_audio.gd`
(wherever the leaked objects come from), `godot/tests/match_status_test.gd`,
`autobuild/test_baseline.json`, `PROGRESS.md`, `DECISIONS.md`.

**Done means**
- `match_status_test` passes with the new table: a point behind the camera, at the camera, 50 cm away,
  far off-screen left/right/up/down, NaN, INF and an ordinary point (only the ordinary one gives 3 points
  with an area over 1 px²).
- The two log runs print no "Invalid polygon data" / "triangulation failed" and no "ObjectDB instances
  were leaked". Quote the last lines of each in `PROGRESS.md`.
- Full `node autobuild/verify.mjs` once at the end, green, then commit `PT13-1: ...`.

**Do NOT**
- Capture frames or screenshots. Change the marker look, size or colour. Touch the map or arrows beyond
  the guard. Write a new test file. Fix leaks by just suppressing the warning. Touch the sim, the results
  screen (PT12-3, frozen until the multiplayer playtest) or bots.

## PT13-2 — Audio

**Approach**
1. Music. The only music stream is `godot/content/music/menu.ogg` ("Trouble in the Garden", 106 s, looped
   in code at `MUSIC_LOOP_END` 104.4). Its `.import` says `loop=false`, and `GameAudio._ready` sets
   `loop = true` at runtime. Find why it stops for good. Suspects:
   - `set_screen` records `_screen` before it returns when `_music` is null, so the same screen later never
     starts the music;
   - a fade killed halfway leaves `volume_db` at -80 with no fade running;
   - the pause callback of a killed fade;
   - the `_process` seek at 104.4.
   Write the cause in `PROGRESS.md`.
2. Replace the Tween fade with a fade stepped by hand in `_process(delta)`, from a pure static step
   function (for example `GameAudio.music_step(state: Dictionary, screen: StringName, delta: float) -> Dictionary`
   holding `{volume_db, paused, playing}`). The player only copies the state. Add a self-heal: whenever the
   screen wants music, the player is not playing or is paused, and no fade is running, it plays again.
   Whenever no fade is running, the volume equals the target.
3. Set `loop=true` in `menu.ogg.import` too (belt and braces) and keep the 104.4 wrap.
4. Winners' jingle. Today `match_end_jingle` plays `win` or `lose` by the VIEWER at the start of the end
   sequence (`greybox_main.gd` ~1998), so a loser hears only the lose jingle and nothing when the winners'
   scene starts at `EndSequence.SPLIT` (4 s).
   - Make the jingle follow the SCENE on every machine: the `lose` jingle as the losers' scene starts, and
     a new `win_scene` event as the winners' scene starts.
   - Use a pure `EndSequence.jingle_between(prev_at: float, at: float) -> StringName` (&"lose" when
     crossing 0, &"win_scene" when crossing SPLIT, else &""), called each frame from where
     `_animate_end_cast` runs. A skip (Space after 3 s) plays nothing more.
   - The no-end-sequence path (~1942) keeps the old viewer-based `match_end_jingle`.
5. Pick the file. Take one Kenney Music Jingles `jingles_SAX00`..`SAX16`
   (`autobuild/Incoming/kenney/music-jingles/Audio/`, CC0, already on disk), 1.5–3.5 s long (check with
   `node autobuild/ogg_info.mjs`). Prefer a rising phrase or one that ends high. Copy it to
   `godot/art/audio/music/jingle_winners.ogg`, run headless `--import`, and commit the `.import`. Add an
   `EVENTS` row `&"win_scene"` on the Music bus at -3 dB.
6. Tests: extend `godot/tests/music_rule_test.gd` (the test that already covers the music rule) with a
   table of screen sequences driven through `music_step`. Extend `match_status_test.gd` with
   `jingle_between` cases. Ratchet both counts in `autobuild/test_baseline.json` (music_rule 7, match_status
   whatever PT13-1 left).

**Already decided**
- The music rule stays as PT3-1 set it: menu, lobby and results have music; a match and the end sequence
  do not. Do NOT add music under matches.
- Fade 1.0 s as now (`MUSIC_FADE_SECONDS`), linear in dB from -80 to the target.
- Jingles follow the scene for every viewer, not the viewer's win/loss. Log as REVIEW.
- The winners' jingle file choice is unheard. Log it as REVIEW, with its name and length, in DECISIONS.md,
  `ASSETS.md` (row beside `jingle_win`, sha256 of the zip is in its SOURCE.txt) and `CREDITS.md`.
- No new test file, no new class (a new `class_name` needs `--import`; keep it inside GameAudio /
  EndSequence).

**Files likely touched**
`godot/game/audio/game_audio.gd`, `godot/game/greybox/greybox_main.gd`, `godot/game/greybox/end_sequence.gd`,
`godot/content/music/menu.ogg.import`, `godot/art/audio/music/jingle_winners.ogg` (new, plus its `.import`),
`godot/tests/music_rule_test.gd`, `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`,
`ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `music_rule_test` covers these sequences, each ending playing, not paused, at `MUSIC_MENU_DB` when the
  last screen wants music, or paused at -80 when not:
  - menu→match→menu;
  - menu→lobby→match→end_sequence→results→menu;
  - five switches 0.1 s apart (menu/match alternating);
  - a switch in the middle of a fade;
  - set_screen before the player exists;
  - three loop wraps of 104.4 s.
- `match_status_test`: `jingle_between` gives &"lose" at 0, &"win_scene" across 4.0 and &"" elsewhere,
  including a skip.
- Full `node autobuild/verify.mjs` once at the end, green, then commit `PT13-2: ...`.

**Do NOT**
- Add match music, change volumes or the slider buses. Use non-CC0 or paid audio, or download anything
  (the pack is on disk). Run probes or listening tools. Touch the results screen (frozen). Capture frames.

## PT13-3 — Match-start stutter

**Approach**
1. Measure BEFORE, with the tool that exists: `FrameLog` (`godot/game/debug/frame_log.gd`, `--frame-log=N`,
   PT6-3). Extend its report to the first 20 s from the end of the lineup, keeping the 10 s line. Runs:
   - (a) a debug run, `node autobuild/run_game.mjs -- --solo --team-size=3 --frame-log=27` (7 s lineup
     + 20 s);
   - (b) the exported exe after `node autobuild/build.mjs`: `build/CashGrab.exe -- --solo --team-size=3 --frame-log=27`;
   - (c) host + guest on this PC (the `net_smoke.mjs` / `mp_walkthrough.mjs` launch pattern), with the
     guest logging network timing.
2. Network jitter: on the guest, record the time between arrivals of host tick messages, and the size of
   each keyframe correction (distance the guest's own body and the other bodies snap when a keyframe is
   adopted, every 60 ticks since PT12-0). Log it beside the frame rows in FrameLog, fed from
   `godot/game/greybox/match_link.gd`. Report p50 / p99 / max arrival gap and the max correction, in cm.
3. List the 10 worst frames of each run with their tags and causes in `PROGRESS.md` (before table).
4. Fix the top causes. Likely, in this order:
   - first-time shader / material compiles for things not drawn during the lineup (draw each once off
     screen during the lineup, as PT6-3 did for the chase view);
   - AnimationTree / clip first-play costs (play each clip once on a hidden figure during the lineup);
   - bot route planning still landing on one tick (spread it, `flood_stances_per_tick`, PT6-3's
     countdown walk);
   - allocations on the first live ticks;
   - prints every tick in the first seconds;
   - a guest's keyframe snap if it is large.
5. Measure AFTER with the same three runs, and give a before / after table in `PROGRESS.md`.
6. Say how much is debug-only. The user ran from the Godot editor, which adds the remote debugger and the
   Output panel on top of the plain debug run. Count the console lines printed in the first 20 s and say
   what the exe does differently.

**Already decided**
- Targets (as PT6-3): exe, 3v3, no frame over 50 ms in the first 10 s of play, and no more than 3 frames
  over 33 ms in the first 20 s. Debug run: report it, and aim for the same.
- Guest: no keyframe correction of the own body over 10 cm in the first 20 s on a same-PC link. If the snap
  is the felt "lag", smooth it on the presentation side only (blend the drawn body over ~100 ms). Never
  change the host's authority or the 60-tick keyframe interval. Log as REVIEW if done.
- The measurement runs named above are the task's own checks, not banned probes: each once before and
  once after, plus at most one more after a second fix attempt. No sweeps, no seed runs, no bot_match
  reruns.
- Debug tooling stays debug-only: no new verify gate, and no change to the sim's decisions.
- Extend FrameLog. Don't add a new class (a new `class_name` needs `--import`).

**Files likely touched**
`godot/game/debug/frame_log.gd`, `godot/game/greybox/greybox_main.gd`, `godot/game/greybox/match_link.gd`,
`godot/game/greybox/family_lineup.gd`, `godot/game/art/figure_animator.gd`, `godot/game/audio/game_audio.gd`
(`warm`), possibly `godot/sim/ai/bot_director.gd` (scheduling only, results bit-identical), `PROGRESS.md`,
`DECISIONS.md`.

**Done means**
- The before / after tables for (a), (b) and (c) are in `PROGRESS.md` with causes.
- The exe meets the target above.
- Full `node autobuild/verify.mjs` once at the end, green. bot_match must stay deterministic and
  identical, so any bot change is scheduling only. If the 3v3 tick budget fails, see the memory note on
  machine load: rerun once only if the sim is identical. Then commit `PT13-3: ...`.

**Do NOT**
- Capture frames or screenshots. Tune bots or balance. Change keyframe interval, snapshot format or lobby
  version. Lower graphics settings to hide the hitch. Write new test files. Run anything for over 10
  minutes except verify. Touch the results screen.
