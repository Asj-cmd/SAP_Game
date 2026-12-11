# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->

## PA-4 — Split greybox_main.gd

**Approach**
1. Rename first, nothing else in that commit. Move files with node `fs.renameSync` (git rm/mv need
   approval), each with its `.uid` sidecar so `.tscn` uids stay valid:
   folder `godot/game/greybox/` -> `godot/game/match/`; `greybox_main.gd/.tscn` -> `game_main.gd/.tscn`
   (`class_name GreyBoxMain` -> `GameMain`, 29 uses); `greybox_level.gd` -> `match_level.gd`
   (`GreyBoxLevel` -> `MatchLevel`, 172 uses in ~50 files); `tests/greybox_level_test.gd` ->
   `tests/match_level_test.gd` and its key in `autobuild/test_baseline.json`. Update
   `run/main_scene` in `godot/project.godot` and the `res://` path in the `.tscn`. Replace class names
   with a node script (whole-word). Headless `--import`, then `node autobuild/verify.mjs --quick`.
2. Then split `game_main.gd` (4,064 lines, ~645 funcs) by moving functions verbatim into helpers that
   hold a back-reference `var main: GameMain` (composition; `game_main` keeps thin forwarding calls
   where other files call it):
   - `godot/game/match/match_render.gd` (the rendering block, about lines 2589-3548: actor views,
     animators, facings, opacity),
   - `godot/game/match/match_hud_driver.gd` (HUD refresh / strip / toasts wiring),
   - `godot/game/match/menu_flow.gd` (menus, lobby UI, settings open/close, leave paths),
   - `godot/game/match/end_flow.gd` (end sequence / results wiring),
   - `godot/game/debug/capture_posing.gd` (debug frame-capture posing, about 634-1208).
   One helper per step; after each, the game must parse (memory: a parse error stops the game while
   suites pass, so run `match_status` / a quick game run, not just suites).
3. Update living docs that name the old paths (`godot/CLAUDE.md`, `godot/PROJECT_MEMORY.md`,
   `godot/ARCHITECTURE.md`, `autobuild/README.md`, `CLAUDE.md` if any); leave PROGRESS.md and old
   DECISIONS entries as history.

**Already decided**
- Names: `game/match/`, `GameMain` / `game_main.tscn`, `MatchLevel` / `match_level.gd`,
  `match_level_test`. Log in DECISIONS (plain).
- No behaviour change: same signals, same order of calls in `_process` / `_physics_process` / input,
  same command-line flags. Helpers are RefCounted (or Node children only if they need `_process`);
  no autoloads added.
- Target: `game_main.gd` under ~1,500 lines; no new file over ~1,200.
- Commit after the rename and after each helper (part-commits; memory "concurrent workers").

**Files likely touched**
`godot/game/greybox/*` (all moved), `godot/game/greybox/greybox_main.gd` / `.tscn` / `greybox_level.gd`
(renamed), the ~50 files using `GreyBoxLevel`/`GreyBoxMain` (`godot/game/art/shell_builder.gd`,
`godot/tests/*`, `godot/tools/*`, `godot/game/debug/*`...), `godot/project.godot`,
`godot/tests/greybox_level_test.gd` (renamed), `autobuild/test_baseline.json`, new helpers listed above,
docs listed above, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`.

**Done means**
- `verify.mjs --quick` green after the rename and after the last helper; full
  `node autobuild/verify.mjs` once at the end, healthy, with every suite at its old count
  (`match_level_test` = old `greybox_level_test` 69), bot match **identical** (3v3 team_b 49 captures
  433 s; 1v1 team_b 9), symmetry 190/190, network ok, render counters unchanged (approach 426 draws).
- `grep -ri greybox godot --include=*.gd --include=*.tscn` finds nothing outside comments that explain
  history. Line counts of the files in PROGRESS.md. No frames.

**Do NOT**
- Change any logic, numbers, tuning, words or look while moving code; no "while I'm here" fixes.
- Rename the sim's classes or `sim/` files, or `MatchLink`, `MatchHud` and other non-greybox names.
- Delete `.uid` files or let Godot mint new uids (move them with their scripts).
- New tests, frames, sweeps.
