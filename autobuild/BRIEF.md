# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (2): top PROGRESS entry is PT15-6 (no frames task): no REDO step. -->

## PT15-7 — Jail

**Approach**
1. Read how a seat's camera follows its body: `GameMain._track_cameras` (`game_main.gd` about line 1129)
   calls `_cameras[seat].follow(view.position ...)` on the seat's own actor view and fades it with
   `body_opacity(jailed)`. Add a per-seat "watched actor" (default: own actor) and follow that view instead.
2. Pure static rule (put it in `MatchHudDriver` or a small new helper class in `game/match/`):
   `next_watch(world, me_id, current_id) -> int` cycles own actor -> free teammates in entity-id order
   -> own actor. A teammate who is captured, gone, or not on my team is skipped; if the watched one
   gets jailed or leaves, fall back to own. When `me` is not captured the answer is always own.
3. Input: while the local body is captured, the grab press (LMB, `&"grab"` in `player_settings.gd`)
   and the pad's right shoulder (`&"throw"` = `JOY_BUTTON_RIGHT_SHOULDER`) cycle the watch. Read the
   press presentation-side, from the same place F-keys / the map key are read; the sim command for that
   press still goes out unchanged (it does nothing in jail). Snap back to own the frame the confirmed
   world says the body is free.
4. While watching someone else: the camera follows the watched body with normal fade 1.0 on BOTH bodies
   (own and watched; no JAILED_FADE_FLOOR games); the jailed body's held-heading facing keeps reading the
   player's keys as today. Keep the mouse turning the watching camera.
