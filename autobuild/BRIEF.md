# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT13-4 — Character finish

**Approach**
1. Read `PROGRESS.md` PT11-2 (apron as one sheet over the dress), PT10-10 (rerig per member) and the
   memory note "rebake needs --import before frames". The six bodies are built by
   `node autobuild/rerig_family.mjs` → `godot/tools/rerig_character.gd` from the Quaternius modular FBX
   (male, shirt, casual / female, dress, alt, tank → `godot/art/characters/figure_lp_*.gltf`).
2. **(a) Collars.** Find where the shirt neckline comes from (the source FBX's collar trim, or the
   egg-head / neck weld in `rerig_character.gd`). Make the neckline a rounded ring: drop or flatten the
   collar points (pull every neckline vertex onto an ellipse round the neck at its own height, or
   delete the collar flaps and close the hole). Apply in the shared path so all six bodies get it.
3. **(b) Mom's dress + apron.** Measure first with `godot/tools/apron_probe.gd` (dress corners in front of
   the apron face, in the jog and walk clips, not only at rest). If any corner still pokes through,
   **drop the apron** (`--accessory=apron` off in `rerig_family.mjs` `dress`) and give the dress one
   clean paint; do not try a third apron build.
4. **(c) Hands.** Build a fingered hand on ONE body first (dad): thumb + two grouped finger blocks
   (index+middle, ring+little), each a low box skinned to the existing finger bones. Bake it, then
   shoot the comparison (step 6). Keep it only if it reads better; otherwise round the mitten (taper
   the tip, bevel the edges) instead. Then apply the winner to all six.
5. Rebake all six, `--import` headless (node spawnSync), check triangle counts (≤ 5,000 each; mom is
   4,823 now, so on her the hand budget comes from dropping the apron or trimming the bob), and run
   `godot/tools/arm_probe.gd` for the carry (fingertips ≤ 2 cm above the bundle bottom, as PT10-10).
6. The one capture set, then at most one redo, then the full verify, then commit.

