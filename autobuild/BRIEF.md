# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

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
