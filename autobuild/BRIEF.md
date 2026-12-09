# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT13-6 — Every player, every device

**Approach**
1. **(a) Key position.** `PlayerSettings` stores logical keycodes (`DEFAULT_KEYS`) and
   `local_player_input.gd` reads them with `Input.is_key_pressed` (also `greybox_main.gd:2743` for the
   map). Switch to physical: store physical keycodes, read with `Input.is_physical_key_pressed`,
   rebind from `key.physical_keycode` in `settings_panel.gd`, and show labels with
   `DisplayServer.keyboard_get_label_from_physical` (fall back to `OS.get_keycode_string`) wherever a
   key name is printed (`settings_panel.gd`, `match_hud.gd`, `main_menu.gd`, `first_run_guide.gd`).
   The Key enum values for W/A/S/D etc. are the same numbers, so existing saved files keep working.
2. **(b) Throw on the keyboard.** New action `&"throw"`, default `KEY_Q`, in `ACTIONS`,
   `ACTION_LABELS`, `DEFAULT_KEYS`; `local_player_input.gd` (line ~121) throws on RMB OR the throw
   key. Check Q is unused first (grep `KEY_Q`; none found by the planner). A two-finger click on a Mac
   trackpad arrives as a right click: nothing to code, it goes on the Mac checklist.
3. **(c) Version.** Make one version string the source: `application/config/version="0.1.0"` in
   `godot/project.godot`; both presets in `export_presets.cfg` carry the same string (Windows
   `file_version` / `product_version`, Mac `short_version` / `version`). The lobby already compares
   the int `LobbyState.VERSION`, which is platform-free; show the string on the main menu if it is not.
4. **(d) Low preset.** One solo 3v3 run of the exe with `--quality=low --frame-log=27`
   (`run_game.mjs --exe=`, as PT13-3), numbers only, against the PT13-3 "exe after" row.
5. **(e) Window sizes.** Add a debug flag that prints the HUD's control rects and smallest font size
   for the current window and exits; run it windowed at 1366x768, 1920x1080, 2560x1440 and a 2x
   content scale (Retina stand-in). Check nothing off-screen, no overlaps, text ≥ 14 px tall. Fix
   layout only where a number fails.
6. Write **`PLAYTEST.md` at the repo root** (new). Sections: checked on this PC (what, how, result
   for a-e), and a short "Mac checklist" for the user and their Mac friends (first open / Gatekeeper,
   two-finger click throws, Q throws, AZERTY moves with ZQSD, join a Windows host, fullscreen on
   Retina, music plays). Link it from `godot/PLAYTEST.md` (the friends' handout) in one line.
7. Update the controls help (settings, first-run guide, HUD strip), the Rules page if it lists keys,
   and `HOW_TO_PLAY.md` (Q throws; keys follow position). Full verify, commit.

**Already decided**
- Physical keycodes everywhere for gameplay keys; F-keys, Esc, Enter, Space-skip stay as they are.
- Throw key default **Q**, rebindable like the others. Log in `DECISIONS.md` (plain log, not REVIEW).
- The version string is `0.1.0` until a release task changes it; `LobbyState.VERSION` stays the
  compatibility check (no protocol change, no bump).
- `PLAYTEST.md` at the repo root is the new file the task names; `godot/PLAYTEST.md` stays the
  friends' playtest handout.

**Files likely touched**
- `godot/game/greybox/player_settings.gd`, `local_player_input.gd`, `settings_panel.gd`,
  `match_hud.gd`, `main_menu.gd`, `first_run_guide.gd`, `greybox_main.gd` (map key, the debug flag)
- `godot/tests/player_settings_test.gd` (bindings cases), `godot/tests/lobby_test.gd` (version case),
  `autobuild/test_baseline.json` (ratchet)
- `godot/project.godot`, `godot/export_presets.cfg`
- `PLAYTEST.md` (new), `godot/PLAYTEST.md`, `HOW_TO_PLAY.md`, `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `player_settings_test`: every action has a default physical key, no two actions share a key, Q is
  throw, a saved file with old keycodes loads to the same physical keys, a rebind stores the physical
  code. `lobby_test` (or a test that reads `export_presets.cfg`): every preset's version string equals
  `application/config/version`. Counts ratcheted.
- Low preset frame-log numbers and the four window-size layout results written in `PROGRESS.md`
  and `PLAYTEST.md`.
- Full `node autobuild/verify.mjs` once, at the end, healthy, net_smoke ticks agree (it injects
  `physical_keycode` already: check `net_smoke.gd:191` and `playtest_pilot.gd:948` still press keys).

**Do NOT**
- Take frames, contact sheets or render sweeps (numbers only).
- Change the network protocol, `LobbyState.VERSION`, `WorldSnapshot.FORMAT` or the sim.
- Build or publish anything for a store, or try to run on a Mac (not available; checklist instead).
- Redesign the settings screen or the HUD beyond what a failing layout number needs.