**Already decided**
- Hands: the comparison decides. If neither is clearly better, keep the improved mitten (cheaper,
  fits D2's plain bodies). Log the pick in `DECISIONS.md` as **REVIEW**.
- Apron: the probe decides (any dress corner in front of the apron in any clip = drop it). Dropping it
  is fine: D2's accessory list then reads "mom: bob" only; log as **REVIEW** and update the D2 note.
- Collar fix is geometry in the rerig tool, not a texture or paint trick. No new materials.
- Skin weights of new hand parts: rigid to the nearest finger bone (`@skin` as the straps did).

**Files likely touched**
- `godot/tools/rerig_character.gd`, `autobuild/rerig_family.mjs`
- `godot/art/characters/figure_lp_{male,shirt,casual,dress,alt,tank}.gltf` + `*0.bin` (rebaked)
- `godot/tools/apron_probe.gd`, `godot/tools/arm_probe.gd` (run; edit only if a clip needs adding)
- `DECISIONS.md`, `PROGRESS.md`, `STYLE.md` (only if the figure description names the apron/mitten)

**Done means**
- Six bodies rebaked and imported, each ≤ 5,000 triangles (print the counts in `PROGRESS.md`).
- Apron probe: 0 dress corners through the apron in rest, walk and jog (or the apron is gone).
- Arm probe: carry fingertips within the PT10-10 limit on all six.
- **One capture set at the end** (`family_lineup.mjs --import` close shots, or `--capture-figure` per
  member, plus `tools/crop_frame.gd` crops):
  - collars: dad and one boy, front and 3/4, close: a rounded neckline, no peaks;
  - mom: front, side and back in `jog@0.2`: one clean dress (and apron, if kept), nothing poking through;
  - hands: one frame with the old mitten and the fingered hand side by side (same member, same light,
    close), then the kept one in the carry (`--pilot=carry` chase close-up).
  - Describe what each frame actually shows in `PROGRESS.md`. **At most one redo** of what looks wrong.
- Full `node autobuild/verify.mjs` once, at the end, healthy (presentation only: bot match and
  symmetry must be unchanged).

**Do NOT**
- Touch animation clips, the carry IK, collision, the sim, theme colours or proportions beyond what
  the three fixes need.
- Add new test files, sweeps, turnaround sheets or the 20 m / 40 m shots.
- Switch to another character set (the user picked "keep current", BLOCKED.md 2026-12-06).
- Model full five-finger hands or faces (D2: blank, plain).

## PT13-5 — Ending, wilder and funnier for adults

**Approach**
1. Read `PROGRESS.md` PT11-4, PT12-1, PT12-2 and PT13-2, then `godot/game/greybox/end_set.gd`
   (`SQUALOR_ROLES`, `LUXURY_ROLES`, `clip_for`, `dress_role`, `role_prop`, `role_footprints`),
   `end_sequence.gd` (`scene_at`, `push_in`, `jingle_between`, Space skip) and `_animate_end_cast` in
   `greybox_main.gd`. List the library clips with `tools/build_figure_anims.gd --list`.
2. Replace the roles. Slot order stays (0 dad, 1 mom, 2 daughter, 3 son; slot 3 only at 4v4), so the
   new roles map 1:1 onto slots. New role names:
   - winners `victory_laps` (mom), `money_angel` (dad), `skim` (son), `cash_cannon` (daughter);
   - losers `noodle_sob` (dad), `sell_sofa` (mom), `sign_sledge` (son), `toast_noodle` (daughter).
   At 2v2 / 3v3 the son's two roles simply do not appear (as the tub role today).
3. Movement = one pure static function per role, `EndSet.pose_at(role, t, height) -> Transform3D`
   (position + facing along a path), sampled each frame by `_animate_end_cast`. Paths:
   - mom: a closed loop round the pool's coping (a rounded rectangle 60 cm outside it), jog clip with
     the carry arms, a bundle leaves her hand every ~0.6 s and flutters down (reuse the rain bundles);
   - dad: run 2 m, a jump, lands face down ON the luxury cash pile (prone, pelvis at pile top), then
     the `Swim`-family clip played prone for the money angel (arms and legs sweeping);
   - son: stands at the pool edge, loops the throw one-shot every ~1.2 s; each bundle skips 3 times
     across the water (a pure arc table, presentation only);
   - daughter: holds a code-built cash cannon (a short tube, theme `steel`), a pistol / spell clip
     aiming, turning ±40° while bundles burst from the muzzle at the others;
   - dad (lose): sits on his box, a noodle cup at the face; alternates sob (PT11-4 `cry` shoulder
     jerk) and slurp (cup up, head down) every ~1.5 s: two held arm poses blended, not a new cycle rig;
   - mom (lose): stands by the sofa at the kerb, `Idle_Talking`-style clip, one arm out to a car that
     drives slowly past along the street (reuse the PT9-6 parked car model, moving at ~1.5 m/s);
   - son (lose): the SOLD board flat on the lawn slope or pavement, sitting on it (sit clip), board and
     son slide along a short path and loop back off-shot;
   - daughter (lose): stands at the bin fire, one arm out holding a stick with one noodle in the flames.
4. Extend the PT12-2 clearance test (`match_status_test`) to the moving paths: sample every role's
   path at 30 points over the scene and check each body stays ≥ 24 from every prop, seat, the pool
   (except the son's edge spot), the car path and every other moving body at the same sample time.
5. Keep: one caption per scene (`scene_at`), the push-in shots, the jingles, Space-only skip after 3 s.
6. Rebuild clips, `--import`, the one capture set, at most one redo, full verify, commit.

**Already decided**
- Animation: library clips as authored wherever one fits (jog, jump, swim, sit, talk, pistol/spell,
  throw); otherwise held IK poses solved in `build_figure_anims.gd` as PT11-4 did. No new downloads
  unless a CC0 clip is needed and missing; log any in `ASSETS.md` / `CREDITS.md`.
- Moving figures move in presentation only: positions are a pure function of the scene time, so every
  viewer sees the same thing and Space skip still works. Nothing enters the sim or the network.
- The "mom running on the spot" (`carry_dance`) role is deleted, its clip kept only if still used.
- D2 note gets one more line: the end-sequence bodies now move around the set (REVIEW). Log the eight
  roles in the DECISIONS table that PT12-2 started, as **REVIEW**.
- Comedy stays deadpan: blank faces, no cartoon VFX, no confetti, no sparkles (D2). Bundles and the
  bin fire are the only effects.

**Files likely touched**
- `godot/game/greybox/end_set.gd`, `godot/game/greybox/end_sequence.gd`,
  `godot/game/greybox/greybox_main.gd` (`_animate_end_cast`)
- `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.res`, `figure_anims.json`
- `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json` (ratchet)
- `DECISIONS.md`, `HOW_TO_PLAY.md` (if it describes the ending), `PROGRESS.md`; `ASSETS.md` /
  `CREDITS.md` only if a new asset comes in.

**Done means**
- `match_status_test` count up and pinned; the path-clearance cases pass at 180 and 145 cm and at
  2v2, 3v3 and 4v4; the existing scene / caption / jingle / skip / push-in cases still pass.
- **One capture set at the end** (`--capture-screen=end --capture-end-at=<s>`, a `shoot.mjs` like
  `autobuild/frames/pt12_3/shoot.mjs`), 4v4 so every role shows, plus one 3v3 pool shot:
  - kerb (losers) at 1.0 s and 3.0 s: dad on the box with the cup at his face, mom by the sofa with
    the car in shot, son on the SOLD board (moved between the two shots), daughter's noodle at the fire;
  - pool (winners) at 5.0 s, 7.0 s and 9.0 s: mom at a different place on her lap each time, dad on the
    cash pile prone, son's bundle in the air over the water, daughter's cannon with bundles leaving it;
  - one caption per shot, nobody inside a prop, the pool or another figure.
  - Describe what each frame actually shows in `PROGRESS.md`. **At most one redo.**
- Full `node autobuild/verify.mjs` once, at the end, healthy (bot match and symmetry unchanged).

**Do NOT**
- Change the receipt / results screen (PT12-3; frozen until the multiplayer playtest).
- Change captions, the caption rule, the jingles or the skip.
- Add local or regional references (worldwide only): no named brands, sports or national foods.
- Copy another game's ending or characters. No particles, confetti or toon effects.
- Touch the sim, the network or match timing.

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
