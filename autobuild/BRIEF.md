# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->

## PA-6 — Automatic builds

**Approach**
1. New `.github/workflows/release.yml`: `on: push: tags: ['v*']` and `workflow_dispatch` only.
   `runs-on: windows-latest`, `permissions: contents: write`, one job, timeout 60 min.
2. Steps: `actions/checkout@v4`; `actions/setup-node@v4` (node 20); download
   `https://github.com/godotengine/godot-builds/releases/download/4.7.1-stable/Godot_v4.7.1-stable_win64.exe.zip`
   and `.../Godot_v4.7.1-stable_export_templates.tpz` (pwsh `Invoke-WebRequest`), unzip Godot to
   `$env:RUNNER_TEMP\godot`, unzip the `.tpz` (a zip) and copy its `templates/*` into
   `$env:APPDATA\Godot\export_templates\4.7.1.stable\`; set `GODOT_BIN` (the `_console.exe`) via
   `$env:GITHUB_ENV`.
3. `--headless --path godot --import` once (a fresh checkout has no `.godot/`), then
   `node autobuild/verify.mjs --quick`, then `node autobuild/build.mjs`.
4. On a tag: `gh release create $env:GITHUB_REF_NAME build/CashGrab.exe build/CashGrab-mac.zip
   --title ... --generate-notes` with `GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}`. On a manual run:
   `actions/upload-artifact@v4` with both files, no release and no tag.
5. Scripts: `GODOT_BIN` already overrides every default (`build.mjs`, `run_tool.mjs`, `run_test.mjs`,
   `verify.mjs`); check `verify.mjs --quick` needs nothing else machine-specific (paths, ports). In
   `build.mjs`, when `process.env.CI` is set and the Mac template is missing, exit 1 instead of skipping.
6. Write "Making a release" in `README.md` (plain steps: tag `vX.Y.Z` and push it, or Actions > Release >
   Run workflow; where the files appear). Add a `BLOCKED.md` entry: the workflow has never run; what the
   user checks (Settings > Actions > General: Actions allowed, workflow permissions not forced read-only;
   minutes on a private repo) and how to start the first run.

**Already decided**
- Windows runner, both builds from it; manual run = artifacts only (REVIEW in `DECISIONS.md`); release
  only from a `v*` tag; Godot from the official `godot-builds` releases, pinned 4.7.1; no caching.
- No secrets beyond `GITHUB_TOKEN`; ad-hoc Mac signing as today.

**Files likely touched**
- `.github/workflows/release.yml` (new), `autobuild/build.mjs`, maybe `autobuild/verify.mjs`,
  `README.md`, `BLOCKED.md`, `DECISIONS.md`.

**Done means**
- The YAML parses (read it back with a small node check, e.g. no tabs, keys as intended; no new
  dependency installed for it).
- `node autobuild/build.mjs` still works locally unchanged (exe + Mac zip, both checks ok), and with
  `CI=1` and the template path missing it exits 1 (check with a temporary `APPDATA` pointing elsewhere).
- Full `node autobuild/verify.mjs` once at the end: healthy.

**Do NOT**
- Push a tag, create a release, or click/trigger the workflow (publishing; DECISIONS "Never").
- Trigger on `push` to branches or on PRs. Run the full verify in CI (no GPU). Add Steam, itch or
  signing secrets. No frames.

## PA-7 — Practice mode

**Approach**
1. New mode file `godot/content/modes/practice.tres` (`GameModeDef`): id `practice`, team_size 2,
   `rounds_to_win` 1, `round_seconds` 120, first pre-round and lineup as in `house_2v2.tres`,
   capture 24 s / escalation 6 s. Load it by path when practice is asked for (`MatchLevel.MODE_PATH` is
   per size today; add a practice path beside it).
2. Title screen: a "Practice" button under Play solo (`main_menu.gd`, a new signal handled in
   `MenuFlow` like `_on_solo`). It starts a solo 2v2 (you + one bot vs two bots), bots forced to **Easy**
   for this match only (do not change the saved Bots setting), hints forced on for this match.
3. Guide: in practice the step line always shows (same five steps: move, enter their side, grab,
   stash, wait/catch), plus a timer readout "Practice 1:23" on the step line from the round clock.
   When the round ends (time or target), show "Practice done" (words.cfg) and go back to the title with
   the normal results skipped. F9 still hides the guide; Esc > Leave still works.
4. Move `STEP_TEXTS` / `STEP_HELP` and the strip wording into `words.cfg` (a `[guide]` section, keys
   `step_1`... `help_1`...), with a keyboard and a pad version where they differ (`step_3_pad` etc.),
   using the binding labels (after PA-5, grab is a rebindable binding; if PA-5 is not done, use the
   current labels). `Words` already loads words.cfg.
5. Make the step logic testable as a static function (step index + elapsed + facts in -> next step,
   line text out), as `shows()` already is, and table-test it.
6. `HOW_TO_PLAY.md`: one line about Practice.

**Already decided**
- 2v2, 120 s, one round, Easy bots, solo only (no host / guest practice). It counts toward
  `first_round_done` (it is a real round). Log in `DECISIONS.md`: the 2v2 / 120 s / one-round shape
  and skipping the results (REVIEW).
- The practice is a normal match under the practice mode: no sim change, no scripted bots.

**Files likely touched**
- `godot/content/modes/practice.tres` (new), `godot/game/match/match_level.gd`, `main_menu.gd`,
  `menu_flow.gd`, `game_main.gd` (`_start`, difficulty / mode override), `end_flow.gd` (skip results),
  `first_run_guide.gd`, `godot/content/words.cfg`, `godot/tests/player_settings_test.gd` (it already
  tests `FirstRunGuide.shows`), `autobuild/test_baseline.json`,
  `HOW_TO_PLAY.md`.

**Done means**
- One table test: the step order and advance rules, the timer text at a few clock values (2:00, 1:05,
  0:00), keyboard vs pad text, practice forces the step line on. Baseline ratcheted.
- `node autobuild/layout_check.mjs --screens=title`: 0 off-screen / overlap at the four sizes.
- Full `node autobuild/verify.mjs` once at the end: healthy, bot match identical.

**Do NOT**
- Change bot code or the Easy profile, write scripted tutorial bots, add new verbs or arrows / markers
  in the world, touch `sim/`. No frames. No new test files.
