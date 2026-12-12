# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->

## PA-5 — Controller and key remapping

**Approach**
1. Read `PlayerSettings` (`ACTIONS`, `DEFAULT_KEYS`, `key_for` / `set_key`, `load_from` / `save_to`),
   `SettingsPanel` (`_begin_rebind`, the `_input` that catches the key, around lines 120-280) and
   `LocalPlayerInput` (`_read_button`, `_read_mouse`, `_read_throw_key`). Grab/drop is hard-wired to
   `MOUSE_BUTTON_LEFT`, throw to `MOUSE_BUTTON_RIGHT` plus the `throw` key.
2. Bindings: a binding stays one int per action. Keys stay as their physical keycodes (positive). A mouse
   button is stored as **minus its button index** (LMB -1, RMB -2, MMB -3, side buttons -8 / -9). Add a
   static `PlayerSettings.binding_label(code)` that gives "LMB" / "RMB" / "Mouse 4"... or the existing
   `key_label`. Old files load unchanged (no negatives in them).
3. New actions: `grab` (default -1, "Grab / drop") and `throw_alt` (default -2, "Throw (second)"), so
   Q and right click both still throw. `LocalPlayerInput` reads every action through one
   `_binding_down(code)` (key or mouse), not the hard-wired buttons.
4. Clash: `set_key` returns the action that already holds the code (or `&""` when set). The panel keeps
   the old binding and shows "Already used by <label>" on that row for 2 s. Reserved, always refused:
   Esc, Enter, F1-F12, mouse wheel. The rebind capture also takes mouse clicks (not wheel).
5. Gamepad, fixed layout (not rebindable), shown read-only in a "Pad" column on each Settings row:
   move left stick, look right stick, jump A, seize/free B, grab/drop X, throw RB, crouch L3 (hold),
   big map Back/View (hold), pause Start/Menu. Names Xbox-style (A/B/X/Y/LB/RB/LT/RT/L3/R3/Back/Start).
6. Single view: seat 0 reads keyboard/mouse **and** the most recently used connected pad, whichever
   moves; the split keeps one pad a seat. Track the last device used in a static
   `LocalPlayerInput.last_device` (for the help text).
7. Menus: check what Godot's default `ui_*` actions already map for pads; add any missing pad events
   (A accept, B cancel, d-pad and left stick for focus) in `project.godot`'s `[input]`. Each menu panel
   (main menu, lobby, pause, settings, results, Join card) grabs focus on its first button when shown.
   Start opens/closes the pause panel like Esc.
8. Hot-plug: connect `Input.joy_connection_changed` once in `GameMain`; refresh the split seats' pad
   ids and show a short HUD event line "Controller connected" / "Controller disconnected" (words.cfg).
9. Stick sensitivity: `PlayerSettings.stick_sensitivity` 0.5-2.0, default 1.0, `[controls]
   stick_sensitivity`, a slider under the mouse one, multiplies the rate in `ChaseCamera.aim_from_stick`.
10. F2 split-screen only when `OS.is_debug_build()` (same guard as KEY_1). Leave `--split` alone.
11. Help: the controls strip (`FirstRunGuide` line ~96), the controls page in `main_menu.gd` (~651) and
    the seize prompt in `match_hud.gd` (~303) show the binding labels (mouse names too), and pad names
    when `last_device` is the pad. Update `HOW_TO_PLAY.md` (keys, mouse, pad table).

**Already decided**
- Fixed pad layout above; mouse buttons as negative codes; two new actions `grab` / `throw_alt`;
  clash = refuse (no swap); disconnect shows a notice only (no auto-pause). Log in `DECISIONS.md`:
  the pad layout (REVIEW), refuse-not-swap (REVIEW), negative mouse codes (plain).
- Per machine, never sent; `LobbyState` untouched.
- Do NOT change the guide's STEP_TEXTS wording: PA-7 moves them to `words.cfg` and words them for pad.

**Files likely touched**
- `godot/game/match/player_settings.gd`, `settings_panel.gd`, `local_player_input.gd`, `game_main.gd`
  (F2 guard, joy signal, Start key), `pause_menu.gd`, `main_menu.gd`, `first_run_guide.gd` (strip only),
  `match_hud.gd`, `godot/game/match/chase_camera.gd`, `godot/project.godot`
  (`[input]`), `godot/content/words.cfg`, `godot/tests/player_settings_test.gd`, `HOW_TO_PLAY.md`,
  `autobuild/test_baseline.json` (ratchet).

**Done means**
- `player_settings_test` grows (today 204) with one table: clash refused (key on key, mouse on mouse,
  key held by another action), reserved keys refused, mouse binding saved and reloaded, an old file with
  no `grab` / `throw_alt` loads the defaults, stick sensitivity clamped and round-tripped, the pad label
  of each action. Baseline ratcheted.
- `node autobuild/layout_check.mjs --screens=settings`: 0 off-screen / overlap at the four sizes.
- Each changed script parses (`--check-only`, see memory); full `node autobuild/verify.mjs` once at the
  end: healthy, bot match identical (no sim change).

**Do NOT**
- Touch `sim/`, bots, `LobbyState` or the net protocol. No frames, sheets or pilot runs.
- Make the pad layout rebindable, add vibration, or add glyph images (text labels only).
- Copy another game's control screen. No new test files.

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
