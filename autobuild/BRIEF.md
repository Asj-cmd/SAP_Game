# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-3 — Start-of-match hitch

**Approach**
1. Build the instrument first: a debug-only frame-time log, e.g. `--frame-log=15` handled in
   `game/debug/render_stats.gd` (or a new small `game/debug/frame_log.gd`): from the moment the lineup
   starts, record every real frame's `delta` (process time) for 15 s, and per frame which named things ran
   that frame (first-time material/mesh shown, audio stream loaded, sim ticks run and their cost, bot
   route searches). At exit print the 15 worst frames with their tags and the count over 33 / 50 ms.
   Works in the exported build too (flag read from the user args after `--`).
2. Measure once windowed in a debug run (`node autobuild/run_game.mjs -- --solo --frame-log=15`) and once
   in `build/CashGrab.exe` (rebuild it first with `node autobuild/build.mjs` so it has the flag). Write
   both worst-frame lists in PROGRESS.md before changing anything.
3. Fix the biggest causes in this order, re-measuring after the batch, not after each:
   - Shader/material compile: during the lineup, draw each distinct material once (every figure outfit
     material, cash, prop/house materials, VFX) on a tiny off-screen quad/mesh in front of the active
     camera at near-zero scale, or a 1×1 SubViewport, over the first frames of the lineup; then free it.
   - Resources: load audio streams, figure models and the end-sequence/results scenes during the lineup
     with `ResourceLoader.load_threaded_request`, not on first use.
   - Bot route caches / distance floods: start them during the lineup (the sim is frozen in COUNTDOWN;
     the director may still warm its tables), and make sure the first play tick does not run every bot's
     first plan: offset each bot's first decision by its index (one per tick), using the existing
     `ROUTE_SLOT` one-search-per-tick rule in `sim/ai/bot_director.gd`.
4. Measure again, both builds. Target: no frame over 50 ms in the first 10 s of play.
5. In PROGRESS.md: before/after worst frames, cause of each spike, and how much was only the debug build.

**Already decided**
- Warming happens during the existing lineup (3 s today; PT6-9 makes it 6 s). Do not lengthen it here.
- Bot first-decision stagger is deterministic (by actor order), identical on host and guest; log it as a
  plain line in `DECISIONS.md`. If it changes bot_match numbers, that is expected; the gates must hold.
- The frame log is a debug tool, not a verify gate (wall-clock on a laptop is noisy).
- If 50 ms cannot be reached for a cause outside the game (driver first-use, Windows), log it in
  PROGRESS.md with the measured numbers and mark `[~]` only if the remaining spike is ours.

**Files likely touched**
- `godot/game/debug/render_stats.gd` or new `godot/game/debug/frame_log.gd`
- `godot/game/greybox/greybox_main.gd` (`_launch`, `_begin_match`, `_update_lineup`)
- `godot/game/greybox/family_lineup.gd`, `godot/game/audio/game_audio.gd`
- `godot/sim/ai/bot_director.gd`, `godot/content/ai/bot_profile_def.gd` (only for the first-plan stagger)
- `autobuild/build.mjs` (run, not changed)

**Done means**
- Frame log numbers in PROGRESS.md, debug and exported, before and after; worst frame in the first 10 s of
  play ≤ 50 ms on this PC, or the remaining cause named and measured.
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: `VERIFY: healthy`, including 3v3
  tick budget ≤ 5 of 600 and net smoke agreeing (the stagger must not desync host and guest).

**Do NOT**
- No frames, contact sheets, sweeps or perf_probe series; the frame log runs are the measurement (two
  before, two after, one extra if a fix needs checking).
- Do not change route search algorithms, bot behaviour, tuning or the PT4-8 chase numbers.
- Do not change the renderer, quality presets or art to save time; do not lower the lineup length.
- Do not add a loading screen; the lineup is the loading screen.