5. HUD: a line "Watching <name>  ·  [LMB] next" (pad: "[RB] next") under the target line, names via
   `FamilyLineup.slot_words` / `ArtTheme.member_of` (PT15-2's one source).
6. "Help is coming: <name>": pure rule `help_coming(world, me_id, prev_distances) -> int` = the nearest
   free teammate within 1500 cm of MY body (it is in the pen) whose distance shrank since the last look
   (compare against the previous frame's distance, kept in the driver, with a 10 cm dead band so jitter
   does not flicker it). Same rule for humans and bots on every role. Shown as a steady HUD line while
   true (not an event-line spam), hidden after MATCH_END by PT15-3's rule.
7. Audio listener (PT15-10 will ask): leave `set_listener` on `_cameras[0].world_position()` — it now
   follows the watched body automatically; note that in PROGRESS for PT15-10.
8. Words in `content/words.cfg` (`jail_watching`, `jail_watch_next`, `jail_help_coming`).

**Already decided**
- Bots are counted by distance only, never by their task: a guest has no bot task (bot plans live in
  `sim/ai/` on the host; `WorldSnapshot` carries none), and one rule on every role keeps host and guest
  agreeing. Log in DECISIONS (REVIEW).
- 15 m = 1500 cm, measured flat (x, z) from the jailed body; "getting closer" = distance down by more than
  10 cm since the previous frame's look, held for 0.5 s after it last held so it does not blink. REVIEW.
- Cycle order: own -> teammates by entity id -> own. Releasing (freed) snaps to own at once, no fade.
- Presentation only: nothing in `sim/` or `net/` changes; no new sim command, no snapshot change.
- No new keybinding row in Settings (it reuses grab / throw while jailed). Log it.

**Files likely touched**
`godot/game/match/game_main.gd` (`_track_cameras`, input), `godot/game/match/chase_camera.gd`
(only if follow needs a snap on target change), `godot/game/match/match_hud_driver.gd`,
`godot/game/match/match_hud.gd`, `godot/game/match/local_player_input.gd` (read only, maybe),
`godot/content/words.cfg`, `godot/tests/match_status_test.gd` (table rows), `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- Table rows in `match_status_test` (no new test file): `next_watch` over 3v3 / 4v4 worlds (all free,
  one teammate jailed, all teammates jailed -> own, me freed -> own, watched one jailed -> own); 
  `help_coming` at 1499 / 1501 cm, approaching vs leaving vs standing, nearest of two, a bot counts,
  an enemy does not. Raise the pinned count.
- `--check-only` on every changed script; full `node autobuild/verify.mjs` ONCE at the end: healthy,
  bot match identical (3v3 49 captures / 433 s, 1v1 9 / 382 s), suites at their new counts.
- **Frames (one set, at the end, at most one redo):** one jailed view, 3v3 solo, own body in the pen
  while a free teammate approaches — via `run_game.mjs` (copy `autobuild/frames/pt15_4/shoot.mjs` as
  `autobuild/frames/pt15_7/shoot.mjs`) with `--capture-follow=on:jailed:me,...` or a timed capture once
  the local body is seized. It must show the pen and body unfaded, and the HUD "Help is coming: <name>"
  line readable and not overlapping the target line or clock. If a second shot of the watch view is
  cheap from the same run, take it (camera behind a teammate, "Watching <name>" line); otherwise skip it.

**Do NOT**
- Touch `sim/`, the snapshot, the command codec or bot AI; no bot-balance work, no sweeps.
- Add a free-fly spectator camera or show enemies; only own free teammates.
- Add new test files, or a capture for anything other than the one jailed view.

## PT15-8 — Emotes

**Approach**
1. Sim side (small, deterministic): new `EmoteCommand` (`godot/sim/systems/emote_command.gd`, new,
   class_name — run headless `--import` after, commit the `.uid`) with an emote id 1..4. Validation in the
   sim: refused while carrying, refused within 60 ticks (2 s at 30 Hz) of the actor's last emote; allowed
   in jail. On accept the actor gets `emote_id` and `emote_tick` (new `SimEntity` fields, in the digest).
   Moving (non-zero move intent, a jump or a grab) clears `emote_id` in the movement step.
2. Wire: `CommandCodec` new tag; `WorldSnapshot.FORMAT` 5 -> 6 with the two fields (update the format
   comment). The digest round trip in `snapshot_test` then covers them.
3. Bots: in the bot director, after a bust their team made, a bot may emote. Decide with a pure hash
   (`hash([match seed, entity_id, tick_of_bust])` style, not a draw from `world.rng` or any existing
   stream) so no existing draw moves: about 1 in 3 busts, by a bot within 8 m of the bust and not
   carrying. The bot match must stay identical (bot emotes have no gameplay effect).
4. Input: `&"emote"` action in `player_settings.gd` `ACTIONS` (default `KEY_T`; pad D-pad: up/right/
   down/left = the four emotes directly). Hold T: a small 4-slot wheel at screen centre (mouse direction
   picks, release fires; or 1-4 while T is held). While T is held, `game_main.gd`'s KEY_1 / KEY_2 debug
   variant switches (about lines 1418-1433) must not fire. Check the D-pad is unused in matches first
   (grep `JOY_BUTTON_DPAD`; PA-5's menu focus uses it only in menus).
5. Animation: four clips baked by `godot/tools/build_figure_anims.gd` (`CLIPS`, line 70) from the
   Quaternius Universal Animation Library [Standard] (same zip as `Dance_Loop`). List the zip's clip
   names first; use a library clip where one fits, else build it in the tool's own way (arms keyed
   between held poses, like `throw` / `noodle_sob`): slow clap (three slow claps, 1.8 s), shrug (1.2 s),
   point (forward, 1.2 s), money rub (thumb-on-fingers at chest, 1.5 s). Deadpan: stiff, no face acting.
   Re-bake `figure_anims.res`, record in `ASSETS.md`.
6. `MatchRender` plays the one-shot when the confirmed world's `emote_tick` changes for an actor and
   stops it when `emote_id` clears; same path on host and guests.
7. Settings: the "Emote" row appears with the other bindings (rebindable); Words for the four names.

**Already decided**
- Through the sim as a command (not a side channel): it is the only path that reaches every guest,
  includes bots, and keeps the 2 s / no-carry / cancel rules one place and tested. No gameplay effect:
  nothing else in the sim reads the fields. Log in DECISIONS.
- 60 ticks cooldown; cancelled by move / jump / grab; jail allowed; carrying refused. REVIEW.
- Bot emote chance by hash, ~1 in 3 busts, one bot at most per bust. REVIEW.
- Wheel layout: up clap, right shrug, down point, left money rub (same as D-pad). REVIEW.
- Pad: D-pad fires directly, no wheel.

**Files likely touched**
`godot/sim/systems/emote_command.gd` (new), `godot/sim/core/sim_entity.gd` (check name),
`godot/sim/core/sim_world.gd` (digest), the movement system in `godot/sim/systems/`,
`godot/sim/ai/bot_director.gd`, `godot/net/command_codec.gd`, `godot/net/world_snapshot.gd`,
`godot/game/match/player_settings.gd`, `godot/game/match/game_main.gd`, `godot/game/match/local_player_input.gd`,
`godot/game/match/match_render.gd`, `godot/game/match/match_hud.gd` (wheel), `godot/tools/build_figure_anims.gd`,
`godot/art/characters/figure_anims.res`, `godot/content/words.cfg`, `ASSETS.md`,
tests: `godot/tests/command_codec_test.gd`, `godot/tests/snapshot_test.gd`, `godot/tests/movement_system_test.gd`
or `capture_system_test.gd` (emote rule rows), `godot/tests/player_settings_test.gd` (binding).

**Done means**
- Table rows (no new test file): emote accepted / refused while carrying / refused at 59 ticks, accepted
  at 60 / accepted in jail / cleared by move; codec round trip; snapshot digest round trip with an emote
  set; the new binding's default and rebind. Raise pinned counts.
- `--check-only` on changed scripts; headless `--import` for the new class. Full `node autobuild/verify.mjs`
  ONCE at the end: healthy, symmetry 190/190, network ok, and the bot match deterministic; it should stay
  **identical** (3v3 49 captures / 433 s). If it moves, the bot hash drew from a shared stream: fix that.
- **Frames (one set, at the end, at most one redo):** one frame per emote (4), a figure held mid-clip,
  e.g. `--capture-figure=2700,300,1000,180,dad,,<clip>@<t>` or a `turnaround.mjs --clips=` sheet. Each
  must show the gesture readable from the side-front (hands clearly together for clap, palms up for shrug,
  arm straight out for point, hand at chest for money rub), no arm through the body, face blank.

**Do NOT**
- Add sounds, text bubbles, icons over heads or any gameplay effect.
- Draw bot emote chances from `world.rng` or the bot streams (it would change the bot match).
- Import paid or non-CC0 clips; copy another game's emote set or wheel art.
- Tune bots, run sweeps, or add new test files.

## PT15-9 — Cash bundle model

**Approach**
1. Today's model: `godot/art/models/cash.glb` from `godot/art/blender/build_cash.py` (six boxes, a
   three-box band, a seal). Material names `NotePale`, `NoteDeep`, `Band`, `Seal` are mapped to theme
   materials in `godot/art/theme/default_theme.tres` (about line 567) through `ArtTheme.dress`
   (`game/art/art_theme.gd` line 968): KEEP these four names so the theme dresses the new mesh.
2. Check whether Blender is on this machine (`where blender` via node). If yes, rewrite
   `build_cash.py` and export. If not, write a Godot tool script `godot/tools/build_cash.gd` (new; run with
   `autobuild/run_tool.mjs`) that builds the mesh with SurfaceTool and saves `cash.glb` with
   `GLTFDocument` (append_from_scene + write_to_filesystem), then headless `--import`.
3. Shape: a stack of ~7 note slabs, each a low-poly rounded-corner slab (corners bevelled with 2-3 segments,
   ~40-60 tris a slab), offset by 0.3-1.0 cm and rotated ≤ 1.5° each (slightly uneven, NOT a splayed
   deck — the old script's note: fanning read as cards from across a room); a paper band (`Band`) wrapping
   the middle; on top 2-3 notes fanned a little more (≤ 6°, overhang ≤ 2 cm) at one end only, so the
   silhouette stays a crisp block from 10 m. Seal stays as a small accent on the band.
4. Keep the bounding box: origin at the bottom, size within ±1 cm of today's (`get_aabb()`: about
   44 x 17.1 x 26.4, the numbers `EndSet.BUNDLE_SIZE` and `carry_pose_test.BUNDLE` (44, 17, 26) use).
   Under 600 triangles total.
5. Colours: STYLE §5 cash green `(0.1, 0.62, 0.44)` with a pale band. The `cash_note`, `cash_note_deep`,
   `cash_band` theme materials hold them; change only those values if they need it.
6. Everything already reads the one model: match bundles (`MatchRender._cash_model`, `match_render.gd`
   line 977), carry, throw, the end piles and rain (`EndFlow._end_bundle_mesh` bakes it into one mesh for
   `EndSet`'s multimeshes). Nothing else to wire; check that the greybox fallback box (`CASH_SIZE`) is
   untouched.

**Already decided**
- Material names unchanged; one shared mesh; no texture (flat theme materials, like every prop).
- Bevel and fan limits above; band colour: the theme's `cash_band`. REVIEW (the look).
- If built in Godot, the tool replaces `build_cash.py` as the source: note it in `godot/art/README.md`
  and leave the .py with a one-line "superseded by tools/build_cash.gd" header.

**Files likely touched**
`godot/art/models/cash.glb` (+ `.import`), `godot/art/blender/build_cash.py` or `godot/tools/build_cash.gd`
(new), `godot/art/theme/default_theme.tres` (only if colours change), `godot/art/README.md`, `ASSETS.md`
(own model row), `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `carry_pose_test` still passes untouched (same bundle size). Triangle count printed by the build tool
  < 600; AABB printed within ±1 cm of today's.
- Full `node autobuild/verify.mjs` ONCE at the end: healthy, render counters ok (approach view draws
  ~426, unchanged: one mesh, same surfaces), bot match identical.
- **Frames (one set, at the end, at most one redo):** (a) a close-up of a bundle lying in a cash room
  (`--capture-at` near a cash marker, or `--capture-figure` with a carry clip); (b) a carried bundle,
  `--capture-figure=...,dad,,carry_jog@0.3` (the PT11-1 capture path puts the bundle on the palms). They
  must show: rounded slab edges, the band, the few fanned top notes, cash green; the bundle sits on the
  floor (no gap, no sinking) and on the palms (no hands through it).

**Do NOT**
- Change the sim's bundle size, collision, pickup range or `CASH_SIZE`; touch `sim/`.
- Add per-bundle unique meshes, textures, outlines or particles.
- Shoot the ending piles or a sweep; no other capture sets.

